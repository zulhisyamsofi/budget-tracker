import 'dart:math';

import 'package:flutter/material.dart';

import '../data/money.dart';
import 'scope.dart';
import 'widgets.dart';

/// The one big amount of a screen and its [label], which shows money moving the
/// way a game does. The difference pops up in the label's place. Money gone
/// shakes the number and drops away in red. Money that comes in flies into the
/// number in green. Give it another key when a change is not money moving.
class MoneyText extends StatefulWidget {
  const MoneyText(
    this.sen, {
    super.key,
    required this.size,
    required this.label,
    this.beside = false,
    this.gap = 0,
    this.colour,
    this.still = false,
    this.info,
  });
  final int sen;
  final double size;
  final Widget label;

  /// The label is at the end of the same line, not under the number.
  final bool beside;

  /// Between the number and a label under it.
  final double gap;
  final Color? colour;

  /// Where a small icon goes, at the top right of the number.
  final LayerLink? info;

  /// Changes without showing how.
  final bool still;
  @override
  State<MoneyText> createState() => _MoneyTextState();
}

class _MoneyTextState extends State<MoneyText>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
    value: 1,
  );
  final _place = LayerLink();
  // Always there, and empty most of the time.
  final _over = OverlayPortalController()..show();
  late int _from = widget.sen;
  var _change = 0;

  bool get _gain => _change > 0;

  /// Where the run is between two moments, from 0 to 1.
  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      Interval(begin, end, curve: curve).transform(_run.value);

  /// How far the number has run. Money coming in has to reach it first.
  double get _done => _gain
      ? _at(0.5, 0.85, Curves.easeOutCubic)
      : _at(0.04, 0.5, Curves.easeOutCubic);

  int get _shown {
    final t = _done;
    if (t == 0) return _from;
    if (t == 1) return widget.sen;
    // Whole ringgit on the way, so the cents don't flicker.
    return (_from + (widget.sen - _from) * t) ~/ 100 * 100;
  }

  /// How red or green the number is.
  double get _tint =>
      _gain ? _at(0.48, 0.54) - _at(0.75, 1) : _at(0, 0.03) - _at(0.5, 0.85);

  @override
  void didUpdateWidget(MoneyText old) {
    super.didUpdateWidget(old);
    if (old.sen == widget.sen) return;
    if (widget.still || old.still || MediaQuery.disableAnimationsOf(context)) {
      _run.value = 1;
      return;
    }
    // It may still be running from the change before.
    _from = (_from + (old.sen - _from) * _done).round();
    _change = widget.sen - old.sen;
    _run.forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  Widget _number(Color colour, Color moved) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.bottomLeft,
    child: AnimatedBuilder(
      animation: _run,
      builder: (context, _) {
        final hit = _at(0, 0.3), punch = _at(0.5, 0.72);
        return Transform(
          alignment: Alignment.bottomLeft,
          transform: _gain
              ? Matrix4.diagonal3Values(
                  1 + 0.1 * sin(pi * punch),
                  1 + 0.1 * sin(pi * punch),
                  1,
                )
              : Matrix4.translationValues(
                  _run.value == 1 ? 0 : 6 * (1 - hit) * sin(6 * pi * hit),
                  0,
                  0,
                ),
          child: Text(
            rm(_shown),
            semanticsLabel: rm(widget.sen),
            style: big(
              widget.size,
            ).copyWith(color: Color.lerp(colour, moved, _tint.clamp(0, 1))),
          ),
        );
      },
    ),
  );

  Widget _difference(Color moved, Color edge) {
    final pop = _at(0, 0.16, Curves.easeOutBack);
    final (Offset move, double turn, double scale, double gone) = _gain
        ? (
            (widget.beside ? const Offset(-110, 0) : const Offset(20, -42)) *
                _at(0.34, 0.55, Curves.easeInCubic),
            0,
            1 - 0.4 * _at(0.34, 0.55, Curves.easeInCubic),
            _at(0.47, 0.56),
          )
        : (
            Offset(0, 64 * _at(0.52, 0.95, Curves.easeInCubic)),
            0.16 * _at(0.52, 0.95, Curves.easeInCubic),
            1,
            _at(0.7, 0.95),
          );
    final text = '${_gain ? '+' : ''}${rm(_change)}';
    final style = big(widget.size * 0.56).copyWith(fontWeight: FontWeight.w800);
    final middle = widget.beside ? Alignment.centerRight : Alignment.centerLeft;
    return Transform.translate(
      offset: move,
      child: Transform.rotate(
        angle: turn,
        alignment: middle,
        child: Transform.scale(
          scale: scale * (1.8 - 0.8 * pop),
          alignment: middle,
          child: Opacity(
            opacity: _at(0, 0.06) * (1 - gone),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: widget.beside ? 124 : double.infinity,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                // An outline keeps it clear of what it passes over.
                child: Stack(
                  children: [
                    Text(
                      text,
                      style: style.copyWith(
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 5
                          ..strokeJoin = StrokeJoin.round
                          ..color = edge,
                      ),
                    ),
                    Text(text, style: style.copyWith(color: moved)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final moved = _gain ? p.up : p.down;
    final number = _number(widget.colour ?? p.ink, moved);
    final middle = widget.beside ? Alignment.centerRight : Alignment.centerLeft;
    final label = CompositedTransformTarget(
      link: _place,
      child: AnimatedBuilder(
        animation: _run,
        builder: (context, child) => Opacity(
          opacity: _run.value == 1 ? 1 : 1 - _at(0, 0.05) + _at(0.85, 1),
          child: child,
        ),
        child: widget.label,
      ),
    );
    return OverlayPortal(
      controller: _over,
      overlayChildBuilder: (context) => AnimatedBuilder(
        animation: _run,
        builder: (context, _) => _run.value == 1
            ? const SizedBox.shrink()
            : Positioned(
                left: 0,
                top: 0,
                child: CompositedTransformFollower(
                  link: _place,
                  showWhenUnlinked: false,
                  targetAnchor: middle,
                  followerAnchor: middle,
                  child: IgnorePointer(
                    child: ExcludeSemantics(child: _difference(moved, p.back)),
                  ),
                ),
              ),
      ),
      child: widget.beside
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(child: number),
                      if (widget.info case final info?)
                        Padding(
                          padding: const EdgeInsets.only(left: 5, top: 4),
                          child: CompositedTransformTarget(
                            link: info,
                            child: const SizedBox.square(dimension: 16),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                label,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                number,
                SizedBox(height: widget.gap),
                label,
              ],
            ),
    );
  }
}
