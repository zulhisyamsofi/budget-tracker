import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/tour.dart';
import 'aim.dart';
import 'motion.dart';
import 'scope.dart';

/// Darkens the app except for one place, and says something about it on a card
/// next to that. Nothing behind it can be tapped.
class Spotlight extends StatefulWidget {
  const Spotlight({
    super.key,
    required this.pointer,
    required this.step,
    required this.aim,
    required this.card,
    this.onTap,
    this.onMissing,
  });
  final Pointer pointer;

  /// Anything that is different for each step.
  final Object step;

  /// Null points at nothing, with the card in the middle.
  final Aim? aim;
  final Widget card;

  /// The lit place was tapped.
  final VoidCallback? onTap;

  /// The place did not turn up.
  final VoidCallback? onMissing;
  @override
  State<Spotlight> createState() => _SpotlightState();
}

class _SpotlightState extends State<Spotlight>
    with SingleTickerProviderStateMixin {
  /// How far the light has moved on to the next place.
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..addListener(() => setState(() {}));

  /// Where the place is now, and where the light came from.
  Rect? _place, _from;

  /// The place is there, so the card can be too.
  var _found = false;
  BuildContext? _shown;
  Timer? _patience;

  @override
  void initState() {
    super.initState();
    _begin();
    WidgetsBinding.instance.addPostFrameCallback(_look);
  }

  @override
  void didUpdateWidget(Spotlight old) {
    super.didUpdateWidget(old);
    if (old.step != widget.step) _begin();
  }

  void _begin() {
    _from = _light;
    _place = null;
    _shown = null;
    _found = false;
    _move.value = 0;
    _patience?.cancel();
    _patience = widget.aim == null
        ? null
        : Timer(const Duration(seconds: 5), () {
            if (mounted && !_found) widget.onMissing?.call();
          });
  }

  @override
  void dispose() {
    _patience?.cancel();
    _move.dispose();
    super.dispose();
  }

  /// After every frame, because pages slide and messages move up. It asks for
  /// no frames of its own.
  void _look(Duration _) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback(_look);
    if (widget.aim == null) {
      if (!_found) _find();
      return;
    }
    final context = widget.pointer.placeOf(widget.aim);
    final box = context?.findRenderObject();
    final own = this.context.findRenderObject();
    if (context == null ||
        !context.mounted ||
        box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        box.size.isEmpty ||
        own is! RenderBox) {
      return;
    }
    if (_shown != context) {
      _shown = context;
      unawaited(_bringIntoView(context));
    }
    final now = MatrixUtils.transformRect(
      box.getTransformTo(own),
      Offset.zero & box.size,
    );
    if (now == _place && _found) return;
    setState(() => _place = now);
    if (!_found) _find();
  }

  void _find() {
    _patience?.cancel();
    setState(() => _found = true);
    if (isStill(context)) {
      _move.value = 1;
    } else {
      _move.forward(from: 0);
    }
  }

  /// Scrolls to a place further down on the page.
  Future<void> _bringIntoView(BuildContext place) async {
    final list = Scrollable.maybeOf(place);
    final view = list?.context.findRenderObject();
    final box = place.findRenderObject();
    if (view is! RenderBox || box is! RenderBox) return;
    final at = MatrixUtils.transformRect(
      box.getTransformTo(view),
      Offset.zero & box.size,
    );
    if (at.top >= 0 && at.bottom <= view.size.height) return;
    await Scrollable.ensureVisible(
      place,
      // Room for the card under it.
      alignment: 0.25,
      duration: isStill(context) ? Duration.zero : Durations.medium2,
      curve: Curves.easeOutCubic,
    );
  }

  double get _t => Curves.easeInOutCubic.transform(_move.value);

  /// What is lit now, a little larger than the place itself.
  Rect? get _light {
    final to = _place?.inflate(6);
    if (to == null) return _found ? null : _from;
    final from = _from ?? to.inflate(60);
    return Rect.lerp(from, to, _t);
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final light = _light;
    return LayoutBuilder(
      builder: (context, box) {
        // What is out of sight at the edge is not lit.
        final screen = Offset.zero & box.biggest;
        final lit = light != null && light.overlaps(screen.inflate(4))
            ? light
            : null;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (tap) {
            if (_found && (lit?.contains(tap.localPosition) ?? false)) {
              widget.onTap?.call();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              TweenAnimationBuilder(
                // While something happens in the app, it can be seen.
                tween: Tween(end: _found ? 1.0 : 0.25),
                duration: isStill(context) ? Duration.zero : Durations.medium1,
                builder: (_, dark, _) => CustomPaint(
                  painter: _Dark(lit, dark, p.theirs, ring: _found ? _t : 0),
                ),
              ),
              if (_found)
                CustomSingleChildLayout(
                  delegate: _NextTo(
                    _place?.inflate(6),
                    MediaQuery.paddingOf(context),
                  ),
                  child: Rise(key: ValueKey(widget.step), child: widget.card),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Dark extends CustomPainter {
  _Dark(this.light, this.dark, this.colour, {required this.ring});
  final Rect? light;
  final double dark, ring;
  final Color colour;
  @override
  void paint(Canvas canvas, Size size) {
    final shade = Paint()..color = Colors.black.withValues(alpha: 0.68 * dark);
    final all = Offset.zero & size;
    final light = this.light;
    if (light == null) {
      canvas.drawRect(all, shade);
      return;
    }
    final hole = RRect.fromRectAndRadius(
      light,
      Radius.circular(min(26, light.shortestSide / 2)),
    );
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(all)
          ..addRRect(hole),
        shade,
      )
      ..drawRRect(
        hole.inflate(1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = colour.withValues(alpha: ring),
      );
  }

  @override
  bool shouldRepaint(_Dark old) =>
      old.light != light ||
      old.dark != dark ||
      old.ring != ring ||
      old.colour != colour;
}

/// Puts the card under the light, or above it when there is more room.
class _NextTo extends SingleChildLayoutDelegate {
  _NextTo(this.light, this.safe);
  final Rect? light;
  final EdgeInsets safe;
  static const _gap = 14.0;

  double _above() => (light?.top ?? 0) - safe.top - 2 * _gap;
  double _below(Size size) =>
      size.height - safe.bottom - (light?.bottom ?? 0) - 2 * _gap;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) {
    final size = box.biggest;
    final whole = size.height - safe.vertical - 2 * _gap;
    final room = light == null
        ? whole
        // Over the light when there is next to no room beside it.
        : min(whole, max(max(_above(), _below(size)), 250.0));
    return BoxConstraints(
      maxWidth: min(size.width - 2 * _gap, 400),
      minWidth: min(size.width - 2 * _gap, 400),
      maxHeight: room,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size child) {
    final left = (size.width - child.width) / 2;
    final light = this.light;
    final double top;
    if (light == null) {
      top = (size.height - child.height) / 2;
    } else if (_below(size) >= child.height) {
      top = light.bottom + _gap;
    } else if (_above() >= child.height) {
      top = light.top - _gap - child.height;
    } else {
      top = _below(size) >= _above()
          ? size.height - safe.bottom - _gap - child.height
          : safe.top + _gap;
    }
    return Offset(left, max(safe.top + _gap, top));
  }

  @override
  bool shouldRelayout(_NextTo old) => old.light != light || old.safe != safe;
}
