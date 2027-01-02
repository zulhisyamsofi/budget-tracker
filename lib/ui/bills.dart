import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/bills.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'emoji_text.dart';
import 'scope.dart';
import 'widgets.dart';

void _pay(BuildContext context, Bill bill, int sen) {
  final scope = Scope.of(context);
  scope.notice.show(
    tr('{name} paid, {money}', {'name': bill.name, 'money': rm(sen)}),
    scope.data.payBill(bill),
  );
}

void _putAway(BuildContext context) {
  final scope = Scope.of(context);
  scope.notice.show(tr('Okay, not this month'), scope.data.putBillsAway());
}

/// The bills still to pay, as answers under a message in the chat.
class BillChips extends StatelessWidget {
  const BillChips({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (:bill, :sen) in scope.data.billsToPay)
          Tap(
            key: ValueKey(bill.id),
            onTap: () => _pay(context, bill, sen),
            colour: p.card,
            radius: 22,
            padding: const EdgeInsets.fromLTRB(12, 11, 16, 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Icon(Icons.radio_button_unchecked_rounded, color: p.link),
                Flexible(
                  child: Words(
                    '${bill.name} ${amount(sen)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: LinkButton(
            tr('Not this month'),
            onTap: () => _putAway(context),
          ),
        ),
      ],
    );
  }
}
