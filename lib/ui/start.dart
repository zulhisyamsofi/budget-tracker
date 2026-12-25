import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'about.dart';
import 'auto_backup.dart';
import 'first_wallets.dart';
import 'home.dart';
import 'import.dart';
import 'motion.dart';
import 'scope.dart';
import 'tour.dart';
import 'widgets.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});
  @override
  State<StartScreen> createState() => _StartScreenState();
}

enum _Step { hello, who, wallets }

class _StartScreenState extends State<StartScreen> {
  var _step = _Step.hello;
  final _slide = GlobalKey<PageSlideState>();
  var _family = false;
  var _own = <FirstWallet>[];

  void _go(_Step step) {
    _slide.currentState?.turn(step.index - _step.index);
    setState(() => _step = step);
  }

  void _back() => _go(_Step.values[_step.index - 1]);

  /// Going back keeps the wallets. Leaving the app does not, so that asks.
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == _Step.hello && _own.isEmpty,
    onPopInvokedWithResult: (popped, _) {
      if (popped) return;
      _step == _Step.hello ? leaveApp(context) : _back();
    },
    child: PageSlide(
      key: _slide,
      child: switch (_step) {
        _Step.hello => _hello(context),
        _Step.who => _who(context),
        _Step.wallets => _wallets(context),
      },
    ),
  );

  /// The way back, and how far along this is.
  Widget _top(int step) => Row(
    children: [
      Expanded(child: BackArrow(onTap: _back)),
      StepDots(step),
      const SizedBox(width: 4),
    ],
  );

  /// Says hello by showing what the app does.
  Widget _hello(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    return Roomy(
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
        const Spacer(),
        Rise(
          delay: const Duration(milliseconds: 300),
          child: Bubble(mine: true, title: tr('Lunch'), value: '18'),
        ),
        const SizedBox(height: 10),
        Rise(
          delay: const Duration(milliseconds: 1000),
          child: Bubble(
            mine: false,
            text:
                '${tr('Got it! You have {money} left for {name}.', {'money': rm(48200), 'name': tr('Eating out')})} 😋',
          ),
        ),
        const SizedBox(height: 24),
        const Spacer(),
        Text(tr('Your budget, as easy as chatting'), style: big(42)),
        const SizedBox(height: 12),
        Quiet(
          tr('Tell it what you spend. It tells you what’s left.'),
          size: 18,
        ),
        const SizedBox(height: 24),
        BigButton(
          tr('Get started'),
          colour: p.mine,
          ink: p.onMine,
          onTap: () => _go(_Step.who),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 24,
          children: [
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
      ],
    );
  }

  void _finish() {
    final data = Scope.of(context).data;
    List<({String name, int sen})> only(bool Function(FirstWallet) test) => [
      for (final w in _own)
        if (test(w))
          (name: w.place == Place.cash ? cashName : w.name, sen: w.sen),
    ];
    final own = only((w) => w.place != Place.later);
    data.setUp(
      [
        ...own,
        // Skipped. The app asks again later.
        if (_own.isEmpty) (name: tr('Bank'), sen: 0),
        // One wallet always holds the person's own money.
        if (own.isEmpty) (name: cashName, sen: 0),
      ],
      later: only((w) => w.place == Place.later),
      tour: true,
    );
    if (_family) data.set('space', 'family');
  }

  Widget _wallets(BuildContext context) {
    final p = Scope.of(context).palette;
    final own = _own.where((w) => w.place != Place.later);
    return Screen(
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (own.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  Expanded(child: Quiet(tr('You have'), size: 17)),
                  Text(
                    rm(own.fold(0, (sum, w) => sum + w.sen)),
                    style: big(28),
                  ),
                ],
              ),
            ),
          _own.isEmpty
              ? BigButton(
                  tr('Skip for now'),
                  colour: p.card,
                  ink: p.ink,
                  onTap: _finish,
                )
              : BigButton(
                  tr('Next'),
                  colour: p.mine,
                  ink: p.onMine,
                  onTap: _finish,
                ),
        ],
      ),
      children: [
        _top(2),
        Text(tr('Where is your money?'), style: big(36)),
        const SizedBox(height: 10),
        Quiet(
          _family
              ? tr(
                  'Tap the ones you use. Your family never sees your own wallets.',
                )
              : tr('Tap the ones you use. You can add more later.'),
          size: 17,
        ),
        const SizedBox(height: 20),
        FirstWallets(_own, onChanged: (now) => setState(() => _own = now)),
      ],
    );
  }

  Widget _who(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final open = scope.data.family.available;
    void pick({required bool family}) {
      _family = family;
      _go(_Step.wallets);
    }

    return Roomy(
      children: [
        // In line with the next page.
        const SizedBox(height: 14),
        _top(1),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
          child: Text(tr('Who is this budget for?'), style: big(38)),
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
              onTap: () => pick(family: false),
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
                onTap: open ? () => pick(family: true) : null,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: LinkButton(
            tr('Coming from another app? (Beta)'),
            onTap: () => openSheet(context, const ImportSheet()),
          ),
        ),
      ],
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
