import 'controller.dart';
import 'models.dart';
import 'nudges.dart';
import 'orders.dart';
import 'tour.dart';

/// Something the app can do that this person has not tried, asked about in the
/// chat when they just did something close to it.
enum Idea { split, savings, family, wallets }

/// Each is asked once, one a day at most, and only under the newest record. So
/// a question that gets no answer goes away with the next message.
extension Ideas on Controller {
  /// The record each question was asked under. Empty once it was turned down.
  Map<String, String> get _askedIdeas => {
    for (final s in (settings['ideas'] ?? '').split(','))
      if (s.split(':') case [final idea, final entry]) idea: entry,
  };

  bool _fits(Idea idea, Entry newest) {
    final spend = newest.kind == Kind.spend;
    final count = book.entries.where(canChange).length;
    return switch (idea) {
      Idea.split =>
        spend &&
            newest.budget != null &&
            plainId(newest.budget!) == 'eating' &&
            newest.sen >= 6000 &&
            book.debts.isEmpty &&
            personal.ownWallets.any((w) => w.id == newest.wallet),
      Idea.savings =>
        book.jars.isEmpty &&
            (newest.kind == Kind.income || spend && count >= 12),
      Idea.family =>
        spend &&
            const {
              'groceries',
              billsBudget,
            }.contains(plainId(newest.budget ?? '')) &&
            family.available &&
            !family.inside &&
            !family.waiting,
      Idea.wallets => spend && asksForWallets,
    };
  }

  /// What to ask under [newest], the last record in the talk.
  Idea? ideaFor(Entry newest) {
    if (tour != null || !canChange(newest) || asksForBudget(newest)) {
      return null;
    }
    final asked = _askedIdeas;
    for (final idea in Idea.values) {
      if (asked[idea.name] == newest.id) {
        return _fits(idea, newest) ? idea : null;
      }
    }
    // Not on top of the welcome.
    if (settings['ideaDay'] == today ||
        book.entries.where(canChange).length < 3) {
      return null;
    }
    return Idea.values
        .where((i) => !asked.containsKey(i.name) && _fits(i, newest))
        .firstOrNull;
  }

  void _keepIdea(Idea idea, String entry) => set(
    'ideas',
    {
      ..._askedIdeas,
      idea.name: entry,
    }.entries.map((e) => '${e.key}:${e.value}').join(','),
  );

  /// Remembers that [idea] is on the screen under [entry].
  void noteIdea(Idea idea, Entry entry) {
    if (_askedIdeas[idea.name] == entry.id) return;
    _keepIdea(idea, entry.id);
    set('ideaDay', today);
  }

  void noToIdea(Idea idea) => _keepIdea(idea, '');

  /// Takes what [person] owes me out of [spend], so that it counts as lent and
  /// leaves the wallet only once.
  Undo splitSpend(Entry spend, String person, int sen) {
    // One "undo" in the chat takes back both.
    late final Undo undoSpend, undoDebt;
    logChange(() {
      undoSpend = this.spend(
        sen: spend.sen - sen,
        name: spend.label,
        budget: spend.budget!,
        wallet: spend.wallet,
        edit: spend,
      );
      undoDebt = addDebt(
        person: person,
        sen: sen,
        owedToMe: true,
        wallet: spend.wallet,
        day: spend.day,
      );
    });
    return () {
      undoDebt();
      undoSpend();
    };
  }
}
