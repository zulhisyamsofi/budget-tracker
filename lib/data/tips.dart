import 'chat.dart';
import 'controller.dart';
import 'ideas.dart';
import 'language.dart';
import 'models.dart';
import 'order_parser.dart';
import 'orders.dart';

/// Something handy in the chat that is easy to miss, told above the bar when
/// this person just did something close to it. The first that fits is told.
enum Tip { edit, undo, history, yesterday, category, wallet, ask, price, money }

/// Each is told once, and only for the newest record. It goes away by itself, or
/// with the next message. Tips and [Ideas] share one a day. Someone who already
/// does what a tip is about never gets it.
extension Tips on Controller {
  /// The record each tip was told for. Empty once it is not needed.
  Map<String, String> get _told => {
    for (final s in (settings['tips'] ?? '').split(','))
      if (s.split(':') case [final tip, final entry]) tip: entry,
  };

  void _keepTip(Tip tip, String entry) => set(
    'tips',
    {
      ..._told,
      tip.name: entry,
    }.entries.map((e) => '${e.key}:${e.value}').join(','),
  );

  bool _askedFor(Set<Do> what) =>
      notes.any((n) => what.contains(n.order?.what));

  /// Another wallet than the one the last spends came from.
  Wallet? get _otherWallet {
    final used = {
      for (final e in personal.entries)
        if (e.kind == Kind.spend || e.kind == Kind.toFamily) e.wallet,
    };
    return used.length > 1
        ? null
        : personal.ownWallets.where((w) => !used.contains(w.id)).firstOrNull;
  }

  bool _suits(Tip tip, Entry newest) {
    final mine = book.entries.where(canChange);
    String written(Entry e) =>
        dayKey(DateTime.fromMillisecondsSinceEpoch(e.at));
    return switch (tip) {
      Tip.edit => true,
      Tip.undo => !_askedFor(const {Do.undo, Do.redo, Do.remove}),
      // Enough to look back at.
      Tip.history => mine.length >= 8,
      // The first record after a day without any.
      Tip.yesterday =>
        mine.where((e) => e.day == newest.day).length == 1 &&
            mine.every((e) => e.day != _dayBefore) &&
            mine.every((e) => e.day == written(e)),
      // The app did not know where it belongs.
      Tip.category =>
        asked.contains(newest.id) &&
            !_askedFor(const {Do.newCategory}) &&
            // Not when it was just made for this one.
            book.entries.any(
              (e) => e.id != newest.id && e.budget == newest.budget,
            ) &&
            book.budgets.every((b) => _usual.contains(b.id)),
      Tip.wallet => _otherWallet != null,
      Tip.ask =>
        book.planned.isNotEmpty &&
            !_askedFor(const {
              Do.left,
              Do.afford,
              Do.spent,
              Do.wallets,
              Do.owed,
              Do.bills,
              Do.saved,
            }),
      Tip.price => !_askedFor(const {Do.amount}),
      Tip.money =>
        !shared &&
            personal.debts.isEmpty &&
            !personal.entries.any((e) => e.kind == Kind.income),
    };
  }

  String get _dayBefore => dayKey(DateTime(now.year, now.month, now.day - 1));

  static final _usual = starterBudgets.keys.toSet();

  /// What to tell after [newest], the last record in the talk.
  Tip? tipFor(Entry newest) {
    if (newest.kind != Kind.spend ||
        !canChange(newest) ||
        ideaFor(newest) != null) {
      return null;
    }
    final told = _told;
    for (final tip in Tip.values) {
      if (told[tip.name] == newest.id) return tip;
    }
    // Only for something that was written just now, and not on top of the
    // welcome.
    if (settings['ideaDay'] == today ||
        newest.day != today ||
        book.entries.where(canChange).length < 3) {
      return null;
    }
    return Tip.values
        .where((t) => !told.containsKey(t.name) && _suits(t, newest))
        .firstOrNull;
  }

  /// It was read, or put away, so it doesn't come back.
  void hideTip(Tip tip) => _keepTip(tip, '');

  /// Remembers that [tip] is on the screen for [entry].
  void noteTip(Tip tip, Entry entry) {
    if (_told[tip.name] == entry.id) return;
    _keepTip(tip, entry.id);
    set('ideaDay', today);
  }

  /// They found it by themselves, so there is nothing to tell.
  void knows(Tip tip) {
    if (!_told.containsKey(tip.name)) _keepTip(tip, '');
  }

  String tipText(Tip tip) => switch (tip) {
    Tip.edit => tr(
      'Typed something wrong? Hold your message to change or delete it.',
    ),
    Tip.undo => tr(
      'Changed your mind? Just type “undo” and I’ll take back the last one.',
    ),
    Tip.history => tr(
      'Curious where it all goes? Tap the big number at the top to look back, month by month.',
    ),
    Tip.yesterday => tr(
      'Forgot to write something down? Add the day, like “Lunch 18 yesterday”.',
    ),
    Tip.category => tr(
      'Nothing quite fits? You can make your own. Just type “New category Pets”.',
    ),
    Tip.wallet => tr(
      'Paid from another wallet? Add its name, like “Lunch 18 {wallet}”.',
      {'wallet': _otherWallet?.name ?? tr(cashName)},
    ),
    Tip.ask => tr('You can ask me things too. Try this one:'),
    Tip.price => tr(
      'Got the price wrong? Type “change it to 20” and I’ll fix the last one.',
    ),
    Tip.money => tr(
      'It’s not only for spending. “Salary 5000” and “Lent Ali 50” work here too.',
    ),
  };
}
