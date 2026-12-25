import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/money_parser.dart';
import '../data/nudges.dart';
import 'money_sheet.dart';
import 'money_text.dart';
import 'move_motion.dart';
import 'nudges.dart';
import 'scope.dart';
import 'wallet_day.dart';
import 'widgets.dart';

/// Stands in for an amount that is hidden.
const covered = '••••';

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final book = data.personal;
    final label = Quiet(tr('in all your wallets'), size: 18);
    return Screen(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (book.wallets.length > 1)
            BigButton(
              tr('Move money'),
              colour: p.card,
              ink: p.ink,
              onTap: () => openSheet(context, const MoveSheet()),
            ),
          BigButton(
            tr('Add money in'),
            colour: p.mine,
            ink: p.onMine,
            onTap: () => openSheet(
              context,
              MoneySheet(
                title: tr('Money in'),
                amountLabel: tr('How much came in? (RM)'),
                walletLabel: tr('Into which wallet?'),
                button: tr('Add money'),
                onSave: (sen, wallet) => (
                  undo: scope.data.income(sen, wallet),
                  text: tr('{money} added to {name}', {
                    'money': rm(sen),
                    'name': book.wallet(wallet)!.name,
                  }),
                ),
              ),
            ),
          ),
        ],
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: data.hidden
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(
                          'RM $covered',
                          semanticsLabel: tr('Amounts are hidden'),
                          style: big(46),
                        ),
                        label,
                      ],
                    )
                  : MoneyText(book.allWallets, size: 46, label: label, gap: 6),
            ),
            IconButton(
              tooltip: data.hidden ? tr('Show amounts') : tr('Hide amounts'),
              onPressed: () => data.set('hide', data.hidden ? '0' : '1'),
              icon: Icon(
                data.hidden
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                color: p.ink,
              ),
            ),
          ],
        ),
        if (book.walletsSince case final since?
            when since.compareTo(data.today) < 0)
          Align(
            alignment: Alignment.centerLeft,
            // In line with the words above it.
            child: Transform.translate(
              offset: const Offset(-4, 0),
              child: LinkButton(
                tr('See another day'),
                onTap: () => openSheet(context, WalletDaySheet(since: since)),
              ),
            ),
          )
        else
          const SizedBox(height: 20),
        if (data.asksForWallets) const WalletNudge(),
        WalletRows(
          {for (final w in book.wallets) w.id: book.balance(w.id)},
          row: (id, sen, colour) {
            final wallet = book.wallet(id)!;
            return RowCard(
              wallet.name,
              value: data.hidden ? covered : amount(sen),
              valueColour: data.hidden ? null : colour,
              onTap: () => openSheet(context, WalletSheet(edit: wallet)),
            );
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: LinkButton(
              tr('Add a wallet'),
              onTap: () => openSheet(context, const WalletSheet()),
            ),
          ),
        ),
      ],
    );
  }
}

class WalletSheet extends StatefulWidget {
  const WalletSheet({super.key, this.edit, this.name, this.onAdded});
  final Wallet? edit;

  /// Fills in the name of a new wallet.
  final String? name;

  /// Gets the id of a new wallet that the chat needs for a message.
  final ValueChanged<String>? onAdded;
  @override
  State<WalletSheet> createState() => _WalletSheetState();
}

class _WalletSheetState extends State<WalletSheet> {
  late final _name = TextEditingController(
    text: widget.edit?.name ?? widget.name,
  );
  final _amount = TextEditingController();
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.edit case final wallet?) {
      final data = Scope.of(context).data;
      final now = data.personal.balance(wallet.id);
      _amount.text = now < 0 || data.hidden ? '' : amount(now);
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
    // Left empty while hidden, the balance stays as it is.
    final keep = edit != null && data.hidden && _amount.text.trim().isEmpty;
    final sen = _amount.text.trim().isEmpty ? 0 : parseSen(_amount.text);
    // Fixing the amount moves the starting point, never the records.
    final opening = keep
        ? edit.opening
        : edit == null || sen == null
        ? sen
        : edit.opening + sen - data.personal.balance(edit.id);
    return SheetFrame(
      title: edit == null ? tr('New wallet') : edit.name,
      edits: (_name.text, _amount.text),
      children: [
        Field(
          tr('Name'),
          _name,
          hint: tr('Savings account'),
          autofocus: edit == null,
        ),
        Field(
          widget.onAdded == null
              ? tr('How much is in it now? (RM)')
              // The message is about to change it.
              : tr('How much was in it before this? (RM)'),
          _amount,
          hint: edit != null && data.hidden ? covered : '0',
          money: true,
        ),
        if (edit != null)
          Quiet(
            tr(
              'Change this if it does not match your real balance. It does not count as spending or income.',
            ),
          ),
        BigButton(
          edit == null ? tr('Add wallet') : tr('Save'),
          colour: p.mine,
          ink: p.onMine,
          onTap: opening == null || _name.text.trim().isEmpty
              ? null
              : () {
                  final undo = data.saveWallet(
                    _name.text,
                    opening: opening,
                    edit: edit,
                    fix: true,
                  );
                  Navigator.pop(context);
                  if (widget.onAdded case final added?) {
                    added(data.wallets.last.id);
                  } else {
                    scope.notice.show(tr('Wallet saved'), undo);
                  }
                },
        ),
        if (edit != null && data.canRemove(edit))
          Center(
            child: LinkButton(
              tr('Remove this wallet'),
              onTap: () {
                final undo = data.removeWallet(edit);
                Navigator.pop(context);
                scope.notice.show(tr('Wallet removed'), undo);
              },
            ),
          ),
      ],
    );
  }
}

/// Moves money between two of the person's wallets, or changes [edit].
class MoveSheet extends StatefulWidget {
  const MoveSheet({super.key, this.edit});
  final Entry? edit;
  @override
  State<MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends State<MoveSheet> {
  late final _amount = TextEditingController(
    text: widget.edit == null ? '' : amount(widget.edit!.sen),
  )..addListener(() => setState(() {}));
  late String? _from = widget.edit?.wallet, _to = widget.edit?.to;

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
    final edit = widget.edit;
    final names = {for (final w in data.wallets) w.id: w.name};
    // Most often it is cash from the bank.
    final cash = cashWallet(data.wallets)?.id;
    final from = _from ?? names.keys.firstWhere((id) => id != (_to ?? cash));
    final to =
        _to ??
        (cash != null && cash != from
            ? cash
            : names.keys.firstWhere((id) => id != from));
    final sen = parseSen(_amount.text) ?? 0;
    final has =
        data.personal.balance(from) +
        (edit == null
            ? 0
            : edit.wallet == from
            ? edit.sen
            : edit.to == from
            ? -edit.sen
            : 0);
    final problem = sen <= has
        ? null
        : data.hidden
        ? tr('That is more than this wallet has.')
        : tr('There is only {money} in {name}.', {
            'money': rm(has),
            'name': names[from]!,
          });
    void save() {
      if (sen == 0 || problem != null) return;
      final undo = data.move(sen, from: from, to: to, edit: edit);
      Navigator.pop(context);
      scope.notice.show(
        tr('{money} moved to {name}', {'money': rm(sen), 'name': names[to]!}),
        undo,
      );
    }

    return SheetFrame(
      title: tr('Move money'),
      // Tapping a wallet in an empty form is nothing to lose.
      edits: edit == null ? _amount.text : (_amount.text, from, to),
      children: [
        Field(
          tr('How much? (RM)'),
          _amount,
          hint: '0',
          money: true,
          autofocus: edit == null,
          onDone: save,
        ),
        if (problem != null) Quiet(problem),
        Labelled(
          tr('From'),
          Chips(
            names,
            from,
            (id) => setState(() {
              // Picking the other one turns it around.
              _to = id == to ? from : to;
              _from = id;
            }),
          ),
        ),
        Labelled(
          tr('To'),
          Chips(
            names,
            to,
            (id) => setState(() {
              _from = id == from ? to : from;
              _to = id;
            }),
          ),
        ),
        Quiet(tr('It does not count as spending or income.')),
        BigButton(
          edit == null ? tr('Move it') : tr('Save'),
          colour: p.mine,
          ink: p.onMine,
          onTap: sen == 0 || problem != null ? null : save,
        ),
        if (edit != null)
          Center(
            child: LinkButton(
              tr('Remove it'),
              onTap: () {
                final undo = data.removeEntry(edit);
                Navigator.pop(context);
                scope.notice.show(tr('Removed'), undo);
              },
            ),
          ),
      ],
    );
  }
}
