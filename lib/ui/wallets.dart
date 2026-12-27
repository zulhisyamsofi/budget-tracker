import 'dart:math';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/money_parser.dart';
import '../data/nudges.dart';
import '../data/tour.dart';
import 'aim.dart';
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
    final owed = book.owedLater;
    final label = Quiet(
      owed == 0 || data.hidden
          ? tr('in all your wallets')
          : tr('in all your wallets, without the {money} you owe', {
              'money': rm(owed),
            }),
      size: 18,
    );
    return Screen(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (book.wallets.length > 1)
            Aimed(
              Aim.move,
              child: BigButton(
                tr('Move money'),
                colour: p.card,
                ink: p.ink,
                onTap: () => openSheet(context, const MoveSheet()),
              ),
            ),
          Aimed(
            Aim.moneyIn,
            child: BigButton(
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
          ),
        ],
      ),
      children: [
        Aimed(
          Aim.total,
          child: Row(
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
                    : MoneyText(
                        book.allWallets,
                        size: 46,
                        label: label,
                        gap: 6,
                        colour: book.allWallets < 0 ? p.down : null,
                      ),
              ),
              Aimed(
                Aim.hide,
                child: IconButton(
                  tooltip: data.hidden
                      ? tr('Show amounts')
                      : tr('Hide amounts'),
                  onPressed: () => data.set('hide', data.hidden ? '0' : '1'),
                  icon: Icon(
                    data.hidden
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: p.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (book.walletsSince case final since?
            when since.compareTo(data.today) < 0)
          Align(
            alignment: Alignment.centerLeft,
            // In line with the words above it.
            child: Transform.translate(
              offset: const Offset(-4, 0),
              child: Aimed(
                Aim.day,
                child: LinkButton(
                  tr('See another day'),
                  onTap: () => openSheet(context, WalletDaySheet(since: since)),
                ),
              ),
            ),
          )
        else
          const SizedBox(height: 20),
        if (data.asksForWallets) const WalletNudge(),
        WalletRows(
          {
            for (final later in [false, true])
              for (final w in book.wallets)
                if (w.later == later) w.id: book.balance(w.id),
          },
          row: (id, sen, colour) {
            final wallet = book.wallet(id)!;
            return Aimed(
              wallet.id == book.wallets.first.id
                  ? Aim.wallet
                  : wallet.later
                  ? Aim.later
                  : null,
              child: RowCard(
                wallet.name,
                sub: data.asksIfLater(wallet)
                    ? tr('Is this pay later? Tap to set it up.')
                    : !wallet.later
                    ? null
                    : _laterLine(wallet, sen, hidden: data.hidden),
                value: data.hidden ? covered : amount(sen),
                valueColour: data.hidden ? null : colour,
                onTap: () => openSheet(context, WalletSheet(edit: wallet)),
              ),
            );
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Aimed(
              Aim.addWallet,
              child: LinkButton(
                tr('Add a wallet'),
                onTap: () => openSheet(context, const WalletSheet()),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Says what the amount of a pay later wallet means.
String _laterLine(Wallet wallet, int sen, {required bool hidden}) {
  final limit = wallet.limit;
  final left = (limit ?? 0) + sen;
  return hidden
      ? tr('Pay later')
      : limit == null
      ? sen < 0
            ? tr('Pay later, you owe this')
            : tr('Pay later, nothing owed')
      : left < 0
      ? tr('Pay later, {money} over the limit', {'money': rm(-left)})
      : tr('Pay later, {money} left to use', {'money': rm(left)});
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
  final _limit = TextEditingController();
  var _started = false;

  /// Pay later or not, once it was picked by hand.
  bool? _picked;

  /// What the wallet has now, or what is owed on it. Below zero when it is the
  /// other way round, which the field can't show.
  int _now = 0;

  /// Its name can't say so when it is the only one with the person's money.
  bool get _canBeLater => switch (widget.edit) {
    final edit? => !Scope.of(context).data.isLastOwn(edit),
    null => true,
  };

  bool get _later =>
      _canBeLater && (_picked ?? widget.edit?.later ?? soundsLater(_name.text));

  /// Fills in what is known when the sheet shows this kind of wallet.
  void _fill(bool later) {
    final wallet = widget.edit;
    if (wallet == null) return;
    final data = Scope.of(context).data;
    final has = data.personal.balance(wallet.id);
    var limit = wallet.limit;
    if (wallet.later == later) {
      _now = later ? -has : has;
    } else if (!later) {
      _now = 0;
    } else if (has < 0) {
      _now = -has;
    } else {
      // Most likely the limit was put in as if it was money, and what went out
      // since then is owed.
      _now = max(0, wallet.opening - has);
      final first = wallet.fixes.values.fold(
        wallet.opening,
        (sum, sen) => sum - sen,
      );
      limit = first > 0 ? first : null;
    }
    _amount.text = _now < 0 || data.hidden ? '' : amount(_now);
    _limit.text = limit == null || data.hidden && !wallet.later
        ? ''
        : amount(limit);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.edit case final wallet?) {
      if (Scope.of(context).data.asksIfLater(wallet)) _picked = true;
      _fill(_later);
    }
    _name.addListener(() => setState(() {}));
    _amount.addListener(() => setState(() {}));
    _limit.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _limit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final edit = widget.edit;
    final later = _later;
    // An amount that the field can't show stays as it is when left empty.
    final unseen = edit != null && (data.hidden || _now < 0);
    final sen = _amount.text.trim().isEmpty
        ? (unseen ? _now : 0)
        : parseSen(_amount.text);
    final limit = _limit.text.trim().isEmpty ? 0 : parseSen(_limit.text);
    // Fixing the amount moves the starting point, never the records.
    final opening = sen == null
        ? null
        : (later ? -sen : sen) +
              (edit == null
                  ? 0
                  : edit.opening - data.personal.balance(edit.id));
    return SheetFrame(
      title: edit == null ? tr('New wallet') : edit.name,
      edits: (_name.text, _amount.text, _limit.text, later),
      children: [
        Field(
          tr('Name'),
          _name,
          hint: tr('Savings account'),
          autofocus: edit == null,
          saved: edit != null,
        ),
        if (_canBeLater)
          Choice(
            {false: tr('My money'), true: tr('Pay later')},
            later,
            (picked) => setState(() {
              if (picked == later) return;
              _picked = picked;
              _fill(picked);
            }),
          ),
        Field(
          later
              ? widget.onAdded == null
                    ? tr('How much do you owe on it now? (RM)')
                    : tr('How much did you owe on it before this? (RM)')
              : widget.onAdded == null
              ? tr('How much is in it now? (RM)')
              // The message is about to change it.
              : tr('How much was in it before this? (RM)'),
          _amount,
          hint: edit != null && data.hidden
              ? covered
              : _now < 0
              ? amount(_now)
              : '0',
          money: true,
          saved: edit != null,
        ),
        if (later) ...[
          Field(
            tr('Limit, if you like (RM)'),
            _limit,
            hint: '500',
            money: true,
            saved: edit != null,
          ),
          Quiet(
            tr(
              'Also for credit cards. What you spend from it shows under Owed until you pay it back.',
            ),
          ),
        ] else if (edit != null)
          Quiet(
            tr(
              'Write what is in it right now, after everything you have added here. It does not count as spending or income.',
            ),
          ),
        BigButton(
          edit == null ? tr('Add wallet') : tr('Save'),
          colour: p.mine,
          ink: p.onMine,
          onTap: opening == null || limit == null || _name.text.trim().isEmpty
              ? null
              : () {
                  final undo = data.saveWallet(
                    _name.text,
                    opening: opening,
                    edit: edit,
                    fix: true,
                    later: later,
                    limit: limit == 0 ? null : limit,
                  );
                  final saved = edit ?? data.wallets.last;
                  if (!later && soundsLater(_name.text)) data.notLater(saved);
                  Navigator.pop(context);
                  if (widget.onAdded case final added?) {
                    added(saved.id);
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
    // Only the person's own money can be moved. The chat can also take it from
    // a pay later wallet, when that is what they wrote.
    final own = [
      for (final w in data.wallets)
        if (data.personal.ownWallets.contains(w) || w.id == edit?.wallet) w.id,
    ];
    // Most often it is cash from the bank.
    final cash = cashWallet(data.wallets)?.id;
    final from =
        _from ??
        own.firstWhere((id) => id != (_to ?? cash), orElse: () => own.first);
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
    final problem = sen <= has || data.personal.wallet(from)!.later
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
      edits: (_amount.text, from, to),
      children: [
        Field(
          tr('How much? (RM)'),
          _amount,
          hint: '0',
          money: true,
          autofocus: edit == null,
          saved: edit != null,
          onDone: save,
        ),
        if (problem != null) Quiet(problem),
        Labelled(
          tr('From'),
          Chips(
            {for (final id in own) id: names[id]!},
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
            {
              for (final id in names.keys)
                // The only one to move from can't be where it goes.
                if (own.length > 1 || id != own.single) id: names[id]!,
            },
            to,
            (id) => setState(() {
              _from = id != from
                  ? from
                  : own.contains(to)
                  ? to
                  : own.firstWhere((other) => other != id);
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
