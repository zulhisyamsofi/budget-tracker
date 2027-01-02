/// How messages move in the chat: one that is sent lifts out of the bar and
/// lands in the talk, the older ones make room, and the reply is "typed" first.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'emoji_text.dart';
import 'scope.dart';

/// How long a sent message is on its way.
const landingTime = Duration(milliseconds: 620);

/// How long the dots of a reply show.
const typingTime = Duration(milliseconds: 650);

/// The corners of a message. The one that points at its writer is sharp.
const bubbleRound = Radius.circular(19), bubbleTip = Radius.circular(5);

const _pop = Duration(milliseconds: 340);

/// From one message to the next when one text holds several.
const messageGap = Duration(milliseconds: 700);

/// Goes a little too far and settles, like a light spring.
const _spring = Cubic(0.32, 1.3, 0.48, 1);

/// Which bubble of the person is the new one.
enum Fresh {
  /// The message itself.
  message,

  /// Their answer to the question about the category.
  answer,

  /// None: what they sent completes a message that was already there.
  added,
}

/// A text on its way from the bar to its bubble.
class Sent {
  Sent(this.text, this.from);
  final String text;

  /// Where it was typed, on the screen.
  final Rect from;

  /// The bubble to land on, and how it looks. Known once it is built. Without
  /// it, such as for a spend on another day, the text flies off.
  GlobalKey? place;
  Widget? bubble;

  final landed = ValueNotifier(false);
}

/// Something new in the talk. It moves once, and never again after that.
class Arrival {
  Arrival(this.fresh, {this.sent, this.over = 0, this.delay = Duration.zero});
  final Fresh fresh;
  final Sent? sent;

  /// The height of what it takes the place of.
  final double over;
  final Duration delay;
  var _grown = false, _shown = false, _answered = false, _reacted = false;
}

/// Gives a new part of the talk its room little by little, so that the older
/// messages slide up. Later changes in height go the same way.
class Grow extends StatefulWidget {
  const Grow({super.key, this.arrival, required this.child});
  final Arrival? arrival;
  final Widget child;
  @override
  State<Grow> createState() => _GrowState();
}

class _GrowState extends State<Grow> {
  double? _height;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    final a = widget.arrival;
    if (a == null || a._grown) return;
    a._grown = true;
    _height = a.over;
    void open() {
      if (mounted) setState(() => _height = null);
    }

    if (a.delay > Duration.zero) {
      _wait = Timer(a.delay, open);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => open());
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Without motion an AnimatedSize of no time breaks as it goes away.
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedSize(
      duration: const Duration(milliseconds: 460),
      curve: const Cubic(0.26, 1.12, 0.45, 1),
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: _Room(_height, child: widget.child),
    );
  }
}

/// Takes [height], whatever the height of its child.
class _Room extends SingleChildRenderObjectWidget {
  const _Room(this.height, {required super.child});
  final double? height;
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRoom(height);
  @override
  void updateRenderObject(BuildContext context, _RenderRoom object) =>
      object.height = height;
}

class _RenderRoom extends RenderProxyBox {
  _RenderRoom(this._height);
  double? _height;
  set height(double? height) {
    if (height == _height) return;
    _height = height;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    child!.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(
      Size(child!.size.width, _height ?? child!.size.height),
    );
  }
}

/// A new bubble: out of sight until the text from the bar lands on it, or else
/// popping up from its own corner.
class NewBubble extends StatefulWidget {
  const NewBubble(
    this.arrival, {
    super.key,
    this.mine = true,
    required this.child,
  });

  /// Null for a bubble that was there already.
  final Arrival? arrival;
  final bool mine;
  final Widget child;
  @override
  State<NewBubble> createState() => _NewBubbleState();
}

class _NewBubbleState extends State<NewBubble>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: _pop, value: 1);
  Timer? _wait;
  Sent? _sent;

  bool get _joins => widget.arrival?.fresh == Fresh.added;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(NewBubble old) {
    super.didUpdateWidget(old);
    if (old.arrival != widget.arrival) _start();
  }

  void _start() {
    _wait?.cancel();
    _sent?.landed.removeListener(_land);
    _sent = null;
    _run.value = 1;
    final a = widget.arrival;
    if (a == null || a._shown) return;
    a._shown = true;
    if (a.sent case final sent? when !sent.landed.value) {
      _sent = sent..landed.addListener(_land);
    } else if (!_joins) {
      _run.value = 0;
      _wait = Timer(a.delay, _run.forward);
    }
  }

  void _land() {
    _sent?.landed.removeListener(_land);
    if (!mounted) return;
    setState(() => _sent = null);
    if (_joins) _run.forward(from: 0);
  }

  @override
  void dispose() {
    _wait?.cancel();
    _sent?.landed.removeListener(_land);
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, child) {
      final t = _run.value;
      return Opacity(
        opacity: _joins
            ? 1
            : _sent != null
            ? 0
            : min(1, t * 3),
        child: Transform.scale(
          scale: _joins
              ? 1 + 0.07 * sin(pi * t)
              : 0.5 + 0.5 * _spring.transform(t),
          alignment: widget.mine ? Alignment.bottomRight : Alignment.bottomLeft,
          child: child,
        ),
      );
    },
    child: widget.child,
  );
}

/// The app's emoji under a message, on the side of that message. Under a new
/// one it pops up once the message has landed, before the reply.
class AppReaction extends StatefulWidget {
  const AppReaction(this.emoji, {super.key, this.arrival, this.mine = true});
  final String emoji;
  final Arrival? arrival;
  final bool mine;
  @override
  State<AppReaction> createState() => _AppReactionState();
}

class _AppReactionState extends State<AppReaction>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(AppReaction old) {
    super.didUpdateWidget(old);
    if (old.arrival != widget.arrival) _start();
  }

  void _start() {
    _wait?.cancel();
    _run.value = 1;
    final a = widget.arrival;
    if (a == null || a._reacted) return;
    a._reacted = true;
    _run.value = 0;
    _wait = Timer(
      a.delay + landingTime + const Duration(milliseconds: 260),
      _run.forward,
    );
  }

  @override
  void dispose() {
    _wait?.cancel();
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, child) => Opacity(
      opacity: min(1, _run.value * 4),
      child: Transform.scale(
        scale: 0.2 + 0.8 * _spring.transform(_run.value),
        alignment: widget.mine ? Alignment.topRight : Alignment.topLeft,
        child: child,
      ),
    ),
    child: Align(
      alignment: widget.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Scope.of(context).palette.card,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: EmojiText(widget.emoji, size: 16),
        ),
      ),
    ),
  );
}

/// The app's side of a new message: dots while it "types", then the reply.
class TypedReply extends StatefulWidget {
  const TypedReply(
    this.arrival, {
    super.key,
    this.scene,
    this.sceneTime = typingTime,
    required this.child,
  });
  final Arrival? arrival;

  /// Shown in place of the dots, for [sceneTime].
  final Widget? scene;
  final Duration sceneTime;
  final Widget child;
  @override
  State<TypedReply> createState() => _TypedReplyState();
}

enum _Stage { waiting, typing, said }

class _TypedReplyState extends State<TypedReply>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: _pop, value: 1);
  var _stage = _Stage.said;
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(TypedReply old) {
    super.didUpdateWidget(old);
    if (old.arrival != widget.arrival) _start();
  }

  void _start() {
    _next?.cancel();
    _stage = _Stage.said;
    _run.value = 1;
    final a = widget.arrival;
    if (a == null || a._answered) return;
    a._answered = true;
    _stage = _Stage.waiting;
    // The dots come up once the message has landed.
    _next = Timer(a.delay + landingTime, () {
      _show(_Stage.typing);
      _next = Timer(widget.sceneTime, () => _show(_Stage.said));
    });
  }

  void _show(_Stage stage) {
    setState(() => _stage = stage);
    _run.forward(from: 0);
  }

  @override
  void dispose() {
    _next?.cancel();
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, child) => Opacity(
      opacity: min(1, _run.value * 4),
      child: Transform.scale(
        scale: 0.6 + 0.4 * _spring.transform(_run.value),
        alignment: Alignment.bottomLeft,
        child: child,
      ),
    ),
    child: switch (_stage) {
      _Stage.waiting => const SizedBox(width: double.infinity),
      _Stage.typing => widget.scene ?? const TypingDots(),
      _Stage.said => widget.child,
    },
  );
}

/// Someone is typing.
class TypingDots extends StatefulWidget {
  const TypingDots({super.key});
  @override
  State<TypingDots> createState() => _DotsState();
}

class _DotsState extends State<TypingDots> with SingleTickerProviderStateMixin {
  // Longer than it is ever on the screen.
  late final _run = AnimationController(vsync: this, duration: typingTime * 2)
    ..forward();

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return ExcludeSemantics(
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const ValueKey('typing'),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: p.theirs,
            borderRadius: const BorderRadius.all(
              Radius.circular(17),
            ).copyWith(bottomLeft: bubbleTip),
          ),
          child: AnimatedBuilder(
            animation: _run,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [for (var i = 0; i < 3; i++) _dot(i, p.onTheirs)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dot(int i, Color colour) {
    // One wave, passed from dot to dot.
    final up = max(0.0, sin(2 * pi * (_run.value * 2.4 - i * 0.16)));
    return Transform.translate(
      offset: Offset(0, -4 * up),
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: colour.withValues(alpha: 0.45 + 0.55 * up),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// Draws [sent] on its way. Lies over the bar and the talk, and fills the same
/// space as they do.
class Flight extends StatefulWidget {
  const Flight(this.sent, {super.key, required this.joins, this.onDone});
  final Sent sent;

  /// It melts into the bubble it lands on instead of becoming that bubble.
  final bool joins;
  final VoidCallback? onDone;
  @override
  State<Flight> createState() => _FlightState();
}

class _FlightState extends State<Flight> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: landingTime)
    ..forward().whenComplete(() {
      widget.sent.landed.value = true;
      widget.onDone?.call();
    });

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  double _at(double begin, double end) =>
      Interval(begin, end).transform(_run.value);

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _run,
        builder: (context, _) => _bubble(context),
      ),
    ),
  );

  Widget _bubble(BuildContext context) {
    final p = Scope.of(context).palette;
    final sent = widget.sent;
    final me = context.findRenderObject() as RenderBox?;
    final there = sent.place?.currentContext?.findRenderObject() as RenderBox?;
    Offset local(Offset at) =>
        me != null && me.hasSize ? me.globalToLocal(at) : at;
    final from = local(sent.from.topLeft) & sent.from.size;
    // Without a bubble in sight, up and away.
    final lost = there == null || !there.hasSize;
    var to = lost
        ? (from.topRight + Offset(-from.width * 0.6, -260)) &
              Size(from.width * 0.6, 40)
        : local(there.localToGlobal(Offset.zero)) & there.size;
    // What joins a message goes to where its amount is, and melts in there.
    if (widget.joins && !lost) {
      to = Rect.fromLTRB(
        max(to.left, to.right - 62),
        to.top,
        to.right,
        to.bottom,
      );
    }

    final t = _run.value;
    // First it takes its own shape, while the spring carries it up.
    final shape = Curves.easeOutQuad.transform(_at(0, 0.6));
    final size = Size.lerp(from.size, to.size, shape)!;
    final corner = Offset.lerp(
      from.bottomRight,
      to.bottomRight,
      _spring.transform(t),
    )!;
    final rect = corner - Offset(size.width, size.height) & size;
    final colour = _at(0, 0.1);
    final become = !widget.joins && !lost ? sent.bubble : null;
    final settled = become == null ? 0.0 : _at(0.32, 0.55);
    const round = bubbleRound, sharp = bubbleTip;
    return Stack(
      // It may still be over the bar when the keyboard moves.
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: rect,
          child: Opacity(
            opacity: become == null ? 1 - _at(0.45, 0.7) : 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color.lerp(p.card, p.mine, colour),
                borderRadius: BorderRadius.only(
                  topLeft: round,
                  topRight: round,
                  bottomLeft: round,
                  bottomRight: Radius.lerp(round, sharp, shape)!,
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: Opacity(
                      opacity:
                          1 -
                          (become == null ? _at(0.4, 0.65) : _at(0.18, 0.36)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Words(
                            sent.text,
                            lines: 1,
                            style: TextStyle(
                              fontSize: 17 - 2 * shape,
                              fontWeight: FontWeight.w600,
                              color: Color.lerp(p.ink, p.onMine, colour),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (become != null && settled > 0)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      width: to.width,
                      height: to.height,
                      child: Opacity(opacity: settled, child: become),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
