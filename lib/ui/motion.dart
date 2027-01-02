/// How the parts that every screen shares move. All of it is skipped for
/// someone who asked their phone for less motion.
library;

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Goes a little too far and settles, like a light spring.
const spring = Cubic(0.32, 1.45, 0.48, 1);

bool isStill(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Where the screen was last touched. Colours spread from there, and a picked
/// emoji flies off from there.
Offset lastTouch = Offset.zero;

/// What [place], a [RepaintBoundary], looked like in the last frame. Null when
/// that can't be had, and then only the new part moves.
({ui.Image image, double scale})? _pictureOf(GlobalKey place) {
  final context = place.currentContext;
  final box = context?.findRenderObject();
  if (context == null || box is! RenderRepaintBoundary || !box.hasSize) {
    return null;
  }
  // Sharp enough for something that is gone in half a second.
  final scale = min(2.0, MediaQuery.devicePixelRatioOf(context));
  try {
    return (image: box.toImageSync(pixelRatio: scale), scale: scale);
  } on Object {
    return null;
  }
}

/// Gives way a little under the finger and springs back.
class Squash extends StatefulWidget {
  const Squash({super.key, required this.child});
  final Widget child;
  @override
  State<Squash> createState() => SquashState();
}

class SquashState extends State<Squash> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 80),
    reverseDuration: const Duration(milliseconds: 300),
  );
  double _by = 0;
  var _held = false;

  void press() {
    if (isStill(context)) return;
    // About as many pixels for a small button as for a wide one.
    _by = (12 / context.size!.longestSide).clamp(0.03, 0.12);
    _held = true;
    _run.forward().whenComplete(() {
      // A quick tap still goes all the way in.
      if (mounted && !_held) _run.reverse();
    });
  }

  void release() {
    if (!_held) return;
    _held = false;
    if (_run.isCompleted) _run.reverse();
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
          1 -
          _by *
              (_run.status == AnimationStatus.reverse
                  ? 1 - spring.transform(1 - _run.value)
                  : _run.value),
      child: child,
    ),
    child: widget.child,
  );
}

/// The mark behind the picked one of a row. It stretches on its way to the
/// next one, because its front leaves before its back.
class SlidingMark extends StatefulWidget {
  const SlidingMark({
    super.key,
    required this.left,
    required this.width,
    required this.colour,
    required this.radius,
    required this.child,
  });
  final double left, width, radius;
  final Color colour;
  final Widget child;
  @override
  State<SlidingMark> createState() => _SlidingMarkState();
}

class _SlidingMarkState extends State<SlidingMark>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  late var _from = _goal;

  (double, double) get _goal => (widget.left, widget.left + widget.width);

  (double, double) _now((double, double) goal) {
    final front = const Interval(
      0,
      0.62,
      curve: Curves.easeOutCubic,
    ).transform(_run.value);
    final back = const Interval(
      0.1,
      1,
      curve: Curves.easeOutCubic,
    ).transform(_run.value);
    final right = goal.$1 > _from.$1;
    double move(double a, double b, bool first) =>
        a + (b - a) * (first ? front : back);
    return (move(_from.$1, goal.$1, !right), move(_from.$2, goal.$2, right));
  }

  @override
  void didUpdateWidget(SlidingMark old) {
    super.didUpdateWidget(old);
    final last = (old.left, old.left + old.width);
    if (last == _goal) return;
    _from = _now(last);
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
  Widget build(BuildContext context) => CustomPaint(
    painter: _MarkPainter(
      _run,
      () => _now(_goal),
      widget.colour,
      widget.radius,
    ),
    child: widget.child,
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(Animation<double> run, this.edges, this.colour, this.radius)
    : super(repaint: run);
  final (double, double) Function() edges;
  final Color colour;
  final double radius;
  @override
  void paint(Canvas canvas, Size size) {
    final (left, right) = edges();
    canvas.drawRRect(
      RRect.fromLTRBR(left, 0, right, size.height, Radius.circular(radius)),
      Paint()..color = colour,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => true;
}

/// Builds with [colour], and turns to a new one little by little.
class TurningColour extends StatelessWidget {
  const TurningColour(this.colour, {super.key, required this.builder});
  final Color colour;
  final Widget Function(Color) builder;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: ColorTween(end: colour),
    duration: isStill(context)
        ? Duration.zero
        : const Duration(milliseconds: 220),
    builder: (_, now, _) => builder(now ?? colour),
  );
}

/// Pushes the page before out as the next one comes in. The page before is only
/// a picture by then, so no two pages are ever alive at the same time.
class PageSlide extends StatefulWidget {
  const PageSlide({super.key, required this.child});
  final Widget child;
  @override
  State<PageSlide> createState() => PageSlideState();
}

class PageSlideState extends State<PageSlide>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );
  final _page = GlobalKey();
  ({ui.Image image, double scale})? _old;
  var _way = 1;

  /// Set while a page opens out of this place, or goes back into it.
  Offset? _spot;
  var _closing = false;

  /// Call this right before the page changes. The next one comes from the right
  /// when [way] is above 0, from the left below 0, and is just there at 0.
  void turn(int way) {
    if (way == 0) return;
    _spot = null;
    _start(way);
  }

  /// Makes [change], the next page, open in a circle around [spot] on the
  /// screen. With [closing], the page before shrinks away into it.
  void open(Offset spot, VoidCallback change, {bool closing = false}) {
    if (isStill(context)) return change();
    // A tap inside the page makes it draw again, and no picture can be taken
    // before it has.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        final box = context.findRenderObject()! as RenderBox;
        _spot = box.globalToLocal(spot);
        _closing = closing;
        _start(1);
        change();
      })
      ..scheduleFrame();
  }

  void _start(int way) {
    if (isStill(context)) return;
    final picture = _pictureOf(_page);
    setState(() {
      _old?.image.dispose();
      _old = picture;
      _way = way.sign;
    });
    _run.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        _old?.image.dispose();
        _old = null;
      });
    });
  }

  @override
  void dispose() {
    _run.dispose();
    _old?.image.dispose();
    super.dispose();
  }

  Widget _picture(ui.Image image, double scale) => Align(
    alignment: Alignment.topLeft,
    child: RawImage(image: image, scale: scale),
  );

  Widget _at(double Function(double) place, Widget? child) => AnimatedBuilder(
    animation: _run,
    builder: (context, child) => FractionalTranslation(
      translation: Offset(
        place(const Cubic(0.3, 0.6, 0.15, 1).transform(_run.value)),
        0,
      ),
      child: child,
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Stack(
      fit: StackFit.expand,
      children: [
        _at(
          (t) => _spot == null ? _way * (1 - t) : 0,
          RepaintBoundary(key: _page, child: widget.child),
        ),
        if (_old case (:final image, :final scale)?)
          IgnorePointer(
            child: switch (_spot) {
              null => _at((t) => -_way * t, _picture(image, scale)),
              final spot => ClipPath(
                clipper: _AroundCircle(_run, spot, inside: _closing),
                // Pages have no background of their own.
                child: ColoredBox(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: _picture(image, scale),
                ),
              ),
            },
          ),
      ],
    ),
  );
}

/// Shows a change to the whole app spread out in a circle from where the
/// screen was touched. Lies around the app.
class Spread extends StatefulWidget {
  const Spread({super.key, required this.child});
  final Widget child;

  /// Makes [change] that way.
  static void show(BuildContext context, VoidCallback change) {
    context.findAncestorStateOfType<_SpreadState>()?._start();
    change();
  }

  @override
  State<Spread> createState() => _SpreadState();
}

class _SpreadState extends State<Spread> with SingleTickerProviderStateMixin {
  late final AnimationController _run;
  final _app = GlobalKey();
  ({ui.Image image, double scale})? _old;
  Offset _from = Offset.zero;

  @override
  void initState() {
    super.initState();
    _run = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  void _start() {
    if (isStill(context)) return;
    final picture = _pictureOf(_app);
    if (picture == null) return;
    setState(() {
      _old?.image.dispose();
      _old = picture;
      _from = lastTouch;
    });
    _run.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        _old?.image.dispose();
        _old = null;
      });
    });
  }

  @override
  void dispose() {
    _run.dispose();
    _old?.image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => lastTouch = e.position,
    child: Stack(
      textDirection: TextDirection.ltr,
      fit: StackFit.expand,
      children: [
        RepaintBoundary(key: _app, child: widget.child),
        if (_old case (:final image, :final scale)?)
          IgnorePointer(
            child: ClipPath(
              clipper: _AroundCircle(_run, _from),
              child: Align(
                alignment: Alignment.topLeft,
                child: RawImage(image: image, scale: scale),
              ),
            ),
          ),
      ],
    ),
  );
}

/// All but a circle that grows until it is past every corner. Or only what is
/// [inside] one that shrinks from there.
class _AroundCircle extends CustomClipper<Path> {
  _AroundCircle(this.run, this.middle, {this.inside = false})
    : super(reclip: run);
  final Animation<double> run;
  final Offset middle;
  final bool inside;
  @override
  Path getClip(Size size) {
    final far = Offset(
      max(middle.dx, size.width - middle.dx),
      max(middle.dy, size.height - middle.dy),
    ).distance;
    final grown = Curves.easeInOutSine.transform(run.value);
    final circle = Path()
      ..addOval(
        Rect.fromCircle(
          center: middle,
          radius: far * (inside ? 1 - grown : grown),
        ),
      );
    if (inside) return circle;
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(circle, Offset.zero);
  }

  @override
  bool shouldReclip(_AroundCircle old) =>
      old.run != run || old.middle != middle || old.inside != inside;
}

/// Springs up from below when it is new, while the rest makes room. With
/// another [text] it only hops.
class SpringUp extends StatefulWidget {
  const SpringUp(this.text, {super.key, required this.child});
  final String text;
  final Widget child;
  @override
  State<SpringUp> createState() => _SpringUpState();
}

class _SpringUpState extends State<SpringUp>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  var _new = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (isStill(context)) {
      _run.value = 1;
    } else if (_new && _run.isDismissed) {
      _run.forward();
    }
  }

  @override
  void didUpdateWidget(SpringUp old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text || isStill(context)) return;
    _new = false;
    _run.forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, child) => Align(
      alignment: Alignment.topCenter,
      heightFactor: _new
          ? const Interval(
              0,
              0.6,
              curve: Curves.easeOutCubic,
            ).transform(_run.value)
          : 1,
      child: Transform.translate(
        offset: Offset(
          0,
          (_new ? 70 : 14) * (1 - spring.transform(_run.value)),
        ),
        child: child,
      ),
    ),
    child: widget.child,
  );
}

/// Coins that burst out of [middle] as far as [reach], then fall. [t] goes from
/// 0 to 1.
void paintCoins(
  Canvas canvas,
  Offset middle,
  double reach,
  double t,
  List<Color> colours, {
  int count = 26,
}) {
  if (t <= 0 || t >= 1) return;
  final out = Curves.easeOutCubic.transform(min(1, t * 1.6));
  for (var i = 0; i < count; i++) {
    final way = 2 * pi * i / count + (i % 3) * 0.2;
    final far = reach * (0.55 + (i * 7 % 5) * 0.12) * out;
    final at =
        middle + Offset(cos(way) * far, sin(way) * far + reach * 0.95 * t * t);
    final size = 6.0 + i % 3 * 1.5;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(way)
      // Turning over as it falls.
      ..scale(1, 0.25 + 0.75 * cos(t * 9 + i).abs())
      ..drawCircle(
        Offset.zero,
        size,
        Paint()
          ..color = colours[i % colours.length].withValues(
            alpha: min(1, (1 - t) * 3),
          ),
      )
      ..restore();
  }
}

/// Springs up into its place once, after [delay].
class Rise extends StatefulWidget {
  const Rise({super.key, this.delay = Duration.zero, required this.child});
  final Duration delay;
  final Widget child;
  @override
  State<Rise> createState() => _RiseState();
}

class _RiseState extends State<Rise> with SingleTickerProviderStateMixin {
  static const _time = Duration(milliseconds: 480);
  late final _run = AnimationController(
    vsync: this,
    duration: widget.delay + _time,
  );
  late final _part = CurvedAnimation(
    parent: _run,
    curve: Interval(
      widget.delay.inMilliseconds / _run.duration!.inMilliseconds,
      1,
    ),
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
    _part.dispose();
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _part,
    builder: (context, child) => Opacity(
      opacity: min(1, _part.value * 3),
      alwaysIncludeSemantics: true,
      child: Transform.translate(
        offset: Offset(0, 28 * (1 - spring.transform(_part.value))),
        child: child,
      ),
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

/// Tilts [child] to and fro while it is [on], to show that it is held.
class Wiggle extends StatefulWidget {
  const Wiggle({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;
  @override
  State<Wiggle> createState() => _WiggleState();
}

class _WiggleState extends State<Wiggle> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(Wiggle old) {
    super.didUpdateWidget(old);
    _follow();
  }

  void _follow() {
    if (!widget.on || isStill(context)) {
      _turn
        ..stop()
        ..value = 0;
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _turn,
    builder: (context, child) => Transform.rotate(
      angle: sin(_turn.value * 2 * pi) * 0.022,
      child: child,
    ),
    child: widget.child,
  );
}
