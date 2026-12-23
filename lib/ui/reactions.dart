import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../data/controller.dart';
import '../data/models.dart';
import 'emoji_picker.dart';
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
    barrierLabel: 'Close reactions',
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
              reactionChoices[emoji] ?? emoji,
              EmojiText(
                emoji,
                size: 24,
                all: !reactionChoices.containsKey(emoji),
              ),
              () => pick(emoji),
              emoji == mine,
            ),
          button(
            'More emojis',
            Icon(Icons.add_rounded, size: 26, color: p.quiet),
            onMore ?? () => _openEmojis(context, entry),
          ),
        ],
      ),
    );
  }
}

/// The reactions to [entry], each with who it is from.
class Reactions extends StatelessWidget {
  const Reactions(this.entry, {super.key, required this.end, this.onTap});
  final Entry entry;

  /// On the right, under a message of my own.
  final bool end;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final family = scope.data.family;
    return Wrap(
      alignment: end ? WrapAlignment.end : WrapAlignment.start,
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final r in scope.data.book.reactionsTo(entry))
          Tap(
            onTap: r.by == family.me ? onTap : null,
            colour: p.card,
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                EmojiText(
                  r.emoji,
                  size: 14,
                  all: !reactionChoices.containsKey(r.emoji),
                ),
                Flexible(
                  child: Text(
                    r.by == family.me ? 'You' : family.nameOf(r.by),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
