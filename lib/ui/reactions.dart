import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/controller.dart';
import '../data/models.dart';
import 'emoji_picker.dart';
import 'emoji_text.dart';
import 'motion.dart';
import 'scope.dart';
import 'widgets.dart';

/// The row to start with, and how a screen reader says each.
const reactionChoices = {
  '❤️': 'Love',
  '👍': 'Good',
  '😂': 'Funny',
  '😮': 'Wow',
  '👏': 'Well done',
  '🙈': 'Oops',
};

/// The person's row: the last few emojis they picked from the full list take
/// the places at the end.
extension Quick on Controller {
  static const _own = 3;

  List<String> get _picked => [
    ...(settings['emojis'] ?? '').split(' ').where((e) => e.isNotEmpty),
  ];

  List<String> get quickEmojis {
    final own = _picked;
    return [
      ...reactionChoices.keys.take(reactionChoices.length - own.length),
      ...own,
    ];
  }

  String? myReaction(Entry entry) => book
      .reactionsTo(entry)
      .where((r) => r.by == family.me)
      .firstOrNull
      ?.emoji;

  void keepEmoji(String emoji) {
    if (quickEmojis.contains(emoji)) return;
    final own = [..._picked, emoji];
    set(
      'emojis',
      own.skip(own.length > _own ? own.length - _own : 0).join(' '),
    );
  }
}

void _openEmojis(BuildContext context, Entry entry) {
  final data = Scope.of(context).data;
  openSheet(
    context,
    EmojiSheet(selected: data.myReaction(entry), (emoji) {
      data.keepEmoji(emoji);
      data.react(entry, emoji);
    }),
  );
}

/// Lifts [message], found at [place], out of a blurred screen, with the emojis
/// to answer [entry] with right above it.
Future<void> showReactions(
  BuildContext context,
  Entry entry,
  GlobalKey place,
  Widget message, {
  required VoidCallback onLift,
}) async {
  Scope.of(context).notice.clear();
  // Else the keyboard comes back for the chat bar afterwards.
  FocusManager.instance.primaryFocus?.unfocus();
  // Without the notice at the bottom, the messages may have moved.
  await WidgetsBinding.instance.endOfFrame;
  if (!context.mounted) return;
  final box = place.currentContext!.findRenderObject()! as RenderBox;
  final at = box.localToGlobal(Offset.zero) & box.size;
  final still = MediaQuery.disableAnimationsOf(context);
  onLift();
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('Close reactions'),
    barrierColor: Colors.transparent,
    transitionDuration: still ? Duration.zero : Durations.short4,
    pageBuilder: (popup, _, _) =>
        _Focused(entry, at, message, () => _openEmojis(context, entry)),
    transitionBuilder: (context, turn, _, child) {
      final back = Scope.of(context).palette.back;
      return Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 8 * turn.value,
                  sigmaY: 8 * turn.value,
                ),
                child: ColoredBox(
                  color: back.withValues(alpha: 0.6 * turn.value),
                ),
              ),
            ),
          ),
          FadeTransition(opacity: turn, child: child),
        ],
      );
    },
  );
}

class _Focused extends StatelessWidget {
  const _Focused(this.entry, this.at, this.message, this.onMore);
  final Entry entry;
  final Rect at;
  final Widget message;
  final VoidCallback onMore;

  /// The row of emojis with its border, and the gap under it.
  static const _row = 60.0, _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final screen = MediaQuery.sizeOf(context);
    final edge = MediaQuery.paddingOf(context);
    // The message stays where it was, unless there is no room above it.
    final top = max(
      min(at.top, screen.height - edge.bottom - 12 - at.height),
      edge.top + 12 + _row + _gap,
    );
    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: 16, color: p.ink),
        child: Stack(
          children: [
            Positioned(
              left: at.left,
              top: top,
              width: at.width,
              child: IgnorePointer(child: message),
            ),
            Positioned(
              left: max(12, at.left - 6),
              right: 12,
              top: top - _gap - _row,
              height: _row,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(_row / 2),
                    border: Border.all(color: p.quiet.withValues(alpha: 0.4)),
                  ),
                  child: ReactionPicker(
                    entry,
                    onPicked: () => Navigator.pop(context),
                    onMore: () {
                      Navigator.pop(context);
                      onMore();
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One row of emojis to answer [entry] with, and a button for all others. The
/// one picked is marked, and tapping it again takes it back.
class ReactionPicker extends StatelessWidget {
  const ReactionPicker(this.entry, {super.key, this.onPicked, this.onMore});
  final Entry entry;
  final VoidCallback? onPicked;

  /// In place of opening the full list from here.
  final VoidCallback? onMore;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final mine = data.myReaction(entry);
    final quick = data.quickEmojis;
    void pick(String emoji) {
      data.react(entry, emoji);
      onPicked?.call();
    }

    Widget button(String label, Widget child, VoidCallback onTap, [bool? on]) =>
        Tap(
          onTap: onTap,
          label: label,
          selected: on,
          colour: on ?? false ? p.mine : p.card,
          radius: 24,
          child: SizedBox.square(
            dimension: 48,
            child: Center(child: ExcludeSemantics(child: child)),
          ),
        );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          for (final emoji in [
            // One picked long ago may have left the row.
            if (mine != null && !quick.contains(mine)) mine,
            ...quick,
          ])
            button(
              tr(reactionChoices[emoji] ?? emoji),
              EmojiText(emoji, size: 24),
              () => pick(emoji),
              emoji == mine,
            ),
          button(
            tr('More emojis'),
            Icon(Icons.add_rounded, size: 26, color: p.quiet),
            onMore ?? () => _openEmojis(context, entry),
          ),
        ],
      ),
    );
  }
}

/// One person's emoji on one message. Another emoji is another reaction.
String reactionKey(Reaction r) => '${r.by} ${r.emoji}';

/// The reactions to [entry], each with who it is from.
class Reactions extends StatelessWidget {
  const Reactions(
    this.entry, {
    super.key,
    required this.end,
    this.onTap,
    this.fresh = const {},
  });
  final Entry entry;

  /// On the right, under a message of my own.
  final bool end;
  final VoidCallback? onTap;

  /// Those that just came in, by [reactionKey].
  final Set<String> fresh;
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: end ? WrapAlignment.end : WrapAlignment.start,
    spacing: 4,
    runSpacing: 4,
    children: [
      for (final r in Scope.of(context).data.book.reactionsTo(entry))
        _Landed(
          key: ValueKey(reactionKey(r)),
          r,
          fresh: fresh.contains(reactionKey(r)),
          onTap: onTap,
        ),
    ],
  );
}

/// A reaction under a message. A new one of my own flies here from where I
/// picked it. Every new one pops in with a burst.
class _Landed extends StatefulWidget {
  const _Landed(this.reaction, {super.key, required this.fresh, this.onTap});
  final Reaction reaction;
  final bool fresh;
  final VoidCallback? onTap;
  @override
  State<_Landed> createState() => _LandedState();
}

class _LandedState extends State<_Landed> with SingleTickerProviderStateMixin {
  /// The part of the run in which it flies.
  static const _flown = 0.5;
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
    value: 1,
  );
  final _face = GlobalKey();
  final _from = lastTouch;
  OverlayEntry? _over;

  bool get _mine => widget.reaction.by == Scope.of(context).data.family.me;

  @override
  void initState() {
    super.initState();
    if (!widget.fresh) return;
    _run.value = 0;
    // The place to land on is known after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Under a panel nobody sees it.
      if (isStill(context) || !(ModalRoute.isCurrentOf(context) ?? true)) {
        _run.value = 1;
        return;
      }
      _over = OverlayEntry(builder: _flight);
      Overlay.of(context, rootOverlay: true).insert(_over!);
      _run.forward(from: _mine ? 0 : _flown).whenComplete(_clear);
    });
  }

  void _clear() {
    _over
      ?..remove()
      ..dispose();
    _over = null;
  }

  @override
  void dispose() {
    _clear();
    _run.dispose();
    super.dispose();
  }

  double _at(double begin, double end, [Curve curve = Curves.linear]) =>
      Interval(begin, end, curve: curve).transform(_run.value);

  /// The emoji on its way and its burst, over everything else.
  Widget _flight(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _run,
          builder: (context, _) {
            final face = _face.currentContext?.findRenderObject();
            if (face is! RenderBox || !face.hasSize) {
              return const SizedBox.shrink();
            }
            final to = face.localToGlobal(face.size.center(Offset.zero));
            return Stack(
              children: [
                if (_run.value < _flown)
                  _emoji(
                    Offset.lerp(
                          _from,
                          to,
                          _at(0.14, _flown, Curves.easeInOutCubic),
                        )! -
                        Offset(0, 50 * sin(pi * _at(0.14, _flown))),
                    // It swells first, then shrinks to its size there.
                    1 +
                        1.1 * _at(0, 0.18, Curves.easeOutBack) -
                        1.5 * _at(0.24, _flown, Curves.easeInCubic),
                    turn: 0.4 * sin(2 * pi * _at(0.1, _flown)),
                  )
                else
                  for (var i = 0; i < 9; i++) _spark(i, to),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _spark(int i, Offset middle) {
    final t = _at(_flown, 1);
    final way = 2 * pi * i / 9 - pi / 2;
    final far = (52 + i % 3 * 18) * Curves.easeOutCubic.transform(t);
    return _emoji(
      middle + Offset(cos(way) * far, sin(way) * far + 46 * t * t),
      0.8 * (1 - 0.5 * t),
      turn: way * t * 0.5,
      fade: min(1, (1 - t) * 2.5),
    );
  }

  Widget _emoji(Offset at, double scale, {double turn = 0, double fade = 1}) =>
      Positioned(
        left: at.dx,
        top: at.dy,
        child: FractionalTranslation(
          translation: const Offset(-0.5, -0.5),
          child: Transform.rotate(
            angle: turn,
            child: Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: fade,
                child: EmojiText(widget.reaction.emoji, size: 24),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final family = scope.data.family;
    final r = widget.reaction;
    return AnimatedBuilder(
      animation: _run,
      builder: (context, child) {
        final t = _at(_flown - 0.04, 0.78);
        return Opacity(
          opacity: min(1, t * 6),
          child: Transform.scale(
            scale: 0.4 + 0.6 * spring.transform(t),
            child: child,
          ),
        );
      },
      child: Tap(
        onTap: _mine ? widget.onTap : null,
        colour: scope.palette.card,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            EmojiText(key: _face, r.emoji, size: 14),
            Flexible(
              child: Text(
                _mine ? tr('You') : family.nameOf(r.by),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
