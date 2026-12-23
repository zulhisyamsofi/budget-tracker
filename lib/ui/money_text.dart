import 'package:flutter/material.dart';

import '../data/money.dart';
import 'scope.dart';
import 'widgets.dart';

/// An amount that shows how it changes: the difference falls off and fades, red
/// for money gone and green for money back, while the number runs to the new
/// amount. Give it another key when a change is not about money moving.
class MoneyText extends StatefulWidget {
  const MoneyText(
    this.sen, {
    super.key,
    required this.size,
    this.colour,
    this.withRm = true,
    this.still = false,
    this.end = false,
  });
  final int sen;
  final double size;
  final Color? colour;
  final bool withRm;

  /// Changes without showing how.
  final bool still;

  /// The difference falls from the right end, not the left.
  final bool end;
  @override
  State<MoneyText> createState() => _MoneyTextState();
}

class _MoneyTextState extends State<MoneyText>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
    value: 1,
  );
  final _place = LayerLink();
  // Always there, and empty most of the time.
  final _over = OverlayPortalController()..show();
  late int _from = widget.sen;
  var _change = 0;

  /// The number is there well before the difference is gone.
  int get _shown {
    final t = const Interval(
      0,
      0.6,
      curve: Curves.easeOutCubic,
    ).transform(_run.value);
    if (t == 1) return widget.sen;
    // Whole ringgit on the way, so the cents don't flicker.
    return (_from + (widget.sen - _from) * t) ~/ 100 * 100;
  }

  @override
  void didUpdateWidget(MoneyText old) {
    super.didUpdateWidget(old);
    if (old.sen == widget.sen) return;
    if (widget.still || old.still || MediaQuery.disableAnimationsOf(context)) {
      _run.value = 1;
      return;
    }
    // It may still be running from the change before.
    final t = const Interval(
      0,
      0.6,
      curve: Curves.easeOutCubic,
    ).transform(_run.value);
    _from = (_from + (old.sen - _from) * t).round();
    _change = widget.sen - old.sen;
    _run.forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  String _text(int sen) => widget.withRm ? rm(sen) : amount(sen);

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final moved = _change < 0 ? p.down : p.up;
    final colour = widget.colour ?? p.ink;
    final corner = widget.end ? Alignment.bottomRight : Alignment.bottomLeft;
    return OverlayPortal(
      controller: _over,
      overlayChildBuilder: (context) => AnimatedBuilder(
        animation: _run,
        builder: (context, _) {
          final t = _run.value;
          if (t == 1) return const SizedBox.shrink();
          return Positioned(
            left: 0,
            top: 0,
            child: CompositedTransformFollower(
              link: _place,
              showWhenUnlinked: false,
              targetAnchor: corner,
              followerAnchor: widget.end
                  ? Alignment.topRight
                  : Alignment.topLeft,
              offset: Offset(
                widget.end ? 10 : -10,
                -6 + 46 * Curves.easeIn.transform(t),
              ),
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: t < 0.12 ? t / 0.12 : 1 - (t - 0.12) / 0.88,
                    // It passes over other words, so it brings its own ground.
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${_change > 0 ? '+' : ''}${_text(_change)}',
                        style: big(
                          widget.size * 0.4 + 7,
                        ).copyWith(color: moved),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
      child: CompositedTransformTarget(
        link: _place,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: corner,
          child: AnimatedBuilder(
            animation: _run,
            builder: (context, _) => Text(
              _text(_shown),
              semanticsLabel: _text(widget.sen),
              style: big(widget.size).copyWith(
                color: Color.lerp(
                  moved,
                  colour,
                  Curves.easeInQuad.transform(_run.value),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
