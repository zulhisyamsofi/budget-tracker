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

  void keepEmoji(String emoji) {
    if (quickEmojis.contains(emoji)) return;
    final own = [..._picked, emoji];
    set(
      'emojis',
      own.skip(own.length > _own ? own.length - _own : 0).join(' '),
    );
  }
}

/// One row of emojis to answer [entry] with, and a button for all others. The
/// one picked is marked, and tapping it again takes it back.
class ReactionPicker extends StatelessWidget {
  const ReactionPicker(this.entry, {super.key, this.onPicked});
  final Entry entry;
  final VoidCallback? onPicked;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final mine = data.book
        .reactionsTo(entry)
        .where((r) => r.by == data.family.me)
        .firstOrNull
        ?.emoji;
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
            () => openSheet(
              context,
              EmojiSheet(selected: mine, (emoji) {
                data.keepEmoji(emoji);
                pick(emoji);
              }),
            ),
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
