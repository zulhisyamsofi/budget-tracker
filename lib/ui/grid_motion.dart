/// How a budget row and the ring of the Grid show that money was spent.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import 'motion.dart';

/// The panel that the spend came from closes first.
const _wait = Duration(milliseconds: 220);
const _parts = 8;

/// Hops when [value] changes.
class Hop extends StatefulWidget {
  const Hop(this.value, {super.key, required this.child});
  final int value;
  final Widget child;
  @override
  State<Hop> createState() => _HopState();
}

class _HopState extends State<Hop> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: _wait + const Duration(milliseconds: 380),
    value: 1,
  );

  @override
  void didUpdateWidget(Hop old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !isStill(context)) _run.forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, child) => Transform.scale(
      scale:
          1 + 0.035 * sin(pi * const Interval(0.35, 1).transform(_run.value)),
      child: child,
    ),
    child: widget.child,
  );
}

/// A short text that drops out for the next one.
class SwapText extends StatelessWidget {
  const SwapText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;
  @override
  Widget build(BuildContext context) {
    final words = Text(text, key: ValueKey(text), style: style);
    if (isStill(context)) return words;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 520),
      switchInCurve: const Interval(0.5, 1, curve: Curves.easeOut),
      switchOutCurve: const Interval(0.5, 1, curve: Curves.easeOut),
      layoutBuilder: (now, before) =>
          Stack(alignment: Alignment.centerRight, children: [...before, ?now]),
      transitionBuilder: (child, turn) => FadeTransition(
        opacity: turn,
        child: SlideTransition(
          position: Tween(
            begin: Offset(0, child.key == ValueKey(text) ? -0.7 : 0.7),
            end: Offset.zero,
          ).animate(turn),
          child: child,
        ),
      ),
      child: words,
    );
  }
}

/// What is left of a budget, in eight blocks. Blocks that are used up come off
/// one by one, tumble down and fade. Blocks that come back pop in.
class Blocks extends StatefulWidget {
  const Blocks(this.full, this.colour, {super.key});
  final int full;
  final Color colour;
  @override
  State<Blocks> createState() => _BlocksState();
}

class _BlocksState extends State<Blocks> with SingleTickerProviderStateMixin {
  static const _each = 150, _fall = 700;
  late final _run = AnimationController(vsync: this, value: 1);
  final _place = LayerLink();
  // Always there, and empty most of the time.
  final _over = OverlayPortalController()..show();
  late int _from = widget.full;

  @override
  void didUpdateWidget(Blocks old) {
    super.didUpdateWidget(old);
    if (old.full == widget.full) return;
    _from = old.full;
    if (isStill(context)) {
      _run.value = 1;
      return;
    }
    _run
      ..duration =
          _wait +
          Duration(
            milliseconds: _fall + _each * ((_from - widget.full).abs() - 1),
          )
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  /// How far block [i] is, when it is one of those that change.
  double _of(int i) {
    final gone = widget.full < _from;
    // The last one comes off first.
    final turn = gone ? _from - 1 - i : i - _from;
    final now = (_run.duration ?? Duration.zero) * _run.value - _wait;
    return ((now.inMilliseconds - turn * _each) / _fall).clamp(0, 1);
  }

  @override
  Widget build(BuildContext context) {
    Widget paint({required bool falling, double width = double.infinity}) =>
        CustomPaint(
          size: Size(width, 8),
          painter: _BlocksPainter(
            _run,
            _of,
            widget.colour,
            from: _from,
            to: widget.full,
            falling: falling,
          ),
        );
    return OverlayPortal(
      controller: _over,
      // Over the rows below, which it falls past.
      overlayChildBuilder: (context) => AnimatedBuilder(
        animation: _run,
        builder: (context, _) => _run.value == 1 || widget.full > _from
            ? const SizedBox.shrink()
            : Positioned(
                left: 0,
                top: 0,
                child: CompositedTransformFollower(
                  link: _place,
                  showWhenUnlinked: false,
                  child: IgnorePointer(
                    child: paint(
                      falling: true,
                      width: _place.leaderSize?.width ?? 0,
                    ),
                  ),
                ),
              ),
      ),
      child: CompositedTransformTarget(
        link: _place,
        child: SizedBox(height: 8, child: paint(falling: false)),
      ),
    );
  }
}

class _BlocksPainter extends CustomPainter {
  _BlocksPainter(
    Animation<double> run,
    this.of,
    this.colour, {
    required this.from,
    required this.to,
    required this.falling,
  }) : super(repaint: run);
  final double Function(int) of;
  final Color colour;
  final int from, to;

  /// Draws the blocks on their way down, and else the row itself.
  final bool falling;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 4.0;
    final width = (size.width - gap * (_parts - 1)) / _parts;
    void block(
      int i,
      double alpha, {
      double down = 0,
      double turn = 0,
      double scale = 1,
    }) {
      canvas
        ..save()
        ..translate(i * (width + gap) + width / 2, size.height / 2 + down)
        ..rotate(turn)
        ..scale(scale)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: width,
              height: size.height,
            ),
            const Radius.circular(4),
          ),
          Paint()..color = colour.withValues(alpha: alpha),
        )
        ..restore();
    }

    if (falling) {
      for (var i = to; i < from; i++) {
        final t = of(i);
        if (t == 0 || t == 1) continue;
        // Up a little, then down.
        block(
          i,
          min(1, (1 - t) * 2),
          down: -46 * t + 150 * t * t,
          turn: (i.isEven ? 1.6 : -1.3) * t * t,
        );
      }
      return;
    }
    for (var i = 0; i < _parts; i++) {
      final t = i < min(from, to)
          ? 1.0
          : i < from
          ? (of(i) == 0 ? 1.0 : 0.0)
          : i < to
          ? of(i)
          : 0.0;
      if (t < 1) block(i, 0.22);
      if (t > 0) block(i, 1, scale: t == 1 ? 1 : spring.transform(t));
    }
  }

  @override
  bool shouldRepaint(_BlocksPainter old) => true;
}

/// How much of the plan is used, in eight parts of a ring. New parts light up
/// one after the other. [label] gets the percentage on the way.
class SpentRing extends StatefulWidget {
  const SpentRing(
    this.used,
    this.on,
    this.off, {
    super.key,
    required this.label,
  });
  final double used;
  final Color on, off;
  final Widget Function(int percent) label;
  @override
  State<SpentRing> createState() => _SpentRingState();
}

class _SpentRingState extends State<SpentRing>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: _wait + const Duration(milliseconds: 900),
    value: 1,
  );
  late double _from = widget.used;

  double _between(double from, double to) =>
      from +
      (to - from) *
          const Interval(0.2, 1, curve: Curves.easeInOut).transform(_run.value);

  static double _full(double used) =>
      (used * _parts).round().clamp(0, _parts).toDouble();

  @override
  void didUpdateWidget(SpentRing old) {
    super.didUpdateWidget(old);
    if (old.used == widget.used) return;
    _from = _between(_from, old.used);
    if (isStill(context)) {
      _run.value = 1;
    } else {
      _run.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, _) => CustomPaint(
      painter: _RingPainter(
        _between(_full(_from), _full(widget.used)),
        widget.on,
        widget.off,
      ),
      child: Center(
        child: widget.label((_between(_from, widget.used) * 100).round()),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.full, this.on, this.off);
  final double full;
  final Color on, off;
  @override
  void paint(Canvas canvas, Size size) {
    const turn = 2 * pi;
    for (var i = 0; i < _parts; i++) {
      final lit = (full - i).clamp(0.0, 1.0);
      canvas.drawArc(
        (Offset.zero & size).deflate(6),
        -turn / 4 + turn * i / _parts + 0.05,
        turn / _parts - 0.1,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9 + 6 * sin(pi * lit)
          ..color = Color.lerp(off, on, lit)!,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.full != full || old.on != on || old.off != off;
}
