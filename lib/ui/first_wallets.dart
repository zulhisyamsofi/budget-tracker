import 'package:flutter/material.dart';

import '../data/clean.dart';
import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'emoji_text.dart';
import 'scope.dart';
import 'widgets.dart';

/// The places people keep money in, or owe it to.
enum Place {
  bank(Icons.account_balance_rounded, [
    'Maybank',
    'CIMB',
    'Public Bank',
    'RHB',
    'Bank Islam',
    'BSN',
    'Hong Leong',
    'AmBank',
  ]),
  ewallet(Icons.phone_iphone_rounded, [
    'Touch ’n Go',
    'GrabPay',
    'ShopeePay',
    'Boost',
    'Setel',
  ]),
  cash(Icons.payments_rounded, []),
  later(Icons.credit_card_rounded, ['SPayLater', 'Atome', 'Grab PayLater']);

  const Place(this.icon, this.known);
  final IconData icon;

  /// Names to pick instead of typing.
  final List<String> known;

  String get title => switch (this) {
    bank => tr('Bank'),
    ewallet => tr('E-wallet'),
    cash => tr(cashName),
    later => tr('Pay later'),
  };
  String get example => switch (this) {
    bank => 'Maybank, CIMB…',
    ewallet => 'Touch ’n Go, GrabPay…',
    cash => tr('What you carry with you'),
    later => tr('SPayLater, credit card…'),
  };
  String get another => switch (this) {
    bank => tr('Another bank'),
    ewallet => tr('Another e-wallet'),
    cash => title,
    later => tr('Another pay later'),
  };
}

/// A wallet that is not saved yet. For [Place.later], [sen] is what is owed.
typedef FirstWallet = ({Place place, String name, int sen});

/// One row for each wallet, and one to add each kind.
class FirstWallets extends StatelessWidget {
  const FirstWallets(this.wallets, {super.key, required this.onChanged});
  final List<FirstWallet> wallets;
  final ValueChanged<List<FirstWallet>> onChanged;

  void _open(BuildContext context, Place place, [FirstWallet? edit]) =>
      openSheet(
        context,
        _WalletSheet(
          place,
          edit: edit,
          taken: {
            for (final w in wallets)
              if (w != edit) w.name.toLowerCase(),
          },
          onSave: (now) => onChanged([
            for (final w in wallets)
              if (w != edit) w else ?now,
            if (edit == null) ?now,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      for (final place in Place.values) ...[
        for (final w in wallets)
          if (w.place == place)
            _Row(
              place,
              w.name,
              sub: place == Place.later
                  ? tr('You owe')
                  : w.name == place.title
                  ? null
                  : place.title,
              value: amount(w.sen),
              onTap: () => _open(context, place, w),
            ),
        if (place != Place.cash || !wallets.any((w) => w.place == place))
          if (wallets.any((w) => w.place == place))
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: LinkButton(
                  place.another,
                  onTap: () => _open(context, place),
                ),
              ),
            )
          else
            _Row(
              place,
              place.title,
              sub: place.example,
              onTap: () => _open(context, place),
            ),
      ],
    ],
  );
}

class _Row extends StatelessWidget {
  const _Row(
    this.place,
    this.title, {
    this.sub,
    this.value,
    required this.onTap,
  });
  final Place place;
  final String title;
  final String? sub, value;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final filled = value != null;
    return Tap(
      onTap: onTap,
      colour: p.card,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
        child: Row(
          spacing: 14,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: filled ? p.mine : p.theirs,
                shape: BoxShape.circle,
              ),
              child: Icon(place.icon, color: filled ? p.onMine : p.onTheirs),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Words(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (sub != null) Quiet(sub!),
                ],
              ),
            ),
            if (filled)
              Text(value!, style: big(23))
            else
              Icon(Icons.add_rounded, color: p.link, size: 28),
          ],
        ),
      ),
    );
  }
}

class _WalletSheet extends StatefulWidget {
  const _WalletSheet(
    this.place, {
    this.edit,
    required this.taken,
    required this.onSave,
  });
  final Place place;
  final FirstWallet? edit;

  /// The names of the other wallets.
  final Set<String> taken;

  /// Gets null when it is removed.
  final ValueChanged<FirstWallet?> onSave;
  @override
  State<_WalletSheet> createState() => _WalletSheetState();
}

class _WalletSheetState extends State<_WalletSheet> {
  late final _name = TextEditingController(text: widget.edit?.name)
    ..addListener(() => setState(() {}));
  late final _amount = TextEditingController(
    text: (widget.edit?.sen ?? 0) == 0 ? '' : amount(widget.edit!.sen),
  )..addListener(() => setState(() {}));

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final place = widget.place;
    final cash = place == Place.cash;
    final typed = cleanText(_name.text).trim();
    // Without a name it is just "Bank".
    final name = typed.isEmpty ? place.title : typed;
    final taken = widget.taken.contains(name.toLowerCase());
    final sen = _amount.text.trim().isEmpty ? 0 : parseSen(_amount.text);
    final known = [
      ...place.known,
      if (place == Place.later) tr('Credit card'),
    ].where((n) => !widget.taken.contains(n.toLowerCase()));
    return SheetFrame(
      title: place.title,
      edits: (_name.text, _amount.text),
      children: [
        if (!cash) ...[
          Labelled(
            tr('Which one?'),
            Chips<String>(
              {for (final n in known) n: n},
              typed,
              (n) => _name.text = n == typed ? '' : n,
            ),
          ),
          Field(tr('Or type its name'), _name, hint: place.title),
        ],
        Field(
          place == Place.later
              ? tr('How much do you owe on it now? (RM)')
              : cash
              ? tr('How much cash do you have? (RM)')
              : tr('How much is in it now? (RM)'),
          _amount,
          hint: '0',
          money: true,
          autofocus: cash,
        ),
        Quiet(
          taken
              ? tr('You already have {name}.', {'name': name})
              : tr('A rough amount is fine.'),
        ),
        BigButton(
          widget.edit == null ? tr('Add') : tr('Save'),
          colour: p.mine,
          ink: p.onMine,
          onTap: sen == null || taken
              ? null
              : () {
                  widget.onSave((place: place, name: name, sen: sen));
                  Navigator.pop(context);
                },
        ),
        if (widget.edit != null)
          Center(
            child: LinkButton(
              tr('Remove this wallet'),
              onTap: () {
                widget.onSave(null);
                Navigator.pop(context);
              },
            ),
          ),
      ],
    );
  }
}
