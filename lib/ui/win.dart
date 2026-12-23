import 'package:flutter/material.dart';

import '../data/book.dart';
import '../data/money.dart';
import 'scope.dart';
import 'widgets.dart';

void showWeek(BuildContext context, WeekWin win) => _show(
  context,
  'You kept to it',
  'Last week ended ${rm(win.under)} under plan.'
      '${win.streak > 1 ? ' That makes ${win.streak} weeks in a row.' : ''}',
);

void showGoal(BuildContext context, String name) =>
    _show(context, 'You filled the jar', '$name is fully saved. Enjoy it.');

void _show(BuildContext context, String title, String text) {
  Scope.of(context).notice.clear();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) {
        final p = Scope.of(context).palette;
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
                      Expanded(
                        child: CustomPaint(
                          painter: _Win(p.theirs, p.mine, p.onMine),
                        ),
                      ),
                      Text(title, style: big(46).copyWith(color: p.ink)),
                      const SizedBox(height: 14),
                      Quiet(text, size: 18),
                      const SizedBox(height: 24),
                      BigButton('Back', onTap: () => Navigator.pop(context)),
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

class _Win extends CustomPainter {
  _Win(this.back, this.front, this.tick);
  final Color back, front, tick;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide * 0.33;
    final c = size.center(Offset.zero);
    final second = c + Offset(r * 0.56, r * 0.3);
    canvas
      ..drawCircle(c - Offset(r * 0.56, r * 0.3), r, Paint()..color = back)
      ..drawCircle(second, r, Paint()..color = front)
      ..drawPath(
        Path()
          ..moveTo(second.dx - r * 0.42, second.dy + r * 0.02)
          ..lineTo(second.dx - r * 0.1, second.dy + r * 0.34)
          ..lineTo(second.dx + r * 0.46, second.dy - r * 0.3),
        Paint()
          ..color = tick
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = r * 0.18,
      );
  }

  @override
  bool shouldRepaint(_Win old) => old.back != back || old.front != front;
}
