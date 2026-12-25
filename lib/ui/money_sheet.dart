import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/controller.dart';
import '../data/money.dart';
import 'scope.dart';
import 'widgets.dart';

/// An amount and a wallet. Used for money in, debts paid and savings.
class MoneySheet extends StatefulWidget {
  const MoneySheet({
    super.key,
    required this.title,
    required this.walletLabel,
    required this.button,
    required this.onSave,
    this.amountLabel,
    this.start,
    this.max,
    this.fromWallet = false,
    this.note,
  });
  final String title, walletLabel, button;
  final String? amountLabel, note;
  final int? start, max;

  /// The wallet must hold enough.
  final bool fromWallet;

  /// Makes the change and returns its message and undo.
  final ({String text, Undo undo})? Function(int sen, String wallet) onSave;
  @override
  State<MoneySheet> createState() => _MoneySheetState();
}

class _MoneySheetState extends State<MoneySheet> {
  late final _amount = TextEditingController(
    text: widget.start == null ? '' : amount(widget.start!),
  )..addListener(() => setState(() {}));
  String? _wallet;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final wallet = _wallet ?? data.personal.ownWallets.first.id;
    final sen = parseSen(_amount.text) ?? 0;
    final max = widget.max;
    final problem = max != null && sen > max
        ? tr('That is more than {money}.', {'money': rm(max)})
        : widget.fromWallet && sen > data.personal.balance(wallet)
        ? data.hidden
              ? tr('That is more than this wallet has.')
              : tr('There is only {money} in this wallet.', {
                  'money': rm(data.personal.balance(wallet)),
                })
        : null;
    void save() {
      if (sen == 0 || problem != null) return;
      final done = widget.onSave(sen, wallet);
      Navigator.pop(context);
      if (done != null) scope.notice.show(done.text, done.undo);
    }

    return SheetFrame(
      title: widget.title,
      edits: (_amount.text, wallet),
      children: [
        Field(
          widget.amountLabel ?? tr('How much? (RM)'),
          _amount,
          hint: '0',
          money: true,
          autofocus: true,
          onDone: save,
        ),
        if (problem != null) Quiet(problem),
        Labelled(
          widget.walletLabel,
          Chips(
            {for (final w in data.personal.ownWallets) w.id: w.name},
            wallet,
            (id) => setState(() => _wallet = id),
          ),
        ),
        if (widget.note != null) Quiet(widget.note!),
        BigButton(
          widget.button,
          colour: p.mine,
          ink: p.onMine,
          onTap: sen == 0 || problem != null ? null : save,
        ),
      ],
    );
  }
}
