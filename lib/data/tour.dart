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
          ..saveBudgets({
            'groceries': 60000,
            'eating': 50000,
            'transport': 30000,
          })
          ..saveJar('Japan', 500000);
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
  // The chat.
  bar,
  plus,
  number,
  categories,
  message,
  reply,
  wrongCategory,
  answer,
  // The panels it opens.
  paidFrom,
  remove,
  budget,
  allBudgets,
  addCategory,
  // Wallets.
  wallets,
  total,
  hide,
  day,
  wallet,
  later,
  addWallet,
  move,
  moneyIn,
  // Owed.
  owed,
  bothSides,
  debt,
  bill,
  addDebt,
  // Savings.
  savings,
  pour,
  takeOut,
  editGoal,
  addJar,
  // Settings.
  settings,
  appearance,
  language,
  family,
  backup,
  restore,
  import,
  questions,
  again,
  bug,
  about,
  erase,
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

/// A panel that is open during a step.
enum Panel { spend, categories }

/// One thing to know. It points at [aim], or at nothing.
class WalkStep {
  const WalkStep(
    this.part,
    this.aim,
    this.title,
    this.text, {
    this.panel,
    this.send,
    this.button,
  });
  final Part part;
  final Aim? aim;
  final String title, text;
  final Panel? panel;

  /// An example that goes into the chat from here.
  final String? send;

  /// What the button says, when that is not "Next".
  final String? button;
}

/// Every step, in the language of now. The examples are typed for real, and a
/// test checks that the chat does what is said here. [family] is whether this
/// app can share a budget.
List<WalkStep> walkSteps({required bool family}) => [
  WalkStep(
    Part.chat,
    null,
    tr('Let me show you around'),
    tr(
      'Every button, one at a time. The money is pretend, so nothing here is saved.',
    ),
    button: tr('Start'),
  ),
  WalkStep(
    Part.chat,
    Aim.bar,
    tr('Write what you spend'),
    tr(
      'Type it like a message: what it was, the price and the wallet. Let’s send one.',
    ),
    send: tr('Eat 20 Maybank'),
  ),
  WalkStep(
    Part.chat,
    Aim.message,
    tr('I read all three'),
    tr(
      '“Eat” is what you bought, 20 the price, Maybank the wallet. No wallet? I’ll use your last one.',
    ),
  ),
  WalkStep(
    Part.chat,
    Aim.reply,
    tr('See what’s left'),
    tr(
      'I pick the category and tell you what’s left in it. Tap the answer to see what you spent there.',
    ),
  ),
  WalkStep(
    Part.chat,
    Aim.wrongCategory,
    tr('Wrong category?'),
    tr('Tap here and pick another one. I’ll remember it for next time.'),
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
    tr('Maybank has its RM 20 back, and it’s on Maybank CC now.'),
  ),
  WalkStep(
    Part.chat,
    Aim.message,
    tr('Or change it yourself'),
    tr('Tap any message you sent to open it.'),
    button: tr('Open it'),
  ),
  WalkStep(
    Part.chat,
    Aim.paidFrom,
    tr('Pick the right wallet'),
    tr(
      'Tap the wallet you paid with, then Save. The name, price, category and day change here too.',
    ),
    panel: Panel.spend,
  ),
  WalkStep(
    Part.chat,
    Aim.remove,
    tr('Didn’t buy it?'),
    tr('This takes the whole record out.'),
    panel: Panel.spend,
  ),
  WalkStep(
    Part.chat,
    Aim.bar,
    tr('Or type it'),
    tr(
      '“Undo” takes back the last thing. “Change it to 25” and “Delete eat” work too.',
    ),
  ),
  WalkStep(
    Part.chat,
    Aim.bar,
    tr('Ask me things'),
    tr('You can ask about your money any time.'),
    send: tr('How much is left for food?'),
  ),
  WalkStep(
    Part.chat,
    Aim.answer,
    tr('There you go'),
    tr('Try “Can I afford a movie for 40?” or “What can you do?” later.'),
  ),
  WalkStep(
    Part.chat,
    Aim.bar,
    tr('Not only spending'),
    tr(
      '“Salary 5000”, “Lent Ali 50” and “Save 200 for Japan” go in the same way.',
    ),
  ),
  WalkStep(
    Part.chat,
    Aim.plus,
    tr('Rather fill in a form?'),
    tr('This button opens one, with every detail to pick by hand.'),
  ),
  WalkStep(
    Part.chat,
    Aim.number,
    tr('What you can still spend'),
    tr(
      'All your budgets together, for this month. Tap it to look back at what you spent.',
    ),
  ),
  WalkStep(
    Part.chat,
    Aim.categories,
    tr('All your categories'),
    tr('See what’s left in each of them.'),
    button: tr('Open it'),
  ),
  WalkStep(
    Part.chat,
    Aim.budget,
    tr('Set a budget'),
    tr(
      'Tap a category to choose how much it gets each month. Its name and colour change there too.',
    ),
    panel: Panel.categories,
  ),
  WalkStep(
    Part.chat,
    Aim.allBudgets,
    tr('Set them all at once'),
    tr('One list with every budget, and what they add up to.'),
    panel: Panel.categories,
  ),
  WalkStep(
    Part.chat,
    Aim.addCategory,
    tr('Make your own'),
    tr('For anything that doesn’t fit, such as Pets.'),
    panel: Panel.categories,
  ),
  WalkStep(
    Part.wallets,
    Aim.wallets,
    tr('Your wallets'),
    tr('Where your money is. Every message in Chat keeps this up to date.'),
  ),
  WalkStep(
    Part.wallets,
    Aim.total,
    tr('Everything you have'),
    tr('All your wallets together, without what you owe on pay later.'),
  ),
  WalkStep(
    Part.wallets,
    Aim.hide,
    tr('Someone looking?'),
    tr('This hides every amount. Tap it again to show them.'),
  ),
  WalkStep(
    Part.wallets,
    Aim.day,
    tr('Another day'),
    tr('Look up how much you had on any day before.'),
  ),
  WalkStep(
    Part.wallets,
    Aim.wallet,
    tr('Change a wallet'),
    tr(
      'Tap one to change its name or put its amount right. The app can’t see your bank, so check it now and then.',
    ),
  ),
  WalkStep(
    Part.wallets,
    Aim.later,
    tr('Cards and pay later'),
    tr(
      'These show what you owe. Give yours a name you can’t mix up, such as “Visa” in place of “Maybank CC”.',
    ),
  ),
  WalkStep(
    Part.wallets,
    Aim.addWallet,
    tr('Add a wallet'),
    tr('For another bank, an e-wallet, a card or cash.'),
  ),
  WalkStep(
    Part.wallets,
    Aim.move,
    tr('Move money'),
    tr(
      'From one wallet to another, such as cash you took out. It doesn’t count as spending.',
    ),
  ),
  WalkStep(
    Part.wallets,
    Aim.moneyIn,
    tr('Add money in'),
    tr('For your salary, or anything else you get.'),
  ),
  WalkStep(
    Part.owed,
    Aim.owed,
    tr('Who owes who'),
    tr('Money you lent or borrowed, so nobody forgets.'),
  ),
  WalkStep(
    Part.owed,
    Aim.bothSides,
    tr('Both ways'),
    tr('What others owe you, and what you owe. Pay later counts too.'),
  ),
  WalkStep(
    Part.owed,
    Aim.debt,
    tr('Paid back?'),
    tr('Tap this button when it is, all of it or a part.'),
  ),
  WalkStep(
    Part.owed,
    Aim.bill,
    tr('Paying your card?'),
    tr('This takes it from another wallet, and you owe that much less.'),
  ),
  WalkStep(
    Part.owed,
    Aim.addDebt,
    tr('Add a debt'),
    tr('Write down who it is, how much, and who owes who.'),
  ),
  WalkStep(
    Part.savings,
    Aim.savings,
    tr('Save for something'),
    tr('Each goal has its own jar. Money in it is set aside, not spent.'),
  ),
  WalkStep(
    Part.savings,
    Aim.pour,
    tr('Fill the jar'),
    tr('Put money in from any wallet, whenever you can.'),
  ),
  WalkStep(
    Part.savings,
    Aim.takeOut,
    tr('Need it back?'),
    tr('This puts money back into a wallet.'),
  ),
  WalkStep(
    Part.savings,
    Aim.editGoal,
    tr('Change the goal'),
    tr('Its name, or how much you need.'),
  ),
  WalkStep(
    Part.savings,
    Aim.addJar,
    tr('One more goal?'),
    tr('Have as many jars as you like.'),
  ),
  WalkStep(
    Part.settings,
    Aim.settings,
    tr('Everything else'),
    tr('This button opens Settings.'),
  ),
  WalkStep(
    Part.settings,
    Aim.appearance,
    tr('Make it yours'),
    tr(
      'Pick your colours, light or dark, and whether you start with the chat or with your budgets.',
    ),
  ),
  WalkStep(
    Part.settings,
    Aim.language,
    tr('Your language'),
    tr('Switch between English and Malay.'),
  ),
  if (family)
    WalkStep(
      Part.settings,
      Aim.family,
      tr('Share with your family'),
      tr('Plan one budget together. Your own wallets stay private.'),
    ),
  WalkStep(
    Part.settings,
    Aim.backup,
    tr('Keep it safe'),
    tr(
      'This keeps a locked copy of your records online, in case you lose your phone.',
    ),
  ),
  WalkStep(
    Part.settings,
    Aim.restore,
    tr('New phone?'),
    tr('Bring your records back here.'),
  ),
  WalkStep(
    Part.settings,
    Aim.import,
    tr('Used another app?'),
    tr('Bring your records over from Spendee or Money Manager.'),
  ),
  WalkStep(
    Part.settings,
    Aim.questions,
    tr('Any questions?'),
    tr('The answers are here. You can also just ask in Chat.'),
  ),
  WalkStep(
    Part.settings,
    Aim.again,
    tr('See this again'),
    tr('Play this from here any time. Or type “Show me around” in Chat.'),
  ),
  WalkStep(
    Part.settings,
    Aim.bug,
    tr('Something broken?'),
    tr('Tell us what went wrong.'),
  ),
  WalkStep(
    Part.settings,
    Aim.about,
    tr('The small print'),
    tr('Your privacy, the disclaimer and the copyright.'),
  ),
  WalkStep(
    Part.settings,
    Aim.erase,
    tr('Start over'),
    tr('This clears the whole app. It asks you first, so a slip does no harm.'),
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
