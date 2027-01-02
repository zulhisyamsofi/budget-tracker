import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';

/// Nobody starts with categories. Most tests are about someone who has the
/// usual six.
extension Usual on Controller {
  void setUpUsual(
    List<({String name, int sen})> wallets, {
    List<({String name, int sen})> later = const [],
    bool tour = false,
  }) {
    setUp(wallets, later: later, tour: tour);
    addOld([
      for (final MapEntry(:key, :value) in starterBudgets.entries)
        Budget(key, name: value),
    ]);
  }

  /// Sets monthly amounts, and makes the usual categories that are missing.
  void saveBudgets(Map<String, int> amounts) {
    final own = <Budget>[], ours = <Budget>[];
    for (final MapEntry(key: id, value: sen) in amounts.entries) {
      final b = book.budgets.where((b) => b.id == id).firstOrNull;
      (b != null && isShared(b) ? ours : own).add(
        b?.change(id: plainId(id), monthly: sen) ??
            Budget(id, name: starterBudgets[id]!, monthly: sen),
      );
    }
    restoreItems(
      put: own,
      remove: const [],
      putFamily: ours,
      removeFamily: const [],
    );
  }
}
