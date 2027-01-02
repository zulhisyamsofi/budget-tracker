import 'dart:convert';

import 'book.dart';
import 'controller.dart';
import 'models.dart';

/// How one finished month went.
class Recap {
  const Recap({
    required this.month,
    required this.spent,
    required this.plan,
    required this.budgets,
    required this.most,
  });

  /// As yyyy-mm.
  final String month;
  final int spent;

  /// 0 when there were no budgets.
  final int plan;

  /// The budgets that had an amount, with what went out of each.
  final List<({Budget budget, int plan, int spent})> budgets;

  /// Where most money went. Rent would win every month, so bills count only
  /// when there is nothing else.
  final ({Budget budget, int sen})? most;

  int get kept => budgets.where((b) => b.spent <= b.plan).length;
  bool get good => plan > 0 && spent <= plan;
}

/// Null when nothing was spent in [month]. [plan] has the amounts of then.
Recap? recapOf(Book book, String month, Map<String, int> plan) {
  final spends = book.spends(month);
  if (spends.isEmpty) return null;
  ({Budget budget, int sen})? most;
  for (final b in book.budgets.followedBy(book.hidden)) {
    final sen = book.spent(b.id, month);
    if (sen == 0) continue;
    if (most == null ||
        isBills(most.budget.id) ||
        !isBills(b.id) && sen > most.sen) {
      most = (budget: b, sen: sen);
    }
  }
  return Recap(
    month: month,
    spent: spends.fold(0, (sum, e) => sum + e.sen),
    plan: plan.values.fold(0, (sum, sen) => sum + sen),
    budgets: [
      for (final b in book.budgets.followedBy(book.hidden))
        if (plan[b.id] case final sen? when sen > 0)
          (budget: b, plan: sen, spent: book.spent(b.id, month)),
    ],
    most: most,
  );
}

extension Recaps on Controller {
  String get lastMonth => Book.monthOf(DateTime(now.year, now.month - 1));

  // The family's amounts are kept apart, because they go when the person leaves.
  static String _planKey(String month, {bool shared = false}) =>
      'plan${shared ? 'Family' : ''} $month';

  Map<String, int> _planNow(Book book) => {
    for (final b in book.planned)
      // The shared one took its place.
      if (!b.past || this.book.hidden.every((h) => h.id != '$apart${b.id}'))
        b.id: b.monthly,
  };

  /// What was planned for [month]. Null when nothing was kept of it.
  Map<String, int>? _planned(String month) {
    Map<String, int>? of(Book from, {bool shared = false}) =>
        switch (settings[_planKey(month, shared: shared)]) {
          final saved? => _planOf(saved),
          null when month == lastMonth => _planNow(from),
          null => null,
        };
    final own = of(personal);
    if (!family.inside) return own;
    final theirs = of(family.book, shared: true);
    if (own == null && theirs == null) return null;
    return {
      for (final MapEntry(:key, :value) in (own ?? const {}).entries)
        // See [joinBooks].
        family.book.budget(key) == null ? key : '$apart$key': value,
      ...?theirs,
    };
  }

  /// Leaves out what is damaged.
  static Map<String, int> _planOf(String saved) {
    try {
      return {
        for (final MapEntry(:key, :value) in (jsonDecode(saved) as Map).entries)
          if ((key, value) case (final String id, final int sen)) id: sen,
      };
    } catch (_) {
      return const {};
    }
  }

  /// Keeps the amounts last month ended with, so that its recap stays true when
  /// the budgets change. Called when the app opens and before such a change.
  void keepPlan() {
    if (!ready) return;
    void keep(Book book, {bool shared = false}) {
      final key = _planKey(lastMonth, shared: shared);
      if (settings.containsKey(key) || book.spends(lastMonth).isEmpty) return;
      set(key, jsonEncode(_planNow(book)));
    }

    keep(personal);
    if (family.inside) keep(family.book, shared: true);
  }

  /// How [month] went, or null while it runs, when nothing was spent in it, or
  /// when it is older than this feature.
  Recap? recap(String month) {
    if (month.compareTo(this.month) >= 0) return null;
    final plan = _planned(month);
    return plan == null ? null : recapOf(book, month, plan);
  }

  /// Last month's recap in its first week, until it was opened.
  Recap? get newRecap => now.day > 7 || settings['recapSeen'] == lastMonth
      ? null
      : recap(lastMonth);

  void sawRecap(Recap recap) {
    const key = 'recapSeen';
    if (recap.month == lastMonth && settings[key] != lastMonth) {
      set(key, lastMonth);
    }
  }
}
