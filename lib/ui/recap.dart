import 'dart:math';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/recap.dart';
import 'emoji_text.dart';
import 'motion.dart';
import 'palette.dart';
import 'scope.dart';
import 'widgets.dart';

String monthName(String month) =>
    tr(months[int.parse(month.substring(5, 7)) - 1]);

/// The month after [month].
String nextMonthName(String month) =>
    tr(months[int.parse(month.substring(5, 7)) % 12]);

void showRecap(BuildContext context, Recap recap) {
  final scope = Scope.of(context);
  scope.notice.clear();
  scope.data.sawRecap(recap);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _RecapScreen(recap),
    ),
  );
}

/// The total counts up, each budget gets its stamp, and a month within the plan
/// ends in coins.
class _RecapScreen extends StatefulWidget {
  const _RecapScreen(this.recap);
  final Recap recap;
  @override
  State<_RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends State<_RecapScreen>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (isStill(context)) {
      _run.value = 1;
    } else if (_run.isDismissed) {
      _run.forward();
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      Interval(begin, end, curve: curve).transform(_run.value);

  /// Springs up at [begin].
  Widget _rise(double begin, Widget child) => AnimatedBuilder(
    animation: _run,
    builder: (context, child) {
      final t = _at(begin, begin + 0.12);
      return Opacity(
        opacity: min(1, t * 3),
        alwaysIncludeSemantics: true,
        child: Transform.translate(
          offset: Offset(0, 30 * (1 - spring.transform(t))),
          child: child,
        ),
      );
    },
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final r = widget.recap;
    final count = r.budgets.length;
    final under = r.plan - r.spent;
    // However many there are, the last stamp lands before the coins.
    double stampAt(int i) => 0.36 + 0.34 * i / max(1, count);
    final most = r.most;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(22, 30, 22, 12),
                        children: [
                          _rise(
                            0,
                            Quiet(
                              tr('You spent in {month}', {
                                'month': monthName(r.month),
                              }),
                              size: 18,
                            ),
                          ),
                          _rise(
                            0,
                            Semantics(
                              label: rm(r.spent),
                              excludeSemantics: true,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: AnimatedBuilder(
                                  animation: _run,
                                  builder: (context, _) {
                                    final t = _at(0.03, 0.3, Curves.easeOut);
                                    return Text(
                                      // Whole ringgit while it runs.
                                      rm(
                                        t == 1
                                            ? r.spent
                                            : (r.spent * t) ~/ 100 * 100,
                                      ),
                                      style: big(58).copyWith(color: p.ink),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _rise(
                            0.28,
                            Words(
                              [
                                if (r.plan > 0)
                                  under < 0
                                      ? tr(
                                          '{money} over plan. {next} is a fresh start.',
                                          {
                                            'money': rm(-under),
                                            'next': nextMonthName(r.month),
                                          },
                                        )
                                      : under == 0
                                      ? tr('Exactly your plan.')
                                      : tr('{money} under plan!', {
                                          'money': rm(under),
                                        }),
                                if (most != null)
                                  _afterBills(r)
                                      ? tr(
                                          'Most went to {name}, after bills: {money}.',
                                          {
                                            'name': most.budget.name,
                                            'money': rm(most.sen),
                                          },
                                        )
                                      : tr('Most went to {name}: {money}.', {
                                          'name': most.budget.name,
                                          'money': rm(most.sen),
                                        }),
                                // The amount stays with its RM.
                              ].join('\n').replaceAll('RM ', 'RM\u00a0'),
                              style: TextStyle(
                                fontSize: 18,
                                height: 1.45,
                                color: p.ink,
                              ),
                            ),
                          ),
                          if (count > 0) ...[
                            const SizedBox(height: 26),
                            _rise(
                              0.32,
                              Words(
                                r.kept == count
                                    ? count == 1
                                          ? tr('You kept to your budget')
                                          : tr(
                                              'You kept to all {count} budgets',
                                              {'count': count},
                                            )
                                    : count == 1
                                    ? tr('You kept to 0 of 1 budget')
                                    : tr(
                                        'You kept to {kept} of {count} budgets',
                                        {'kept': r.kept, 'count': count},
                                      ),
                                style: big(24).copyWith(color: p.ink),
                              ),
                            ),
                            const SizedBox(height: 10),
                            for (final (i, b) in r.budgets.indexed)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: _BudgetLine(b, _run, stampAt(i)),
                              ),
                          ],
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
                      child: BigButton(
                        r.month == scope.data.lastMonth
                            ? tr('Start {next}', {
                                'next': nextMonthName(r.month),
                              })
                            : tr('Back'),
                        colour: p.mine,
                        ink: p.onMine,
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                  ],
                ),
                if (r.good)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _Coins(_run, p)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Bills cost more than what is named as the most.
  bool _afterBills(Recap r) =>
      !isBills(r.most?.budget.id) &&
      Scope.of(context).data.book
              .spends(r.month)
              .where((e) => isBills(e.budget))
              .fold(0, (sum, e) => sum + e.sen) >
          (r.most?.sen ?? 0);
}

class _BudgetLine extends StatelessWidget {
  const _BudgetLine(this.line, this.run, this.begin);
  final ({Budget budget, int plan, int spent}) line;
  final Animation<double> run;

  /// When its stamp comes down.
  final double begin;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final over = line.spent - line.plan;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.fromLTRB(18, 8, 14, 8),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Words(
              line.budget.name,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
          Text(
            over > 0
                ? tr('{money} over', {'money': rm(over)})
                : tr('{money} left', {'money': rm(-over)}),
            style: TextStyle(fontSize: 15, color: over > 0 ? p.down : p.quiet),
          ),
          AnimatedBuilder(
            animation: run,
            builder: (context, child) {
              final t = Interval(begin, begin + 0.09).transform(run.value);
              return Opacity(
                opacity: min(1, t * 3),
                child: Transform.scale(
                  scale: 1 + 1.6 * (1 - spring.transform(t)),
                  child: child,
                ),
              );
            },
            child: Icon(
              over > 0
                  ? Icons.remove_circle_outline_rounded
                  : Icons.check_circle_rounded,
              semanticLabel: over > 0 ? tr('Went over') : tr('Kept'),
              color: over > 0 ? p.down : p.up,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }
}

class _Coins extends CustomPainter {
  _Coins(this.run, this.p) : super(repaint: run);
  final Animation<double> run;
  final Palette p;
  @override
  void paint(Canvas canvas, Size size) => paintCoins(
    canvas,
    Offset(size.width / 2, size.height * 0.3),
    size.shortestSide * 0.62,
    const Interval(0.72, 1).transform(run.value),
    [p.theirs, p.mine, const Color(0xFFFF8A5C)],
    count: 40,
  );
  @override
  bool shouldRepaint(_Coins old) => old.p != p;
}
