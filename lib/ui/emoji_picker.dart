import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'scope.dart';
import 'widgets.dart';

/// The font with every emoji. It is large, so it loads when first needed.
const allEmojis = 'AllEmoji';

typedef Emoji = ({String emoji, String label, String words});

/// Every emoji by group, in the order of [_groups], made by tool/emoji.py.
Future<List<List<Emoji>>> loadEmojis() =>
    _emojis ??= _load().onError((Object error, trace) {
      _emojis = null; // Offline in a browser, so the next time may work.
      return Future.error(error, trace);
    });
Future<List<List<Emoji>>>? _emojis;

Future<List<List<Emoji>>> _load() async {
  final (text, _) = await (
    rootBundle.loadString('assets/emoji/all.txt', cache: false),
    (FontLoader(
      allEmojis,
    )..addFont(rootBundle.load('assets/emoji/all.ttf'))).load(),
  ).wait;
  final groups = <List<Emoji>>[];
  for (final line in text.trim().split('\n')) {
    if (line == '#') {
      groups.add([]);
    } else if (line.split('\t') case [final emoji, final label, final more]) {
      // Each word starts after a space, for the search.
      final said = label.toLowerCase().replaceAll(
        RegExp(r'[^\p{L}\p{N}]+', unicode: true),
        ' ',
      );
      groups.last.add((emoji: emoji, label: label, words: ' $said $more'));
    }
  }
  return groups;
}

/// The emojis that fit every word of [search], those named so first.
List<Emoji> findEmojis(List<List<Emoji>> groups, String search) {
  final words = search.toLowerCase().trim().split(RegExp(r'\s+'));
  final found = [
    for (final e in groups.expand((g) => g))
      if (words.every((w) => e.words.contains(' $w'))) e,
  ];
  bool named(Emoji e) =>
      words.every((w) => ' ${e.label.toLowerCase()}'.contains(' $w'));
  return [...found.where(named), ...found.where((e) => !named(e))];
}

/// One emoji. Those the app does not use itself need the large font.
class EmojiText extends StatelessWidget {
  const EmojiText(this.emoji, {super.key, required this.size, this.all = true});
  final String emoji;
  final double size;
  final bool all;
  @override
  Widget build(BuildContext context) {
    if (all) unawaited(loadEmojis().then((_) {}, onError: (Object _) {}));
    return Text(
      emoji,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: size,
        height: 1.2,
        fontFamily: all ? allEmojis : null,
      ),
    );
  }
}

const _groups = [
  (Icons.emoji_emotions_outlined, 'Smileys and people'),
  (Icons.pets_rounded, 'Animals and nature'),
  (Icons.restaurant_rounded, 'Food and drink'),
  (Icons.sports_soccer_rounded, 'Activities'),
  (Icons.directions_car_filled_outlined, 'Travel and places'),
  (Icons.lightbulb_outline_rounded, 'Objects'),
  (Icons.emoji_symbols_rounded, 'Symbols'),
  (Icons.flag_outlined, 'Flags'),
];

/// Every emoji, by group or by name.
class EmojiSheet extends StatefulWidget {
  const EmojiSheet(this.onPicked, {super.key, this.selected});
  final ValueChanged<String> onPicked;
  final String? selected;
  @override
  State<EmojiSheet> createState() => _EmojiSheetState();
}

class _EmojiSheetState extends State<EmojiSheet> {
  final _search = TextEditingController();
  late var _all = loadEmojis();
  var _group = 0;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final search = _search.text.trim();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Material(
        color: p.back,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, room) => SizedBox(
            height: min(room.maxHeight, 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Always there, so that the field under it keeps the keyboard.
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                  child: room.maxHeight < 420
                      ? null
                      : Row(
                          children: [
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Pick an emoji',
                                style: big(28).copyWith(color: p.ink),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Close',
                              onPressed: () => Navigator.pop(context),
                              icon: Icon(Icons.close_rounded, color: p.ink),
                            ),
                          ],
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Field('Search', _search, hint: 'Happy, cake, kucing'),
                ),
                Expanded(
                  child: FutureBuilder(
                    future: _all,
                    builder: (context, loaded) => switch (loaded) {
                      AsyncSnapshot(hasError: true) => _note(
                        'The emojis could not be loaded. Check your connection.',
                        LinkButton(
                          'Try again',
                          onTap: () => setState(() {
                            _all = loadEmojis();
                          }),
                        ),
                      ),
                      AsyncSnapshot(:final data?) => _list(data, search),
                      _ => _note('Getting the emojis…'),
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _note(String text, [Widget? more]) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Quiet(text, size: 17, align: TextAlign.center),
          ?more,
        ],
      ),
    ),
  );

  Widget _list(List<List<Emoji>> groups, String search) {
    final p = Scope.of(context).palette;
    final shown = search.isEmpty ? groups[_group] : findEmojis(groups, search);
    return Column(
      children: [
        if (search.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: Row(
              children: [
                for (final (i, (icon, name)) in _groups.indexed)
                  Expanded(
                    child: Tap(
                      onTap: () => setState(() => _group = i),
                      label: name,
                      selected: i == _group,
                      colour: i == _group ? p.mine : null,
                      ink: i == _group ? p.onMine : p.quiet,
                      radius: 16,
                      child: SizedBox(height: 44, child: Icon(icon, size: 24)),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: shown.isEmpty
              ? _note('No emoji found for “$search”.')
              : GridView.builder(
                  // Another list starts from its top.
                  key: ValueKey((_group, search)),
                  padding: EdgeInsets.fromLTRB(
                    14,
                    8,
                    14,
                    14 + MediaQuery.paddingOf(context).bottom,
                  ),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 52,
                  ),
                  itemCount: shown.length,
                  itemBuilder: (context, i) {
                    final e = shown[i];
                    return Tap(
                      onTap: () {
                        Navigator.pop(context);
                        widget.onPicked(e.emoji);
                      },
                      label: e.label,
                      selected: e.emoji == widget.selected,
                      colour: e.emoji == widget.selected ? p.mine : null,
                      radius: 14,
                      child: Center(
                        child: ExcludeSemantics(
                          child: EmojiText(e.emoji, size: 28),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
