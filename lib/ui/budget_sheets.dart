import 'package:flutter/material.dart';

import '../data/colours.dart';
import '../data/language.dart';
import '../data/book.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/recap.dart';
import 'emoji_text.dart';
import 'home.dart';
import 'motion.dart';
import 'palette.dart';
import 'reactions.dart';
import 'scope.dart';
import 'sides.dart';
import 'wallet_plan.dart';
import 'widgets.dart';

/// One budget: what is left, its name, monthly amount and colour.
class BudgetSheet extends StatefulWidget {
  const BudgetSheet(this.budget, {super.key});
  final Budget budget;
  @override
  State<BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends State<BudgetSheet> {
  late final _name = TextEditingController(text: widget.budget.plainName);
  int? _colour;

  /// Private or shared, once it is changed here.
  bool? _shared;
  var _past = false;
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
    final sen = _amount.text.trim().isEmpty ? 0 : parseSen(_amount.text);
    final left = book.left(b, month);
    final colours = coloursOf(book.budgets);
    final bills = scope.data.billsOf(b).toList();
    return SheetFrame(
      title: b.name,
      edits: (_name.text, _amount.text, _colour, _shared, _past),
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
        if (isBills(b.id) && bills.isNotEmpty)
          Labelled(
            tr('Remembered bills'),
            Column(
              spacing: 6,
              children: [
                for (final bill in bills)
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
        Field(tr('Name'), _name, saved: true),
        Field(
          tr('Each month (RM)'),
          _amount,
          hint: '0',
          money: true,
          info: WalletPlanButton(amounts: {b.id: ?sen}),
          saved: true,
        ),
        ColourPick(
          name: _name.text,
          of: b.id,
          picked: _colour ?? colours[b.id] ?? nextColour(book.budgets),
          onPick: (colour) =>
              setState(() => _colour = colour == colours[b.id] ? null : colour),
        ),
        SidePick(
          of: b,
          shared: _shared ?? b.shared,
          onPick: (to) => setState(() => _shared = to == b.shared ? null : to),
          past: _past,
          onPast: (to) => setState(() => _past = to),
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
                    colour: _colour,
                  );
                  final saved = scope.data.book.budget(b.id) ?? b;
                  final back = changeSide(
                    scope.data,
                    saved,
                    share: _shared ?? b.shared,
                    past: _past,
                  );
                  Navigator.pop(context);
                  scope.notice.show(
                    back == null
                        ? tr('Budget saved')
                        : _shared!
                        ? tr('{name} is shared now', {'name': saved.plainName})
                        : tr('{name} is private now', {
                            'name': saved.plainName,
                          }),
                    () {
                      back?.call();
                      undo();
                    },
                  );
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
        else if (!starterBudgets.containsKey(plainId(b.id)))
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
  int? _colour;
  var _saved = false, _shared = false;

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
      edits: (_name.text, _amount.text, _colour, _shared),
      children: [
        Field(tr('Name'), _name, hint: tr('Pets'), autofocus: true),
        if (taken)
          Quiet(tr('You already have {name}.', {'name': name}), size: 17),
        Field(
          tr('Each month (RM)'),
          _amount,
          hint: '0',
          money: true,
          info: WalletPlanButton(extra: sen ?? 0, extraShared: _shared),
        ),
        Quiet(tr('You can leave the amount empty and set it later.')),
        ColourPick(
          name: _name.text,
          picked: _colour ?? nextColour(data.book.budgets),
          onPick: (colour) => setState(() => _colour = colour),
        ),
        if (data.family.inside)
          SidePick(
            shared: _shared,
            onPick: (to) => setState(() => _shared = to),
          ),
        BigButton(
          tr('Add category'),
          colour: p.mine,
          ink: p.onMine,
          onTap: name.isEmpty || taken || sen == null
              ? null
              : () {
                  _saved = true;
                  final added = data.addBudget(
                    name,
                    sen: sen,
                    colour: _colour,
                    share: _shared,
                  );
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

/// The colour of a category. It opens to all of them with a tap, and shows the
/// name the way Chat writes it.
class ColourPick extends StatefulWidget {
  const ColourPick({
    super.key,
    required this.name,
    required this.picked,
    required this.onPick,
    this.of,
  });
  final String name;
  final int picked;
  final ValueChanged<int> onPick;

  /// The category it is for, unless it is a new one.
  final String? of;
  @override
  State<ColourPick> createState() => _ColourPickState();
}

class _ColourPickState extends State<ColourPick> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final budgets = scope.data.book.budgets;
    final colours = coloursOf(budgets);
    final others = {
      for (final b in budgets)
        if (b.id != widget.of) colours[b.id]!: b.name,
    };
    final name = widget.name.trim();
    final fresh = widget.of == null;
    final other = others[widget.picked];

    Widget swatch(int colour) {
      final on = colour == widget.picked;
      final taken = others[colour];
      return Tap(
        // A new one has no colour to give in return.
        onTap: fresh && taken != null ? null : () => widget.onPick(colour),
        selected: on,
        label: taken == null
            ? tr('Colour {number}', {'number': allColours.indexOf(colour) + 1})
            : tr('Colour of {name}', {'name': taken}),
        radius: 24,
        child: SizedBox(
          height: 48,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: solid(
                  colour,
                ).withValues(alpha: taken != null && !on ? 0.35 : 1),
                border: on ? Border.all(color: p.ink, width: 3) : null,
              ),
              child: on
                  ? const Icon(Icons.check_rounded, size: 22, color: rowInk)
                  : taken == null
                  ? null
                  : Text(
                      taken.characters.first.toUpperCase(),
                      semanticsLabel: '',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.ink,
                      ),
                    ),
            ),
          ),
        ),
      );
    }

    return Labelled(
      tr('Colour'),
      Material(
        color: p.card,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Tap(
              onTap: () => setState(() => _open = !_open),
              label: tr('Choose a colour'),
              radius: 20,
              child: Container(
                constraints: const BoxConstraints(minHeight: 62),
                padding: const EdgeInsets.fromLTRB(20, 8, 18, 8),
                child: Row(
                  spacing: 12,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: solid(widget.picked),
                      ),
                    ),
                    Expanded(
                      child: name.isEmpty
                          ? const SizedBox.shrink()
                          : Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: p.theirs,
                                  borderRadius: const BorderRadius.only(
                                    topLeft: Radius.circular(14),
                                    topRight: Radius.circular(14),
                                    bottomLeft: Radius.circular(4),
                                    bottomRight: Radius.circular(14),
                                  ),
                                ),
                                child: ExcludeSemantics(
                                  child: Words(
                                    name,
                                    lines: 1,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: inkOf(
                                        solid(widget.picked),
                                        p.theirs,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                    Icon(
                      _open ? Icons.expand_less_rounded : Icons.edit_rounded,
                      size: _open ? 24 : 20,
                      color: p.quiet,
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: isStill(context)
                  ? const Duration(milliseconds: 1)
                  : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: !_open
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < allColours.length; i += 6)
                            Row(
                              children: [
                                for (final c in allColours.skip(i).take(6))
                                  Expanded(child: swatch(c)),
                              ],
                            ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                            child: Quiet(
                              other != null && !fresh
                                  ? tr(
                                      '{other} has this colour now. When you save, they swap.',
                                      {'other': other},
                                    )
                                  : fresh
                                  ? tr(
                                      'The ones with a letter belong to another category.',
                                    )
                                  : tr(
                                      'The ones with a letter belong to another category. Pick one to swap.',
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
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
          Field(
            '${b.name} (RM)',
            _field(b),
            hint: '0',
            money: true,
            // The first time there is nothing to change yet.
            saved: scope.data.book.planned.isNotEmpty,
          ),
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
            if (entry.by != null)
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
            tr('Only {who} can change this.', {
              'who': data.family.nameOf(entry.by),
            }),
            size: 17,
          ),
      ],
    );
  }
}
