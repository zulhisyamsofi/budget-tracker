import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/money.dart';
import 'scope.dart';
import 'wallets.dart';
import 'widgets.dart';

/// Opens [WalletPlan] over the amount that is being typed.
class WalletPlanButton extends StatelessWidget {
  const WalletPlanButton({
    super.key,
    this.amounts = const {},
    this.extra = 0,
    this.extraShared = false,
  });
  final Map<String, int> amounts;
  final int extra;
  final bool extraShared;
  @override
  Widget build(BuildContext context) => InfoButton(
    tr('Compare with your wallets'),
    onTap: () => openSheet(
      context,
      SheetFrame(
        title: tr('Your wallets'),
        children: [
          WalletPlan(amounts: amounts, extra: extra, extraShared: extraShared),
        ],
      ),
    ),
  );
}

/// What is in the person's wallets next to what the budgets still need. A
/// guide while setting budgets: it never stops anyone from saving.
class WalletPlan extends StatelessWidget {
  const WalletPlan({
    super.key,
    this.amounts = const {},
    this.extra = 0,
    this.extraShared = false,
  });

  /// Monthly amounts being typed, by budget id. The rest are as saved.
  final Map<String, int> amounts;

  /// The amount of a budget that is not saved yet.
  final int extra;
  final bool extraShared;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    int still({required bool shared}) =>
        data.book.toSpend(data.month, amounts: amounts, shared: shared);
    // All are paid from the same wallets, so both kinds count.
    final both = data.family.inside;
    final own = still(shared: false) + (extraShared ? 0 : extra);
    final family = still(shared: true) + (extraShared ? extra : 0);
    final have = data.personal.allWallets;
    final owed = data.personal.owedLater;
    final free = have - owed - own - family;
    final hidden = data.hidden;
    final (String? sum, String words) = switch (free) {
      < 0 when hidden => (null, tr('More than you have now')),
      < 0 => (rm(-free), tr('more than you have now')),
      _ when hidden => (null, tr('You have enough for this now')),
      0 => (null, tr('All of it is planned')),
      _ => (rm(free), tr('not planned yet')),
    };

    Widget line(String? sum, String words, {bool strong = false}) => Text.rich(
      TextSpan(
        children: [
          if (sum != null)
            TextSpan(
              text: '$sum ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          TextSpan(
            text: words,
            style: TextStyle(
              color: strong ? p.ink : p.quiet,
              fontWeight: strong ? FontWeight.w700 : null,
            ),
          ),
        ],
      ),
      style: TextStyle(fontSize: 15, color: p.ink),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          line(hidden ? 'RM $covered' : rm(have), tr('in your wallets')),
          if (owed > 0)
            line(hidden ? 'RM $covered' : rm(owed), tr('owed on pay later')),
          line(
            rm(own),
            both
                ? tr('still to spend in private categories')
                : tr('still to spend in your budgets'),
          ),
          if (family > 0)
            line(rm(family), tr('still to spend in shared categories')),
          line(sum, words, strong: true),
          if (family > 0)
            Quiet(tr('Others in your family may pay part of it.')),
        ],
      ),
    );
  }
}
