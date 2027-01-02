import 'dart:math';

import 'controller.dart';
import 'family/config.dart';
import 'language.dart';
import 'models.dart';
import 'store.dart';

/// Where someone who just set up the app is: at [ready], then maybe skipping
/// the walkthrough, which leaves a [hint] on where to find it, and then
/// nowhere. People from before this, and those who restored a backup or came
/// with records from another app, never have it.
enum Tour { ready, hint }

extension Touring on Controller {
  Tour? get tour => Tour.values.asNameMap()[settings['tour']];

  void skipTour() => set('tour', Tour.hint.name);
  void endTour() => set('tour', 'done');

  /// Set up, and not still on the way into a family.
  bool get _settled => !familySpace || shared;

  /// Shows "You're all set". Someone who chose a family is that once they are
  /// in one, or when they turn to their own side.
  bool get justSetUp => tour == Tour.ready && _settled;

  /// Shows where the walkthrough is, once it was skipped.
  bool get tourHint => tour == Tour.hint && _settled;

  /// The app with pretend money, to walk through. Nothing in it is saved or
  /// sent.
  Controller practice() {
    // Set up a few days ago, so that there is another day to look back at. In
    // the same month, or it would begin with a recap.
    var ago = Duration(days: min(3, now.day - 1));
    final c =
        Controller(
            _Nowhere(),
            clock: () => now.subtract(ago),
            config: const ServiceConfig(project: '', apiKey: ''),
          )
          ..setUp(
            [(name: 'Maybank', sen: 420000), (name: cashName, sen: 18000)],
            // Two that sound alike, to show how to put a mix-up right.
            later: [(name: 'Maybank CC', sen: 15000)],
          )
          ..saveJar('Japan', 500000);
    for (final (id, sen) in const [
      ('groceries', 60000),
      ('eating', 50000),
      ('transport', 30000),
      (billsBudget, 0),
      ('fun', 0),
      ('health', 0),
    ]) {
      c.addBudget(tr(starterBudgets[id]!), sen: sen);
    }
    c
      ..pour(c.book.openJars.single, 100000, c.wallets.first.id)
      ..addDebt(
        person: 'Ali',
        sen: 5000,
        owedToMe: true,
        wallet: c.wallets.first.id,
      );
    ago = Duration.zero;
    return c;
  }
}

/// What the walkthrough can point at.
enum Aim {
  bar,
  message,
  reply,
  answer,
  categories,
  wallets,
  owed,
  savings,
  settings,
}

/// The pages, one after the other.
enum Part {
  chat,
  wallets,
  owed,
  savings,
  settings;

  String get title => switch (this) {
    chat => tr('Chat'),
    wallets => tr('Wallets'),
    owed => tr('Owed'),
    savings => tr('Savings'),
    settings => tr('Settings'),
  };
}

/// One thing to know, about the place at [aim].
class WalkStep {
  const WalkStep(this.part, this.aim, this.title, this.text, {this.send});
  final Part part;
  final Aim aim;
  final String title, text;

  /// An example that goes into the chat from here.
  final String? send;
}

/// Every step, in the language of now. Only what someone needs on the first
/// day: people skip a long one. The examples are typed for real, and a test
/// checks that the chat does what is said here.
List<WalkStep> walkSteps() => [
  WalkStep(
    Part.chat,
    Aim.bar,
    tr('Write what you spend'),
    tr(
      'Type what it was, the price and the wallet. Try it, the money here is pretend.',
    ),
    send: tr('Eat 20 Maybank'),
  ),
  WalkStep(
    Part.chat,
    Aim.reply,
    tr('See what’s left'),
    tr('I pick the category and tell you what you can still spend there.'),
  ),
  WalkStep(
    Part.chat,
    Aim.message,
    tr('Wrong wallet?'),
    tr(
      'Maybank and Maybank CC are easy to mix up. If the wrong one is picked, just say so.',
    ),
    send: tr('It was Maybank CC'),
  ),
  WalkStep(
    Part.chat,
    Aim.answer,
    tr('All fixed'),
    tr('You can also tap any spend to change it or remove it.'),
  ),
  WalkStep(
    Part.chat,
    Aim.categories,
    tr('Set your budgets'),
    tr('Open this to choose how much each category gets every month.'),
  ),
  WalkStep(
    Part.wallets,
    Aim.wallets,
    tr('Your wallets'),
    tr('Where your money is. Every message in Chat keeps this up to date.'),
  ),
  WalkStep(
    Part.owed,
    Aim.owed,
    tr('Who owes who'),
    tr('Money you lent or borrowed, so nobody forgets.'),
  ),
  WalkStep(
    Part.savings,
    Aim.savings,
    tr('Save for something'),
    tr('Each goal has its own jar. Money in it is set aside, not spent.'),
  ),
  WalkStep(
    Part.settings,
    Aim.settings,
    tr('Everything else'),
    tr(
      'Keep a backup, change the look, or play this again under “Show me around”.',
    ),
  ),
];

/// Keeps nothing.
class _Nowhere implements Store {
  @override
  Future<List<Item>> load() async => [];
  @override
  Future<void> write({
    Iterable<Item> put = const [],
    Iterable<Item> remove = const [],
    bool clear = false,
  }) async {}
  @override
  Future<void> together(Future<void> Function() act) => act();
  @override
  Future<List<FamilyRow>> loadFamily() async => [];
  @override
  Future<void> writeFamily({
    Iterable<FamilyRow> rows = const [],
    Map<String, Object?>? link,
    bool clear = false,
  }) async {}
  @override
  Future<Map<String, Object?>> loadLink() async => {};
  @override
  Future<Map<String, Object?>> loadBackup() async => {};
  @override
  Future<void> writeBackup(Map<String, Object?> state) async {}
  @override
  Future<Map<String, Object?>> loadUsage() async => {};
  @override
  Future<void> writeUsage(Map<String, Object?> state) async {}
  @override
  Future<void> close() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
