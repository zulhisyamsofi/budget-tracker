import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/money.dart';
import 'budget_sheets.dart';
import 'money_sheet.dart';
import 'scope.dart';
import 'widgets.dart';

class OwedScreen extends StatelessWidget {
  const OwedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final book = Scope.of(context).data.book;
    final debts = book.openDebts.toList();
    return Screen(
      bottom: BigButton(
        'Add a debt',
        onTap: () => openSheet(context, const DebtSheet()),
      ),
      children: [
        Text('Who owes who', style: big(34)),
        const SizedBox(height: 16),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Total('Owed to you', rm(book.owedTotal(toMe: true))),
            ),
            Expanded(child: Total('You owe', rm(book.owedTotal(toMe: false)))),
          ],
        ),
        const SizedBox(height: 24),
        if (debts.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 60),
            child: Quiet(
              'All settled. Nobody owes anybody.',
              size: 18,
              align: TextAlign.center,
            ),
          ),
        for (final d in debts)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: _Debt(d)),
      ],
    );
  }
}

class _Debt extends StatelessWidget {
  const _Debt(this.debt);
  final Debt debt;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final toMe = debt.owedToMe;
    final owed = scope.data.book.owed(debt);
    final colour = toMe ? p.theirs : p.mine;
    final ink = toMe ? p.onTheirs : p.onMine;
    const round = Radius.circular(30), sharp = Radius.circular(8);
    return Align(
      alignment: toMe ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        width: 312,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colour,
          borderRadius: BorderRadius.only(
            topLeft: round,
            topRight: round,
            bottomLeft: toMe ? sharp : round,
            bottomRight: toMe ? round : sharp,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      toMe ? debt.person : 'You owe ${debt.person}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                  Text(amount(owed), style: big(32).copyWith(color: ink)),
                ],
              ),
            ),
            Tap(
              colour: ink,
              ink: colour,
              radius: 23,
              padding: const EdgeInsets.symmetric(vertical: 12),
              onTap: () => openSheet(
                context,
                MoneySheet(
                  title: toMe
                      ? '${debt.person} paid you back'
                      : 'You paid ${debt.person}',
                  amountLabel: 'How much of the ${rm(owed)}?',
                  walletLabel: toMe ? 'Into which wallet?' : 'Paid from',
                  button: 'Debt paid',
                  start: owed,
                  max: owed,
                  onSave: (sen, wallet) => (
                    undo: scope.data.payDebt(debt, sen, wallet),
                    text: sen == owed
                        ? 'Settled with ${debt.person}'
                        : '${rm(owed - sen)} still to go',
                  ),
                ),
              ),
              child: const Text(
                'Debt paid',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DebtSheet extends StatefulWidget {
  const DebtSheet({super.key});
  @override
  State<DebtSheet> createState() => _DebtSheetState();
}

class _DebtSheetState extends State<DebtSheet> {
  final _person = TextEditingController();
  final _amount = TextEditingController();
  var _toMe = true;
  String? _wallet;

  @override
  void initState() {
    super.initState();
    _person.addListener(() => setState(() {}));
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _person.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final book = scope.data.book;
    final wallet = _wallet ?? book.wallets.first.id;
    final sen = parseSen(_amount.text) ?? 0;
    return SheetFrame(
      title: 'Add a debt',
      children: [
        Choice(
          const {true: 'They owe me', false: 'I owe them'},
          _toMe,
          (v) => setState(() => _toMe = v),
        ),
        Field('Who?', _person, hint: 'Name', autofocus: true),
        Field('How much? (RM)', _amount, hint: '0', money: true),
        Labelled(
          _toMe ? 'You lent it from' : 'You put it in',
          Chips(
            {for (final w in book.wallets) w.id: w.name},
            wallet,
            (id) => setState(() => _wallet = id),
          ),
        ),
        const Quiet(
          'This changes your wallet. It does not count as spending or income.',
        ),
        BigButton(
          'Save debt',
          colour: p.mine,
          ink: p.onMine,
          onTap: sen == 0 || _person.text.trim().isEmpty
              ? null
              : () {
                  final undo = scope.data.addDebt(
                    person: _person.text,
                    sen: sen,
                    owedToMe: _toMe,
                    wallet: wallet,
                  );
                  Navigator.pop(context);
                  scope.notice.show('Debt saved', undo);
                },
        ),
      ],
    );
  }
}
