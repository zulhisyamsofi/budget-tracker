import 'package:flutter/material.dart';

import '../data/models.dart';
import 'scope.dart';
import 'widgets.dart';

/// What can be picked, and how a screen reader says it.
const reactionChoices = {
  '❤️': 'Love',
  '👍': 'Good',
  '😂': 'Funny',
  '😮': 'Wow',
  '👏': 'Well done',
  '🙈': 'Oops',
};

/// One row of emojis to answer [entry] with. The one picked is marked, and
/// tapping it again takes it back.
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
        .firstOrNull;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          for (final MapEntry(key: emoji, value: name)
              in reactionChoices.entries)
            Tap(
              onTap: () {
                data.react(entry, emoji);
                onPicked?.call();
              },
              label: name,
              selected: emoji == mine?.emoji,
              colour: emoji == mine?.emoji ? p.mine : p.card,
              radius: 24,
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: ExcludeSemantics(
                    child: Text(
                      emoji,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontSize: 24, height: 1.2),
                    ),
                  ),
                ),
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
            child: Text(
              '${r.emoji} ${r.by == family.me ? 'You' : family.nameOf(r.by)}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}
