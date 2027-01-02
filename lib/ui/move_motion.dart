/// How money moves from one wallet to another: coins jump out of the first and
/// land in the second.
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'emoji_text.dart';
import 'chat_motion.dart';
import 'motion.dart';
import 'palette.dart';
import 'scope.dart';

/// A coin that turns over as it goes.
void _coin(
  Canvas canvas,
  Offset at,
  double size,
  double turn,
  double fade,
  Palette p,
) {
  final face = Rect.fromCenter(
    center: at,
    width: size * (0.3 + 0.7 * cos(turn).abs()),
    height: size,
  );
  canvas
    ..drawOval(face, Paint()..color = p.theirs.withValues(alpha: fade))
    ..drawOval(
      face,
      Paint()
        ..color = p.ink.withValues(alpha: fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * 0.13,
    );
}

/// The wallets under each other, by id with what is in each. When one gives
/// another money, also by Undo, coins fly over, and the first amount runs down
/// before the second runs up.
class WalletRows extends StatefulWidget {
  const WalletRows(this.balances, {super.key, required this.row});
  final Map<String, int> balances;

  /// One wallet with [sen] in it. [colour] is for the amount while it changes.
  final Widget Function(String id, int sen, Color? colour) row;
  @override
  State<WalletRows> createState() => _WalletRowsState();
}

class _WalletRowsState extends State<WalletRows>
    with SingleTickerProviderStateMixin {
  static const _coins = 7, _apart = 0.06, _flight = 0.34;

  /// The panel that it came from closes first.
  static const _begin = 0.14;
  static const _landing = _begin + _flight;
  static const _end = _landing + _apart * (_coins - 1);

  late final AnimationController _run;
  final _places = <String, GlobalKey>{};
  final _all = GlobalKey();
  ({String from, String to, int sen})? _move;
  var _landed = true;

  @override
  void initState() {
    super.initState();
    _run =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1900),
          value: 1,
        )..addListener(() {
          if (_landed || _run.value < _landing) return;
          _landed = true;
          HapticFeedback.lightImpact();
        });
  }

  @override
  void didUpdateWidget(WalletRows old) {
    super.didUpdateWidget(old);
    final changed = {
      for (final MapEntry(:key, :value) in widget.balances.entries)
        if (old.balances[key] case final before? when before != value)
          key: value - before,
    };
    if (changed.isEmpty && widget.balances.length == old.balances.length) {
      return;
    }
    _move = null;
    _run.value = 1;
    if (isStill(context) || changed.length != 2) return;
    final [a, b] = changed.keys.toList();
    if (changed[a]! + changed[b]! != 0) return;
    _move = changed[a]! < 0
        ? (from: a, to: b, sen: changed[b]!)
        : (from: b, to: a, sen: changed[a]!);
    _landed = false;
    _run.forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      Interval(begin, end, curve: curve).transform(_run.value);

  Widget _row(String id, Palette p) {
    final now = widget.balances[id]!;
    final move = _move;
    if (move == null || !_run.isAnimating || id != move.from && id != move.to) {
      return widget.row(id, now, null);
    }
    final gives = id == move.from;
    final begin = gives ? _begin : _landing;
    final end = gives ? _end - _flight : _end;
    final t = _at(begin, end);
    final before = gives ? now + move.sen : now - move.sen;
    // Whole ringgit on the way, so the cents don't flicker.
    final sen = t == 0
        ? before
        : t == 1
        ? now
        : (before + (now - before) * t) ~/ 100 * 100;
    final tint = _at(begin, begin + 0.03) - _at(end, min(1, end + 0.12));
    // It hops a little for every coin, and a bit more for the last one.
    final hop = t == 0 || t == 1 ? 0.0 : sin(pi * (t * (_coins - 1) % 1));
    final last = gives ? 0.0 : sin(pi * _at(_end, 1));
    return Transform.scale(
      scale: gives ? 1 - 0.018 * hop : 1 + 0.018 * hop + 0.03 * last,
      child: widget.row(
        id,
        sen,
        Color.lerp(p.ink, gives ? p.down : p.up, tint.clamp(0, 1)),
      ),
    );
  }

  /// The middle of a wallet's amount.
  Offset? _amountOf(String id) {
    final row = _places[id]?.currentContext?.findRenderObject();
    final all = _all.currentContext?.findRenderObject();
    if (row is! RenderBox || all is! RenderBox || !row.hasSize) return null;
    return row.localToGlobal(
      Offset(row.size.width - 48, row.size.height / 2),
      ancestor: all,
    );
  }

  void _paint(Canvas canvas, Palette p) {
    final move = _move;
    if (move == null || !_run.isAnimating) return;
    final from = _amountOf(move.from), to = _amountOf(move.to);
    if (from == null || to == null) return;
    for (var i = 0; i < _coins; i++) {
      final begin = _begin + i * _apart;
      final t = _at(begin, begin + _flight, Curves.easeInOutSine);
      if (t == 0 || t == 1) continue;
      // Out to the side and back, where there is no text in the way.
      final side = Offset(
        -150 - (i % 3) * 34,
        (to.dy - from.dy) * (0.5 + (i % 2 == 0 ? 0.12 : -0.12)),
      );
      final at =
          from * (1 - t) * (1 - t) +
          (from + side) * 2 * t * (1 - t) +
          to * t * t;
      _coin(
        canvas,
        at,
        22 + 6 * sin(pi * t),
        t * 9 + i,
        min(1, min(t, 1 - t) * 10),
        p,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return CustomPaint(
      key: _all,
      foregroundPainter: _Painter(_run, (canvas, _) => _paint(canvas, p)),
      child: AnimatedBuilder(
        animation: _run,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final id in widget.balances.keys)
              Padding(
                key: _places.putIfAbsent(id, GlobalKey.new),
                padding: const EdgeInsets.only(bottom: 8),
                child: _row(id, p),
              ),
          ],
        ),
      ),
    );
  }
}

class _Painter extends CustomPainter {
  _Painter(Animation<double> run, this.draw) : super(repaint: run);
  final void Function(Canvas, Size) draw;
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_Painter old) => true;
}

/// What the chat shows before it answers a move: coins that hop from the name
/// of one wallet to the other.
class CoinHop extends StatefulWidget {
  const CoinHop(this.from, this.to, {super.key});
  final String from, to;

  /// How long the coins take.
  static const time = Duration(milliseconds: 1500);
  @override
  State<CoinHop> createState() => _CoinHopState();
}

class _CoinHopState extends State<CoinHop> with SingleTickerProviderStateMixin {
  static const _coins = 4, _first = 0.12, _apart = 0.13, _hop = 0.36;
  late final _run = AnimationController(vsync: this, duration: CoinHop.time)
    ..forward();

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  /// How far coin [i] is.
  double _of(int i) {
    final begin = _first + i * _apart;
    return Interval(begin, begin + _hop).transform(_run.value);
  }

  void _paint(Canvas canvas, Size size, Palette p) {
    for (var i = 0; i < _coins; i++) {
      final t = _of(i);
      if (t == 0 || t == 1) continue;
      _coin(
        canvas,
        Offset(size.width * t, size.height * 0.72 - 26 * sin(pi * t)),
        18,
        t * 7 + i,
        min(1, min(t, 1 - t) * 8),
        p,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    Widget name(String text, {required bool gives}) => AnimatedBuilder(
      animation: _run,
      builder: (context, child) {
        // It gives way for each coin that leaves, and swells for each that
        // comes.
        var push = 0.0;
        for (var i = 0; i < _coins; i++) {
          final begin = _first + i * _apart + (gives ? -0.05 : _hop - 0.02);
          push = max(
            push,
            sin(pi * Interval(begin, begin + 0.11).transform(_run.value)),
          );
        }
        return Transform.scale(
          scale: 1 + (gives ? -0.08 : 0.14) * push,
          child: child,
        );
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 96),
        child: Words(
          text,
          lines: 1,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: p.ink,
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: const BorderRadius.all(
              bubbleRound,
            ).copyWith(bottomLeft: bubbleTip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              name(widget.from, gives: true),
              CustomPaint(
                size: const Size(92, 46),
                painter: _Painter(_run, (canvas, size) {
                  _paint(canvas, size, p);
                }),
              ),
              name(widget.to, gives: false),
            ],
          ),
        ),
      ),
    );
  }
}
