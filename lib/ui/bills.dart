import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/bills.dart';
import '../data/controller.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'emoji_text.dart';
import 'motion.dart';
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

/// The same bills for the grid, one row each.
class BillsSheet extends StatefulWidget {
  const BillsSheet({super.key});
  @override
  State<BillsSheet> createState() => _BillsSheetState();
}

class _BillsSheetState extends State<BillsSheet> {
  /// What was on show at first. A paid one stays, with its tick.
  List<({Bill bill, int sen})>? _bills;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final Controller data = scope.data;
    final p = scope.palette;
    final bills = _bills ??= data.billsToPay;
    final open = {for (final b in data.billsToPay) b.bill.id};
    return SheetFrame(
      title: open.isEmpty ? tr('All paid') : tr('Still to pay'),
      children: [
        if (open.isNotEmpty) Quiet(tr('Tap one when you’ve paid it.')),
        for (final (:bill, :sen) in bills)
          Tap(
            onTap: open.contains(bill.id)
                ? () => _pay(context, bill, sen)
                : null,
            colour: p.card,
            padding: const EdgeInsets.fromLTRB(16, 14, 20, 14),
            child: Row(
              spacing: 12,
              children: [
                AnimatedSwitcher(
                  duration: isStill(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 400),
                  switchInCurve: spring,
                  transitionBuilder: (child, turn) =>
                      ScaleTransition(scale: turn, child: child),
                  child: Icon(
                    open.contains(bill.id)
                        ? Icons.radio_button_unchecked_rounded
                        : Icons.check_circle_rounded,
                    key: ValueKey(open.contains(bill.id)),
                    color: open.contains(bill.id) ? p.link : p.up,
                    size: 30,
                  ),
                ),
                Expanded(
                  child: Words(
                    bill.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(rm(sen), style: big(20)),
              ],
            ),
          ),
        if (open.isNotEmpty)
          Center(
            child: LinkButton(
              tr('Not this month'),
              onTap: () {
                _putAway(context);
                Navigator.pop(context);
              },
            ),
          )
        else
          BigButton(
            tr('Done'),
            colour: p.mine,
            ink: p.onMine,
            onTap: () => Navigator.pop(context),
          ),
      ],
    );
  }
}
