import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/book.dart';
import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/tour.dart';
import 'aim.dart';
import 'budget_sheets.dart';
import 'home.dart' show shortList;
import 'money_sheet.dart';
import 'motion.dart';
import 'scope.dart';
import 'widgets.dart';

class OwedScreen extends StatefulWidget {
  const OwedScreen({super.key});
  @override
  State<OwedScreen> createState() => _OwedScreenState();
}

/// What is owed on a pay later wallet, looking like a debt to its company. It
/// has the id of the wallet and is never saved.
Iterable<Debt> _later(Book book) => [
  for (final w in book.wallets)
    if (w.later) Debt(w.id, person: w.name, owedToMe: false),
];

/// What is still owed, by the id of the debt or the pay later wallet.
Map<String, int> _owed(Book book) => {
  for (final d in book.openDebts) d.id: book.owed(d),
  for (final w in book.wallets)
    if (book.owedOn(w) case final owed when owed > 0) w.id: owed,
};

class _OwedScreenState extends State<OwedScreen> {
  /// What was owed the last time, by debt.
  var _last = <String, int>{};

  /// Debts that were just settled, and what was still owed. They stay in the
  /// list until they have left it for everyone to see.
  final _leaving = <String, int>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = _owed(Scope.of(context).data.book);
    _leaving.removeWhere((id, _) => now.containsKey(id));
    if (!isStill(context)) {
      for (final MapEntry(:key, :value) in _last.entries) {
        if (!now.containsKey(key)) _leaving[key] = value;
      }
    }
    _last = now;
  }

  @override
  Widget build(BuildContext context) {
    final book = Scope.of(context).data.book;
    final owed = _owed(book);
    final debts = [
      for (final d in [...book.debts, ..._later(book)])
        if (_last.containsKey(d.id) || _leaving.containsKey(d.id)) d,
    ];
    return Screen(
      bottom: Aimed(
        Aim.addDebt,
        child: BigButton(
          tr('Add a debt'),
          onTap: () => openSheet(context, const DebtSheet()),
        ),
      ),
      children: [
        Text(tr('Who owes who'), style: big(34)),
        const SizedBox(height: 16),
        Aimed(
          Aim.bothSides,
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Total(tr('Owed to you'), rm(book.owedTotal(toMe: true))),
              ),
              Expanded(
                child: Total(
                  tr('You owe'),
                  rm(book.owedTotal(toMe: false) + book.owedLater),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (debts.isEmpty)
          Padding(
            padding: EdgeInsets.only(top: 60),
            child: Quiet(
              tr('All settled. Nobody owes anybody.'),
              size: 18,
              align: TextAlign.center,
            ),
          ),
        for (final d in debts)
          if (_leaving[d.id] case final owed?)
            _Settling(
              key: ValueKey('${d.id} settled'),
              onDone: () => setState(() => _leaving.remove(d.id)),
              child: _Debt(d, owed, settled: true),
            )
          else
            Padding(
              key: ValueKey(d.id),
              padding: const EdgeInsets.only(bottom: 10),
              child: _Debt(d, owed[d.id]!),
            ),
      ],
    );
  }
}

/// Stamps a paid debt, throws it off the screen and closes the gap.
class _Settling extends StatefulWidget {
  const _Settling({super.key, required this.onDone, required this.child});
  final VoidCallback onDone;
  final _Debt child;
  @override
  State<_Settling> createState() => _SettlingState();
}

class _SettlingState extends State<_Settling>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );
  var _hit = false;

  @override
  void initState() {
    super.initState();
    _run
      ..addListener(() {
        if (_hit || _run.value < 0.28) return;
        _hit = true;
        HapticFeedback.mediumImpact();
      })
      ..forward().whenComplete(() {
        if (mounted) widget.onDone();
      });
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      Interval(begin, end, curve: curve).transform(_run.value);

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final toMe = widget.child.debt.owedToMe;
    final ink = toMe ? p.onTheirs : p.onMine;
    final back = toMe ? p.theirs : p.mine;
    final stamp = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: back,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ink, width: 4),
      ),
      child: Text(tr('Settled'), style: big(32).copyWith(color: ink)),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _run,
          child: widget.child,
          builder: (context, child) {
            // The panel closes, the stamp comes down, and the card is thrown.
            final down = _at(0.16, 0.28, Curves.easeInCubic);
            final shake = _at(0.28, 0.44);
            final gone = _at(0.6, 0.82, Curves.easeInCubic);
            final wind = sin(pi * _at(0.5, 0.64));
            return Align(
              alignment: Alignment.topCenter,
              heightFactor: 1 - _at(0.78, 1, Curves.easeInOutCubic),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Transform.translate(
                  offset: Offset(
                    5 * (1 - shake) * sin(5 * pi * shake) -
                        16 * wind +
                        620 * gone,
                    -30 * gone,
                  ),
                  child: Transform.rotate(
                    angle: -0.03 * wind + 0.28 * gone,
                    child: Stack(
                      alignment: toMe
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      children: [
                        child!,
                        if (down > 0)
                          SizedBox(
                            width: _Debt.width,
                            child: Center(
                              child: Transform.rotate(
                                angle: -0.14 - 0.2 * (1 - down),
                                child: Transform.scale(
                                  scale:
                                      1 +
                                      2 * (1 - down) -
                                      0.08 * sin(pi * _at(0.28, 0.38)),
                                  child: Opacity(
                                    opacity: min(1, down * 3),
                                    child: stamp,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Debt extends StatelessWidget {
  const _Debt(this.debt, this.owed, {this.settled = false});
  static const width = 312.0;
  final Debt debt;
  final int owed;

  /// The stamp goes where the button's text was.
  final bool settled;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final toMe = debt.owedToMe;
    final later = scope.data.personal.wallet(debt.id);
    final colour = toMe ? p.theirs : p.mine;
    final ink = toMe ? p.onTheirs : p.onMine;
    const round = Radius.circular(30), sharp = Radius.circular(8);
    return Align(
      alignment: toMe ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        width: width,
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
                      toMe
                          ? debt.person
                          : tr('You owe {person}', {'person': debt.person}),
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
            Aimed(
              later == null ? Aim.debt : Aim.bill,
              child: Tap(
                colour: ink,
                ink: colour,
                radius: 23,
                padding: const EdgeInsets.symmetric(vertical: 12),
                onTap: () => openSheet(
                  context,
                  later != null
                      ? PayBillSheet(later)
                      : MoneySheet(
                          title: toMe
                              ? tr('{person} paid you back', {
                                  'person': debt.person,
                                })
                              : tr('You paid {person}', {
                                  'person': debt.person,
                                }),
                          amountLabel: tr('How much of the {money}?', {
                            'money': rm(owed),
                          }),
                          walletLabel: toMe
                              ? tr('Into which wallet?')
                              : tr('Paid from'),
                          button: tr('Debt paid'),
                          start: owed,
                          max: owed,
                          onSave: (sen, wallet) => (
                            undo: scope.data.payDebt(debt, sen, wallet),
                            text: sen == owed
                                ? tr('Settled with {person}', {
                                    'person': debt.person,
                                  })
                                : tr('{money} still to go', {
                                    'money': rm(owed - sen),
                                  }),
                          ),
                        ),
                ),
                child: Text(
                  settled
                      ? ''
                      : later != null
                      ? tr('Pay bill')
                      : tr('Debt paid'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pays what a pay later wallet asks for, in one amount. It may be less than
/// what is owed here, because of newer spends, or more, because of fees.
class PayBillSheet extends StatefulWidget {
  const PayBillSheet(this.wallet, {super.key});
  final Wallet wallet;
  @override
  State<PayBillSheet> createState() => _PayBillSheetState();
}

class _PayBillSheetState extends State<PayBillSheet> {
  late final int _owed = context
      .getInheritedWidgetOfExactType<Scope>()!
      .data
      .personal
      .owedOn(widget.wallet);
  late final _amount = TextEditingController(text: amount(_owed))
    ..addListener(() => setState(() {}));
  String? _from;

  /// Where the part above what is owed counts. Empty is nowhere.
  var _budget = '';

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
    final book = data.personal;
    final name = widget.wallet.name;
    final own = {for (final w in book.ownWallets) w.id: w.name};
    // The same way as the last time.
    final last = book.entries
        .where((e) => e.to == widget.wallet.id && own.containsKey(e.wallet))
        .lastOrNull
        ?.wallet;
    final from = _from ?? last ?? own.keys.first;
    final sen = parseSen(_amount.text) ?? 0;
    final more = sen - _owed;
    void save() {
      if (sen == 0) return;
      final undo = data.payLater(
        widget.wallet,
        sen,
        from,
        extraBudget: _budget.isEmpty ? null : _budget,
      );
      Navigator.pop(context);
      scope.notice.show(
        more >= 0
            ? tr('Settled with {person}', {'person': name})
            : tr('{money} still to go', {'money': rm(-more)}),
        undo,
      );
    }

    return SheetFrame(
      title: tr('Pay {name}', {'name': name}),
      edits: (_amount.text, from, _budget),
      children: [
        Field(
          tr('How much is the bill? (RM)'),
          _amount,
          hint: '0',
          money: true,
          autofocus: true,
          onDone: save,
        ),
        if (sen > 0)
          Quiet(
            more == 0
                ? tr('This is all you owe here.')
                : more < 0
                ? tr('You will still owe {money}, for the next bill.', {
                    'money': rm(-more),
                  })
                : tr(
                    'That is {money} more than you owe here, maybe fees or a spend you did not add. You will owe nothing after this.',
                    {'money': rm(more)},
                  ),
          ),
        if (sen > 0 && more > 0)
          Labelled(
            tr('Count the extra {money} in a budget?', {'money': rm(more)}),
            Chips(
              {
                '': tr('No'),
                for (final b in book.mostUsed(shortList, data.now))
                  // Bills go by name, and come back every month.
                  if (b.id != billsBudget) b.id: b.name,
              },
              _budget,
              (id) => setState(() => _budget = id),
            ),
          ),
        Labelled(
          tr('Paid from'),
          Chips(own, from, (id) => setState(() => _from = id)),
        ),
        BigButton(
          tr('Bill paid'),
          colour: p.mine,
          ink: p.onMine,
          onTap: sen == 0 ? null : save,
        ),
      ],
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
    final wallet = _wallet ?? scope.data.personal.ownWallets.first.id;
    final sen = parseSen(_amount.text) ?? 0;
    return SheetFrame(
      title: tr('Add a debt'),
      edits: (_person.text, _amount.text, _toMe, wallet),
      children: [
        Choice(
          {true: tr('They owe me'), false: tr('I owe them')},
          _toMe,
          (v) => setState(() => _toMe = v),
        ),
        Field(tr('Who?'), _person, hint: tr('Name'), autofocus: true),
        Field(tr('How much? (RM)'), _amount, hint: '0', money: true),
        Labelled(
          _toMe ? tr('You lent it from') : tr('You put it in'),
          Chips(
            {for (final w in scope.data.personal.ownWallets) w.id: w.name},
            wallet,
            (id) => setState(() => _wallet = id),
          ),
        ),
        Quiet(
          tr(
            'This changes your wallet. It does not count as spending or income.',
          ),
        ),
        BigButton(
          tr('Save debt'),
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
                  scope.notice.show(tr('Debt saved'), undo);
                },
        ),
      ],
    );
  }
}
