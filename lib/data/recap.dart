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
  for (final b in book.everyBudget) {
    final sen = book.spent(b.id, month);
    if (sen == 0) continue;
    if (most == null ||
        most.budget.id == billsBudget ||
        b.id != billsBudget && sen > most.sen) {
      most = (budget: b, sen: sen);
    }
  }
  return Recap(
    month: month,
    spent: spends.fold(0, (sum, e) => sum + e.sen),
    plan: plan.values.fold(0, (sum, sen) => sum + sen),
    budgets: [
      for (final b in book.everyBudget)
        if (plan[b.id] case final sen? when sen > 0)
          (budget: b, plan: sen, spent: book.spent(b.id, month)),
    ],
    most: most,
  );
}

extension Recaps on Controller {
  String get lastMonth => Book.monthOf(DateTime(now.year, now.month - 1));

  String get _space => shared ? 'Family' : '';
  String _planKey(String month) => 'plan$_space $month';

  Map<String, int> get _planNow => {
    for (final b in book.planned) b.id: b.monthly,
  };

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
    if (!ready || settings.containsKey(_planKey(lastMonth))) return;
    if (book.spends(lastMonth).isEmpty) return;
    set(_planKey(lastMonth), jsonEncode(_planNow));
  }

  /// How [month] went, or null while it runs, when nothing was spent in it, or
  /// when it is older than this feature.
  Recap? recap(String month) {
    if (month.compareTo(this.month) >= 0) return null;
    final saved = settings[_planKey(month)];
    if (saved == null && month != lastMonth) return null;
    return recapOf(book, month, saved == null ? _planNow : _planOf(saved));
  }

  /// Last month's recap in its first week, until it was opened.
  Recap? get newRecap =>
      now.day > 7 || settings['recapSeen$_space'] == lastMonth
      ? null
      : recap(lastMonth);

  void sawRecap(Recap recap) {
    final key = 'recapSeen$_space';
    if (recap.month == lastMonth && settings[key] != lastMonth) {
      set(key, lastMonth);
    }
  }
}
