import 'dart:math';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/nudges.dart';
import 'budget_sheets.dart';
import 'motion.dart';
import 'scope.dart';
import 'widgets.dart';

/// A soft light around [child]. It breathes three times, then stays lit.
class Glow extends StatelessWidget {
  const Glow({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: isStill(context) ? Duration.zero : const Duration(seconds: 6),
      builder: (context, t, child) {
        final light = 0.75 - 0.25 * cos(t * 6 * pi);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.link, width: 2),
            boxShadow: [
              BoxShadow(
                color: p.link.withValues(alpha: 0.45 * light),
                blurRadius: 18 * light,
                spreadRadius: 1,
              ),
            ],
          ),
          position: DecorationPosition.background,
          child: Padding(padding: const EdgeInsets.all(2), child: child),
        );
      },
      child: child,
    );
  }
}

/// Yes and no to a question in the chat.
class Answers extends StatelessWidget {
  const Answers({
    super.key,
    required this.yes,
    required this.onYes,
    required this.no,
    required this.onNo,
  });
  final String yes, no;
  final VoidCallback onYes, onNo;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (text, colour, ink, onTap) in [
          (yes, p.mine, p.onMine, onYes),
          (no, p.card, p.ink, onNo),
        ])
          Tap(
            onTap: onTap,
            colour: colour,
            ink: ink,
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              text,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

/// The answers to the offer of a budget, under a reply in the chat.
class BudgetNudge extends StatelessWidget {
  const BudgetNudge(this.budget, {super.key});
  final Budget budget;
  @override
  Widget build(BuildContext context) => Answers(
    yes: tr('Set a budget'),
    onYes: () => openSheet(context, BudgetSheet(budget)),
    no: tr('Not now'),
    onNo: () => Scope.of(context).data.dontAskForBudget(budget.id),
  );
}

/// Reminds someone who skipped the first amounts. The cross ends it for good.
class WalletNudge extends StatelessWidget {
  const WalletNudge({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Tap(
        onTap: () => openSheet(context, const FirstAmountsSheet()),
        colour: p.theirs,
        ink: p.onTheirs,
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Add what you have now'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    tr('Then your wallets show the right amounts.'),
                    style: TextStyle(fontSize: 15),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: tr('Don’t remind me'),
              onPressed: scope.data.dontAskForWallets,
              icon: Icon(Icons.close_rounded, color: p.onTheirs),
            ),
          ],
        ),
      ),
    );
  }
}

/// What is in each wallet now, in one go.
class FirstAmountsSheet extends StatefulWidget {
  const FirstAmountsSheet({super.key});
  @override
  State<FirstAmountsSheet> createState() => _FirstAmountsSheetState();
}

class _FirstAmountsSheetState extends State<FirstAmountsSheet> {
  final _fields = <String, TextEditingController>{};

  TextEditingController _field(Wallet w) => _fields.putIfAbsent(
    w.id,
    () => TextEditingController()..addListener(() => setState(() {})),
  );

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final filled = [
      for (final w in data.personal.ownWallets)
        if (_field(w).text.trim().isNotEmpty) w,
    ];
    final ok =
        filled.isNotEmpty &&
        filled.every((w) => parseSen(_field(w).text) != null);
    return SheetFrame(
      title: tr('What do you have now?'),
      edits: _fields.values.any((c) => c.text.isNotEmpty),
      before: false,
      children: [
        Quiet(tr('A rough amount is fine. You can skip any.')),
        for (final w in data.personal.ownWallets)
          Field('${w.name} (RM)', _field(w), hint: '0', money: true),
        BigButton(
          tr('Save'),
          colour: p.mine,
          ink: p.onMine,
          onTap: !ok
              ? null
              : () {
                  final undos = [
                    for (final w in filled)
                      // Moves the starting point, never the records.
                      data.saveWallet(
                        w.name,
                        opening:
                            w.opening +
                            parseSen(_field(w).text)! -
                            data.personal.balance(w.id),
                        edit: w,
                      ),
                  ];
                  Navigator.pop(context);
                  scope.notice.show(tr('Wallets saved'), () {
                    for (final undo in undos.reversed) {
                      undo();
                    }
                  });
                },
        ),
      ],
    );
  }
}
