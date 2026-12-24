import 'controller.dart';
import 'models.dart';

/// Small hints for people who skipped a step. Each can be turned down for good.
extension Nudges on Controller {
  // The first categories have the same ids in both spaces.
  String get _noBudgetKey => shared ? 'noBudgetFamily' : 'noBudget';

  Set<String> get _noBudget => (settings[_noBudgetKey] ?? '')
      .split(',')
      .where((s) => s.isNotEmpty)
      .toSet();

  /// Whether the reply to [entry] offers a budget for its category: only under
  /// the newest record, and only for the first spend in that category.
  bool asksForBudget(Entry entry) =>
      entry.kind == Kind.spend &&
      canChange(entry) &&
      book.entries.lastOrNull?.id == entry.id &&
      book.budget(entry.budget)?.monthly == 0 &&
      !_noBudget.contains(entry.budget) &&
      book.entries.where((e) => e.budget == entry.budget).length == 1;

  void dontAskForBudget(String budget) =>
      set(_noBudgetKey, {..._noBudget, budget}.join(','));

  /// Nobody said yet how much is in the wallets, so what they show is wrong.
  bool get asksForWallets =>
      settings['noWallets'] != '1' &&
      wallets.every((w) => w.opening == 0) &&
      !personal.entries.any((e) => e.kind == Kind.income);

  void dontAskForWallets() => set('noWallets', '1');

  /// Offers the automatic backup once there is something to lose, and until
  /// the code is kept.
  bool get asksForBackup =>
      backup.available &&
      (backup.on
          ? !backup.codeKept
          : settings['noBackup'] != '1' && personal.entries.length >= 5);

  void dontAskForBackup() => set('noBackup', '1');
}
