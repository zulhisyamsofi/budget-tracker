import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'about.dart';
import 'auto_backup.dart';
import 'import.dart';
import 'scope.dart';
import 'widgets.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});
  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  var _wallets = false;
  var _family = false;
  final _bankName = tr('Bank');
  late final _bank = TextEditingController(text: _bankName);
  final _inBank = TextEditingController();
  final _inCash = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final c in [_bank, _inBank, _inCash]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_bank, _inBank, _inCash]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Something typed that closing the app would lose.
  bool get _typed =>
      _inBank.text.isNotEmpty ||
      _inCash.text.isNotEmpty ||
      _bank.text != _bankName;

  static int? _sen(TextEditingController c) =>
      c.text.trim().isEmpty ? 0 : parseSen(c.text);

  void _back() => setState(() => _wallets = false);

  /// Going back keeps what was typed. Leaving the app does not, so that asks.
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_wallets && !_typed,
    onPopInvokedWithResult: (popped, _) {
      if (popped) return;
      _wallets ? _back() : leaveApp(context);
    },
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final open = scope.data.family.available;
    if (_wallets) {
      final bank = _sen(_inBank), cash = _sen(_inCash);
      final ok = bank != null && cash != null && _bank.text.trim().isNotEmpty;
      return Screen(
        bottom: BigButton(
          tr('Start'),
          colour: p.mine,
          ink: p.onMine,
          onTap: !ok
              ? null
              : () {
                  scope.data.setUp([
                    (name: _bank.text.trim(), sen: bank),
                    (name: cashName, sen: cash),
                  ]);
                  if (_family) scope.data.set('space', 'family');
                },
        ),
        children: [
          BackArrow(onTap: _back),
          Text(tr('What do you have now?'), style: big(36)),
          const SizedBox(height: 10),
          Quiet(
            _family
                ? tr(
                    'First your own wallets. Your family never sees them. A rough amount is fine.',
                  )
                : tr(
                    'A rough amount is fine. You can change it or add more wallets later.',
                  ),
            size: 17,
          ),
          const SizedBox(height: 24),
          Field(tr('Name of your bank'), _bank),
          const SizedBox(height: 14),
          Field(tr('In the bank (RM)'), _inBank, hint: '0', money: true),
          const SizedBox(height: 14),
          Field(tr('In cash (RM)'), _inCash, hint: '0', money: true),
        ],
      );
    }
    final page = Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Each in its own words, for someone who can't read the rest.
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 24,
            children: [
              for (final l in Language.values)
                if (l != language)
                  LinkButton(
                    l.title,
                    onTap: () => scope.data.set('language', l.name),
                  ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
            child: Text(tr('Hello. Who is this budget for?'), style: big(38)),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 44),
              child: _card(
                tr('Just me'),
                tr('Write what you spend, and your budgets answer.'),
                p.theirs,
                p.onTheirs,
                left: true,
                onTap: () => setState(() {
                  _wallets = true;
                  _family = false;
                }),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 44),
              child: Opacity(
                opacity: open ? 1 : 0.55,
                child: _card(
                  tr('Me and my family'),
                  open
                      ? tr('Share a budget. Your own wallets stay private.')
                      : tr(
                          'Coming in a later update. You will be able to switch and keep your records.',
                        ),
                  p.mine,
                  p.onMine,
                  left: false,
                  onTap: open
                      ? () => setState(() => _wallets = _family = true)
                      : null,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 24,
              children: [
                LinkButton(
                  tr('Coming from another app? (Beta)'),
                  onTap: () => openSheet(context, const ImportSheet()),
                ),
                LinkButton(
                  tr('Restore a backup'),
                  onTap: () => openSheet(context, const RestoreSheet()),
                ),
                LinkButton(
                  tr('Privacy and disclaimer'),
                  onTap: () => openSheet(context, const AboutSheet()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    // Big text on a small phone needs more than one screen.
    final least = MediaQuery.textScalerOf(context).scale(560);
    return LayoutBuilder(
      builder: (context, box) => box.maxHeight >= least
          ? page
          : SingleChildScrollView(
              child: SizedBox(height: least, child: page),
            ),
    );
  }

  Widget _card(
    String title,
    String text,
    Color colour,
    Color ink, {
    required bool left,
    VoidCallback? onTap,
  }) => Tap(
    onTap: onTap,
    colour: colour,
    ink: ink,
    corners: BorderRadius.circular(40).copyWith(
      bottomLeft: left ? const Radius.circular(10) : null,
      bottomRight: left ? null : const Radius.circular(10),
    ),
    child: SizedBox.expand(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.bottomLeft,
          child: SizedBox(
            width: 250,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Text(title, style: big(36)),
                Text(text, style: const TextStyle(fontSize: 17)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
