import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/money.dart';
import 'money_sheet.dart';
import 'scope.dart';
import 'widgets.dart';

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final book = scope.data.book;
    return Screen(
      bottom: BigButton(
        'Add money in',
        colour: p.mine,
        ink: p.onMine,
        onTap: () => openSheet(
          context,
          MoneySheet(
            title: 'Money in',
            amountLabel: 'How much came in? (RM)',
            walletLabel: 'Into which wallet?',
            button: 'Add money',
            onSave: (sen, wallet) => (
              undo: scope.data.income(sen, wallet),
              text: '${rm(sen)} added to ${book.wallet(wallet)!.name}',
            ),
          ),
        ),
      ),
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(rm(book.allWallets), style: big(46)),
        ),
        const SizedBox(height: 6),
        const Quiet('in all your wallets', size: 18),
        const SizedBox(height: 20),
        for (final w in book.wallets)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RowCard(
              w.name,
              value: amount(book.balance(w.id)),
              onTap: () => openSheet(context, WalletSheet(edit: w)),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: LinkButton(
              'Add a wallet',
              onTap: () => openSheet(context, const WalletSheet()),
            ),
          ),
        ),
      ],
    );
  }
}

class WalletSheet extends StatefulWidget {
  const WalletSheet({super.key, this.edit});
  final Wallet? edit;
  @override
  State<WalletSheet> createState() => _WalletSheetState();
}

class _WalletSheetState extends State<WalletSheet> {
  late final _name = TextEditingController(text: widget.edit?.name);
  final _amount = TextEditingController();
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.edit case final wallet?) {
      final now = Scope.of(context).data.book.balance(wallet.id);
      _amount.text = now < 0 ? '' : amount(now);
    }
    _name.addListener(() => setState(() {}));
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final edit = widget.edit;
    final sen = _amount.text.trim().isEmpty ? 0 : parseSen(_amount.text);
    // Fixing the amount moves the starting point, never the records.
    final opening = edit == null || sen == null
        ? sen
        : edit.opening + sen - data.book.balance(edit.id);
    return SheetFrame(
      title: edit == null ? 'New wallet' : edit.name,
      children: [
        Field('Name', _name, hint: 'Savings account', autofocus: edit == null),
        Field('How much is in it now? (RM)', _amount, hint: '0', money: true),
        if (edit != null)
          const Quiet(
            'Change this if it does not match your real balance. It does not '
            'count as spending or income.',
          ),
        BigButton(
          edit == null ? 'Add wallet' : 'Save',
          colour: p.mine,
          ink: p.onMine,
          onTap: opening == null || _name.text.trim().isEmpty
              ? null
              : () {
                  final undo = data.saveWallet(
                    _name.text,
                    opening: opening,
                    edit: edit,
                  );
                  Navigator.pop(context);
                  scope.notice.show('Wallet saved', undo);
                },
        ),
        if (edit != null && data.canRemove(edit))
          Center(
            child: LinkButton(
              'Remove this wallet',
              onTap: () {
                final undo = data.removeWallet(edit);
                Navigator.pop(context);
                scope.notice.show('Wallet removed', undo);
              },
            ),
          ),
      ],
    );
  }
}
