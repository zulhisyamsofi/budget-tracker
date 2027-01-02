import 'dart:math';

import 'controller.dart';
import 'models.dart';
import 'recap.dart';

/// Bills that come back each month.
extension Bills on Controller {
  String get _laterKey => shared ? 'billsLaterFamily' : 'billsLater';

  /// Bills put away until next month, by id.
  Set<String> get _later => switch ((settings[_laterKey] ?? '').split(' ')) {
    [final month, final ids] when month == this.month => ids.split(',').toSet(),
    _ => {},
  };

  /// Bills paid last month and not yet in this one, with what each cost. One
  /// shows from three days before the day it was paid on last month.
  List<({Bill bill, int sen})> get billsToPay {
    if (!book.keepsBills) return const [];
    final later = _later;
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    return [
      for (final bill in book.bills)
        if (!later.contains(bill.id) && !book.billPaid(bill, month))
          if (book.spends(lastMonth).where((e) => e.bill == bill.id).lastOrNull
              case final last?
              when now.day >= min(parseDay(last.day).day, lastDay) - 3)
            (bill: bill, sen: last.sen),
    ];
  }

  /// Records [bill] for what it cost last time, from the same wallet if it was
  /// paid from this phone.
  Undo payBill(Bill bill) {
    final last = book.entries.lastWhere((e) => e.bill == bill.id);
    final paidFrom = shared ? walletSide(last)?.wallet : last.wallet;
    final wallet =
        personal.wallet(paidFrom) ??
        personal.wallet(settings['wallet']) ??
        wallets.first;
    return spend(
      sen: last.sen,
      name: bill.name,
      budget: billsBudget,
      wallet: wallet.id,
    );
  }

  /// Stops asking about the bills on show until next month.
  Undo putBillsAway() {
    final key = _laterKey, before = settings[key] ?? '';
    set(
      key,
      '$month ${{..._later, for (final b in billsToPay) b.bill.id}.join(',')}',
    );
    return () => set(key, before);
  }
}
