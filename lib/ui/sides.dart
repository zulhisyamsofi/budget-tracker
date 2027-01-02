import 'package:flutter/material.dart';

import '../data/controller.dart';
import '../data/language.dart';
import '../data/models.dart';
import 'scope.dart';
import 'widgets.dart';

/// Whether a category or a savings jar is private or shared, with what comes
/// along when that changes. It is saved with the rest of its sheet.
class SidePick extends StatelessWidget {
  const SidePick({
    super.key,
    this.of,
    required this.shared,
    required this.onPick,
    this.past = false,
    this.onPast,
  });

  /// The category or jar, or null for a new one.
  final Item? of;
  final bool shared;
  final ValueChanged<bool> onPick;

  /// For a category: my spends from before are shared too.
  final bool past;
  final ValueChanged<bool>? onPast;

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    if (!data.family.available) return const SizedBox.shrink();
    final item = of;
    final now = item != null && data.isShared(item);
    final other = now && data.family.inside ? data.alsoUsedBy(item) : null;
    final twin = item is Budget && shared != now ? data.twinOf(item) : null;
    final count = item is Budget && !now ? data.spendsIn(item).length : 0;
    final asksPast = shared && !now && count > 0 && onPast != null;
    final note = !data.family.inside
        ? shared
              ? tr('You need a family first. Then your family can use it too.')
              : null
        : other != null
        ? item is Jar
              ? tr('{name} put money in it too, so it stays shared.', {
                  'name': data.family.nameOf(other),
                })
              : tr('{name} has spends in it too, so it stays shared.', {
                  'name': data.family.nameOf(other),
                })
        : twin != null
        ? shared
              ? tr('It becomes one with the {name} you already share.', {
                  'name': twin.plainName,
                })
              : tr('It becomes one with your private {name}.', {
                  'name': twin.plainName,
                })
        : shared == now
        ? shared
              ? tr('Your family sees it and can add to it.')
              : tr('Only you see it.')
        : shared
        ? item is Jar
              ? tr(
                  'Your family will see what is in it, and can add to it. Never your wallets.',
                )
              : tr('Your family will see it and can add to it.')
        : tr('It goes away on your family’s phones, and stays on yours.');
    return Labelled(
      tr('Who can see it'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Choice(
            {false: tr('Private'), true: tr('Shared')},
            shared,
            // What belongs to someone else can't be taken away from them.
            (to) => other == null ? onPick(to) : null,
          ),
          if (note != null) Quiet(note),
          if (shared && !data.family.inside)
            Align(
              alignment: Alignment.centerLeft,
              child: LinkButton(
                tr('Set up your family'),
                onTap: () {
                  Navigator.popUntil(context, (route) => route.isFirst);
                  data.set('space', 'family');
                },
              ),
            ),
          if (asksPast) ...[
            Chips(
              {
                false: tr('Only new spends'),
                true: count == 1
                    ? tr('My past one too')
                    : tr('My {count} past ones too', {'count': count}),
              },
              past,
              onPast!,
            ),
            Quiet(
              past
                  ? tr(
                      'Your family will see your past spends in it, without the wallet.',
                    )
                  : tr('What you spent before stays private.'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Saves a change of [SidePick], and gives how to undo it. Null when nothing
/// changes.
Undo? changeSide(
  Controller data,
  Item item, {
  required bool share,
  bool past = false,
}) {
  if (!data.family.inside || data.isShared(item) == share) return null;
  if (!share && data.alsoUsedBy(item) != null) return null;
  return switch (item) {
    Budget() when share => data.shareBudget(item, past: past).undo,
    Budget() => data.keepBudget(item).undo,
    Jar() when share => data.shareJar(item),
    Jar() => data.keepJar(item),
    _ => null,
  };
}

/// Marks what the family can see.
class SharedMark extends StatelessWidget {
  const SharedMark({super.key, this.size = 15});
  final double size;
  @override
  Widget build(BuildContext context) =>
      Icon(Icons.group_rounded, size: size, semanticLabel: tr('Shared'));
}

/// For people who knew Personal and Family as two sides: what became of them,
/// and what to do with a category that is there twice.
class OneBookSheet extends StatefulWidget {
  const OneBookSheet({super.key});
  @override
  State<OneBookSheet> createState() => _OneBookSheetState();
}

class _OneBookSheetState extends State<OneBookSheet> {
  final _join = <String>{};

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final twins = [
      for (final b in data.book.budgets)
        if (b.twin && !b.shared) b,
    ];
    return SheetFrame(
      title: tr('Personal and Family are one now'),
      children: [
        Quiet(
          tr(
            'Everything is in one chat. Each category and savings jar is Private or Shared, and a spend follows its category.',
          ),
          size: 17,
        ),
        Quiet(
          tr(
            'Nothing of yours was shared by this. The big number now counts both.',
          ),
          size: 17,
        ),
        if (twins.isNotEmpty) ...[
          Text(
            tr('These are there twice, a private and a shared one:'),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          for (final b in twins)
            Labelled(
              b.plainName,
              Chips(
                {false: tr('Keep both'), true: tr('Only the shared one')},
                _join.contains(b.id),
                (join) =>
                    setState(() => join ? _join.add(b.id) : _join.remove(b.id)),
              ),
            ),
          Quiet(
            tr(
              'With only the shared one, new spends go to your family. What you spent before stays private.',
            ),
          ),
        ],
        BigButton(
          tr('OK'),
          colour: p.mine,
          ink: p.onMine,
          onTap: () {
            for (final b in twins) {
              if (_join.contains(b.id)) data.shareBudget(b);
            }
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
