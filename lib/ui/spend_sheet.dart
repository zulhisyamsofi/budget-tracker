import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/spend_parser.dart';
import 'budget_sheets.dart';
import 'home.dart';
import 'scope.dart';
import 'widgets.dart';

/// Stands for the chip that adds a budget.
const _newBudget = '+';

/// Stands for the chip that makes the budget the app would pick.
const _usual = '+usual';

/// Stands for the chip that shows every budget.
const _allBudgets = '';

/// Adds a spend from a message, or changes one that was sent.
class SpendSheet extends StatefulWidget {
  const SpendSheet({super.key, this.budget, this.edit});
  final String? budget;
  final Entry? edit;
  @override
  State<SpendSheet> createState() => _SpendSheetState();
}

class _SpendSheetState extends State<SpendSheet> {
  late final _text = TextEditingController(
    text: switch (widget.edit) {
      final e? => '${e.label} ${amount(e.sen)}',
      null => '',
    },
  );

  /// The budget tapped by hand. It holds until the name changes.
  late String? _picked = widget.edit?.budget;
  late String _name = _read().name;
  String? _wallet;

  /// Every budget is on show, not only the ones used most.
  var _all = false;
  late String? _day = widget.edit?.day;

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      setState(() {
        final name = _read().name;
        if (name != _name) _picked = null;
        _name = name;
      });
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  ParsedSpend _read() {
    final data = context.getInheritedWidgetOfExactType<Scope>()!.data;
    final book = data.book;
    return parseSpend(
      _text.text,
      bills: book.bills,
      budgets: book.budgets,
      history: book.entries,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final book = data.book;
    final p = scope.palette;
    final read = _read();
    final sen = read.sen ?? 0;
    final budget =
        book.budget(_picked) ?? book.onShow(read.budget ?? widget.budget);
    var name = read.name;
    if (name.isEmpty && budget != null && !isBills(budget.id)) {
      name = budget.name;
    }
    final edit = widget.edit;
    // Null for an old family record that never touched this phone's wallets.
    final paidFrom = edit == null
        ? null
        : edit.wallet.isEmpty
        ? null
        : edit.wallet;
    final wallet =
        data.personal.wallet(_wallet ?? paidFrom) ??
        data.personal.wallet(data.settings['wallet']) ??
        data.wallets.first;
    final day = _day ?? data.today;
    final ready = sen > 0 && budget != null && name.isNotEmpty;
    final hint = sen == 0
        ? RegExp(r'[^\d\s,.]\d').hasMatch(_text.text)
              ? tr('Add an amount, with a space before it')
              : tr('Add an amount')
        : budget == null
        ? tr('Which budget is it for?')
        : name.isEmpty
        ? tr('Which bill is it?')
        : tr('{money} for {name}, in {category}', {
            'money': rm(sen),
            'name': name,
            'category': budget.name,
          });

    final bills = budget == null ? book.bills : data.billsOf(budget).toList();
    final shown = _all
        ? book.budgets
        : book.mostUsed(shortList, data.now, also: budget?.id);
    final usual = budget == null ? starterBudgets[read.suggest] : null;
    void pick(String id) => setState(() {
      _picked = id;
      _all = false;
    });

    void send() {
      if (!ready) return;
      final undo = data.spend(
        sen: sen,
        name: name,
        budget: budget.id,
        wallet: wallet.id,
        day: day,
        edit: widget.edit,
      );
      if (data.settings['wallet'] != wallet.id) data.set('wallet', wallet.id);
      Navigator.pop(context);
      scope.notice.show(
        widget.edit == null
            ? tr('{money} added', {'money': rm(sen)})
            : tr('Changed'),
        undo,
      );
    }

    final yesterday = dayKey(
      DateTime(data.now.year, data.now.month, data.now.day - 1),
    );
    return SheetFrame(
      title: widget.edit == null
          ? tr('What did you spend?')
          : tr('Change this'),
      edits: (_text.text, budget?.id, wallet.id, day),
      children: [
        Field(
          tr('Write it like a message'),
          _text,
          hint: tr('Lunch 18'),
          autofocus: widget.edit == null,
          saved: widget.edit != null,
          onDone: send,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Semantics(
            liveRegion: true,
            child: Text(
              hint,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
        ),
        Labelled(
          tr('Budget'),
          Chips(
            {
              // A spend from before its category was shared is still private.
              if (budget != null && book.hidden.contains(budget))
                budget.id: '${budget.name} (${tr('Private')})',
              // Which of the two is it?
              for (final id in read.either)
                if (!shown.any((b) => b.id == id)) id: book.budget(id)!.name,
              if (usual != null) _usual: tr('+ {name}', {'name': tr(usual)}),
              for (final b in shown) b.id: b.name,
              if (shown.length < book.budgets.length)
                _allBudgets: tr('See all {count}', {
                  'count': book.budgets.length,
                }),
              _newBudget: tr('+ New'),
            },
            budget?.id,
            (id) => switch (id) {
              _allBudgets => setState(() => _all = true),
              _usual => pick(data.addBudget(tr(usual!)).id),
              _newBudget => openSheet(context, NewBudgetSheet(onAdded: pick)),
              _ => pick(id),
            },
          ),
        ),
        if (book.keepsBills &&
            bills.isNotEmpty &&
            (budget == null || isBills(budget.id)))
          Labelled(
            tr('Your bills'),
            Chips(
              {
                for (final b in bills)
                  b.id: '${b.name}${book.billPaid(b, data.month) ? ' ✓' : ''}',
              },
              read.bill?.id,
              (id) {
                final bill = bills.firstWhere((b) => b.id == id);
                // Keep an amount typed for another name; else use last time's.
                final keep = read.bill == null && sen > 0;
                final last = keep ? sen : book.usual(bill);
                final text = '${bill.name} ${last == null ? '' : amount(last)}';
                _text.value = TextEditingValue(
                  text: text,
                  selection: TextSelection.collapsed(offset: text.length),
                );
              },
            ),
          ),
        if (edit == null || paidFrom != null)
          Labelled(
            tr('Paid from'),
            Chips(
              {for (final w in data.wallets) w.id: w.name},
              wallet.id,
              (id) => setState(() => _wallet = id),
            ),
          ),
        Labelled(
          tr('When'),
          Chips(
            {
              data.today: tr('Today'),
              yesterday: tr('Yesterday'),
              '': day == data.today || day == yesterday
                  ? tr('Another day')
                  : dayName(day, data.now),
            },
            day == data.today || day == yesterday ? day : '',
            (key) async {
              if (key.isNotEmpty) return setState(() => _day = key);
              final date = await showDatePicker(
                context: context,
                initialDate: parseDay(day),
                firstDate: DateTime(2000),
                lastDate: data.now,
              );
              if (date != null && mounted) {
                setState(() => _day = dayKey(date));
              }
            },
          ),
        ),
        BigButton(
          widget.edit != null ? tr('Save') : tr('Send'),
          onTap: ready ? send : null,
          colour: p.mine,
          ink: p.onMine,
        ),
        if (widget.edit case final entry?)
          Center(
            child: LinkButton(
              tr('Remove it'),
              onTap: () {
                final undo = data.removeEntry(entry);
                Navigator.pop(context);
                scope.notice.show(tr('Removed'), undo);
              },
            ),
          ),
      ],
    );
  }
}
