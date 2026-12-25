import 'dart:math';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/book.dart';
import '../data/money.dart';
import 'emoji_text.dart';
import 'motion.dart';
import 'palette.dart';
import 'scope.dart';
import 'widgets.dart';

void showWeek(BuildContext context, WeekWin win) => _show(
  context,
  tr('You kept to it'),
  [
    tr('Last week ended {money} under plan.', {'money': rm(win.under)}),
    if (win.streak > 1)
      tr('That makes {count} weeks in a row.', {'count': win.streak}),
  ].join(' '),
);

void showGoal(BuildContext context, String name) => _show(
  context,
  tr('You filled the jar'),
  tr('{name} is fully saved. Enjoy it.', {'name': name}),
);

void _show(BuildContext context, String title, String text) {
  Scope.of(context).notice.clear();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: Win(title, text)),
                      const SizedBox(height: 24),
                      BigButton(
                        tr('Back'),
                        onTap: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Two circles roll in and bump, the tick draws itself, and coins burst out.
class Win extends StatefulWidget {
  const Win(this.title, this.text, {super.key, this.wait = false});
  final String title, text;

  /// Something is still over it.
  final bool wait;
  @override
  State<Win> createState() => _WinState();
}

class _WinState extends State<Win> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _begin();
  }

  @override
  void didUpdateWidget(Win old) {
    super.didUpdateWidget(old);
    _begin();
  }

  void _begin() {
    if (isStill(context)) {
      _run.value = 1;
    } else if (_run.isDismissed && !widget.wait) {
      _run.forward();
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  /// Springs up at [begin].
  Widget _rise(double begin, Widget child) => AnimatedBuilder(
    animation: _run,
    builder: (context, child) {
      final t = Interval(begin, begin + 0.18).transform(_run.value);
      return Opacity(
        opacity: min(1, t * 3),
        alwaysIncludeSemantics: true,
        child: Transform.translate(
          offset: Offset(0, 36 * (1 - spring.transform(t))),
          child: child,
        ),
      );
    },
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 180),
            child: RepaintBoundary(
              child: CustomPaint(painter: _WinPainter(_run, p)),
            ),
          ),
        ),
        _rise(0.44, Words(widget.title, style: big(46).copyWith(color: p.ink))),
        const SizedBox(height: 14),
        _rise(0.5, Quiet(widget.text, size: 18)),
      ],
    );
  }
}

class _WinPainter extends CustomPainter {
  _WinPainter(this.run, this.p) : super(repaint: run);
  final Animation<double> run;
  final Palette p;

  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      Interval(begin, end, curve: curve).transform(run.value);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide * 0.33;
    final c = size.center(Offset.zero);
    final first = c - Offset(r * 0.56, r * 0.3);
    final second = c + Offset(r * 0.56, r * 0.3);
    // They come in from both sides, a little too far, and settle.
    final away =
        (1 - _at(0.1, 0.38, const Cubic(0.3, 1.25, 0.5, 1))) *
        (size.width / 2 + r * 2);
    final front = second + Offset(away, 0);
    final hop = 1 + 0.09 * sin(pi * _at(0.42, 0.56));
    canvas
      ..drawCircle(first - Offset(away, 0), r, Paint()..color = p.theirs)
      ..save()
      ..translate(front.dx, front.dy)
      ..scale(hop)
      ..drawCircle(Offset.zero, r, Paint()..color = p.mine);
    final drawn = _at(0.33, 0.45, Curves.easeOut);
    if (drawn > 0) {
      final tick = Path()
        ..moveTo(-r * 0.42, r * 0.02)
        ..lineTo(-r * 0.1, r * 0.34)
        ..lineTo(r * 0.46, -r * 0.3);
      final line = tick.computeMetrics().first;
      canvas.drawPath(
        line.extractPath(0, line.length * drawn),
        Paint()
          ..color = p.onMine
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = r * 0.18,
      );
    }
    canvas.restore();
    paintCoins(canvas, second, r * 2, _at(0.42, 1), [
      p.theirs,
      p.mine,
      const Color(0xFFFF8A5C),
    ]);
  }

  @override
  bool shouldRepaint(_WinPainter old) => old.p != p;
}
