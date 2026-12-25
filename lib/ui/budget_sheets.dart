import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/book.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/recap.dart';
import 'home.dart';
import 'reactions.dart';
import 'scope.dart';
import 'wallet_plan.dart';
import 'widgets.dart';

/// One budget: what is left, the latest spends and its monthly amount.
class BudgetSheet extends StatefulWidget {
  const BudgetSheet(this.budget, {super.key});
  final Budget budget;
  @override
  State<BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends State<BudgetSheet> {
  late final _name = TextEditingController(text: widget.budget.name);
  late final _amount = TextEditingController(
    text: widget.budget.monthly == 0 ? '' : amount(widget.budget.monthly),
  );

  @override
  void initState() {
    super.initState();
    _name.addListener(_changed);
    _amount.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final book = scope.data.book;
    final p = scope.palette;
    // It may have just been removed, here or by someone in the family.
    final b = book.budget(widget.budget.id) ?? widget.budget;
    final month = scope.data.month;
    final latest = book
        .spends(month)
        .where((e) => e.budget == b.id)
        .toList()
        .reversed
        .take(5);
    final sen = _amount.text.trim().isEmpty ? 0 : parseSen(_amount.text);
    final left = book.left(b, month);
    return SheetFrame(
      title: b.name,
      edits: (_name.text, _amount.text),
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Total(
                left < 0 && b.monthly > 0 ? tr('Over') : tr('Left'),
                b.monthly == 0 ? tr('Not set') : rm(left.abs()),
              ),
            ),
            Expanded(child: Total(tr('Spent'), rm(book.spent(b.id, month)))),
          ],
        ),
        if (latest.isNotEmpty)
          Labelled(
            tr('This month'),
            Column(
              spacing: 6,
              children: [
                for (final e in latest)
                  RowCard(
                    e.label,
                    sub: [
                      dayName(e.day, scope.data.now),
                      if (scope.data.shared) scope.data.family.nameOf(e.by),
                    ].join(', '),
                    value: amount(e.sen),
                  ),
              ],
            ),
          ),
        if (b.id == billsBudget && book.bills.isNotEmpty)
          Labelled(
            tr('Remembered bills'),
            Column(
              spacing: 6,
              children: [
                for (final bill in book.bills)
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            book.billPaid(bill, month)
                                ? tr('{name}, paid', {'name': bill.name})
                                : bill.name,
                            style: TextStyle(fontSize: 17, color: p.ink),
                          ),
                        ),
                        IconButton(
                          tooltip: tr('Forget {name}', {'name': bill.name}),
                          icon: Icon(Icons.close_rounded, color: p.quiet),
                          onPressed: () => scope.data.forgetBill(bill),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        Field(tr('Name'), _name),
        Field(
          tr('Each month (RM)'),
          _amount,
          hint: '0',
          money: true,
          info: WalletPlanButton(amounts: {b.id: ?sen}),
        ),
        BigButton(
          tr('Save budget'),
          colour: p.mine,
          ink: p.onMine,
          onTap: sen == null || _name.text.trim().isEmpty
              ? null
              : () {
                  scope.data.keepPlan();
                  final undo = scope.data.saveBudget(
                    b,
                    name: _name.text,
                    sen: sen,
                  );
                  Navigator.pop(context);
                  scope.notice.show(tr('Budget saved'), undo);
                },
        ),
        if (scope.data.canRemoveBudget(b))
          Center(
            child: LinkButton(
              tr('Remove this category'),
              onTap: () {
                final undo = scope.data.removeBudget(b);
                Navigator.pop(context);
                scope.notice.show(tr('Category removed'), undo);
              },
            ),
          )
        else if (!starterBudgets.containsKey(b.id))
          Quiet(tr('It can be removed once nothing is recorded in it.')),
      ],
    );
  }
}

/// Adds a budget of the person's own. [onAdded] gets its id.
class NewBudgetSheet extends StatefulWidget {
  const NewBudgetSheet({super.key, this.name = '', this.onAdded});
  final String name;
  final ValueChanged<String>? onAdded;
  @override
  State<NewBudgetSheet> createState() => _NewBudgetSheetState();
}

class _NewBudgetSheetState extends State<NewBudgetSheet> {
  late final _name = TextEditingController(text: widget.name);
  final _amount = TextEditingController();
  var _saved = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(_changed);
    _amount.addListener(_changed);
  }

  void _changed() => setState(() {});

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
    final name = _name.text.trim();
    final taken = !_saved && data.budgetNameTaken(name);
    final sen = _amount.text.trim().isEmpty ? 0 : parseSen(_amount.text);
    return SheetFrame(
      title: tr('New category'),
      edits: (_name.text, _amount.text),
      children: [
        Field(tr('Name'), _name, hint: tr('Pets'), autofocus: true),
        if (taken)
          Quiet(tr('You already have {name}.', {'name': name}), size: 17),
        Field(
          tr('Each month (RM)'),
          _amount,
          hint: '0',
          money: true,
          info: WalletPlanButton(extra: sen ?? 0),
        ),
        Quiet(tr('You can leave the amount empty and set it later.')),
        BigButton(
          tr('Add category'),
          colour: p.mine,
          ink: p.onMine,
          onTap: name.isEmpty || taken || sen == null
              ? null
              : () {
                  _saved = true;
                  final added = data.addBudget(name, sen: sen);
                  Navigator.pop(context);
                  if (widget.onAdded case final tell?) {
                    tell(added.id);
                  } else {
                    scope.notice.show(
                      tr('{name} added', {'name': name}),
                      added.undo,
                    );
                  }
                },
        ),
      ],
    );
  }
}

class Total extends StatelessWidget {
  const Total(this.label, this.value, {super.key, this.info});
  final String label, value;

  /// A button right after the label.
  final Widget? info;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(child: Quiet(label, size: 16)),
              ?info,
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: big(28).copyWith(color: p.ink)),
          ),
        ],
      ),
    );
  }
}

/// Fills in every monthly amount in one go.
class AllBudgetsSheet extends StatefulWidget {
  const AllBudgetsSheet({super.key});
  @override
  State<AllBudgetsSheet> createState() => _AllBudgetsSheetState();
}

class _AllBudgetsSheetState extends State<AllBudgetsSheet> {
  final _fields = <String, TextEditingController>{};

  /// What each field said when it was made.
  final _before = <String, String>{};

  @override
  void initState() {
    super.initState();
    final Book book = context.getInheritedWidgetOfExactType<Scope>()!.data.book;
    book.budgets.forEach(_field);
  }

  /// Someone in the family may add a budget while this is open.
  TextEditingController _field(Budget b) => _fields.putIfAbsent(b.id, () {
    final text = _before[b.id] = b.monthly == 0 ? '' : amount(b.monthly);
    return TextEditingController(text: text)
      ..addListener(() => setState(() {}));
  });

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
    final amounts = {
      for (final b in scope.data.book.budgets)
        b.id: switch (_field(b).text.trim()) {
          '' => 0,
          final text => parseSen(text),
        },
    };
    final total = amounts.values.fold(0, (sum, v) => sum + (v ?? 0));
    return SheetFrame(
      title: tr('Your budgets'),
      edits: _fields.entries.any((f) => f.value.text != _before[f.key]),
      before: false,
      children: [
        Quiet(tr('How much for each, every month? You can skip any.')),
        for (final b in scope.data.book.budgets)
          Field('${b.name} (RM)', _field(b), hint: '0', money: true),
        Total(
          tr('Each month'),
          rm(total),
          info: WalletPlanButton(
            amounts: {
              for (final MapEntry(:key, :value) in amounts.entries) key: ?value,
            },
          ),
        ),
        BigButton(
          tr('Save budgets'),
          colour: p.mine,
          ink: p.onMine,
          onTap: total == 0 || amounts.containsValue(null)
              ? null
              : () {
                  scope.data.keepPlan();
                  scope.data.saveBudgets({
                    for (final MapEntry(:key, :value) in amounts.entries)
                      key: value!,
                  });
                  Navigator.pop(context);
                },
        ),
      ],
    );
  }
}

/// Money in, debts and savings: shows what it was, and can take it back.
class EntrySheet extends StatelessWidget {
  const EntrySheet(this.entry, {super.key});
  final Entry entry;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final book = scope.data.book;
    final data = scope.data;
    final wholeDebt = entry.kind == Kind.lend || entry.kind == Kind.borrow;
    // Whether the wallet can be changed here.
    final moves =
        !data.shared &&
        const {
          Kind.income,
          Kind.lend,
          Kind.borrow,
          Kind.paidBack,
          Kind.payBack,
        }.contains(entry.kind) &&
        data.wallets.length > 1;
    return SheetFrame(
      title: describe(book, entry),
      children: [
        Quiet(
          [
            dayName(entry.day, scope.data.now),
            if (data.shared)
              tr('by {who}', {'who': data.family.nameOf(entry.by)})
            else if (!moves)
              ?book.wallet(entry.wallet)?.name,
          ].join(', '),
          size: 17,
        ),
        // The chat works out the wallet, so it must be easy to put right.
        if (moves)
          Labelled(
            tr('Wallet'),
            Chips({for (final w in data.wallets) w.id: w.name}, entry.wallet, (
              id,
            ) {
              Navigator.pop(context);
              if (id == entry.wallet) return;
              scope.notice.show(tr('Changed'), data.changeWallet(entry, id));
            }),
          ),
        if (wholeDebt)
          Quiet(tr('Removing it also removes any payments on this debt.')),
        if (data.canReact(entry)) ReactionPicker(entry),
        if (data.canChange(entry))
          BigButton(
            tr('Remove it'),
            colour: p.mine,
            ink: p.onMine,
            onTap: () {
              final undo = data.removeEntry(entry);
              Navigator.pop(context);
              scope.notice.show(tr('Removed'), undo);
            },
          )
        else
          Quiet(
            data.shared
                ? tr('Only {who} can change this.', {
                    'who': data.family.nameOf(entry.by),
                  })
                : tr('Open the Family side to change this.'),
            size: 17,
          ),
      ],
    );
  }
}
