import 'dart:math';

import 'package:flutter/material.dart';

import '../data/colours.dart';
import '../data/models.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

/// Text that is easy to read on [back], in a dark or light shade of [tone].
Color _inkOn(Color back, HSLColor tone) {
  // Where black and white are equally easy to read.
  final light = back.computeLuminance() < 0.179;
  var ink = tone
      .withSaturation(light ? tone.saturation : min(tone.saturation, 0.6))
      .withLightness(light ? 0.97 : 0.18);
  while (_contrast(ink.toColor(), back) < 7 &&
      ink.lightness > 0 &&
      ink.lightness < 1) {
    ink = ink.withLightness(
      (ink.lightness + (light ? 0.01 : -0.01)).clamp(0, 1),
    );
  }
  return ink.toColor();
}

/// The colours of the app. Every screen reads from here.
///
/// People pick three: their own messages [mine], the replies [theirs] and the
/// background [back]. The rest follows from those, so that whatever they pick,
/// everything can be read.
class Palette {
  const Palette._(
    this.back,
    this.ink,
    this.quiet,
    this.card,
    this.mine,
    this.onMine,
    this.theirs,
    this.onTheirs,
    this.link,
    this.down,
    this.up,
  );

  factory Palette({
    required Color mine,
    required Color theirs,
    required Color back,
  }) {
    final tone = HSLColor.fromColor(mine);
    final ink = _inkOn(back, tone);
    final dark = ink.computeLuminance() > back.computeLuminance();
    final card = _cardOn(back, ink, dark: dark);

    /// [colour], as much closer to the ink as it takes to read it.
    Color readable(Color colour) {
      for (var i = 0; i < 20; i++) {
        final c = Color.lerp(colour, ink, i / 20)!;
        if (_contrast(c, back) >= 4.5 && _contrast(c, card) >= 4.5) return c;
      }
      return ink;
    }

    return Palette._(
      back,
      ink,
      readable(Color.lerp(ink, back, 0.3)!),
      card,
      mine,
      _inkOn(mine, tone),
      theirs,
      _inkOn(theirs, tone),
      readable(
        _contrast(mine, back) >= _contrast(theirs, back) ? mine : theirs,
      ),
      readable(dark ? const Color(0xFFFFA99F) : const Color(0xFFB91C1C)),
      readable(dark ? const Color(0xFF6FE39A) : const Color(0xFF0B6E37)),
    );
  }

  final Color back, ink, quiet, card, mine, onMine, theirs, onTheirs, link;

  /// Money gone, or a budget below zero.
  final Color down;

  /// Money that came in.
  final Color up;

  /// Light text on a dark background.
  bool get dark => ink.computeLuminance() > back.computeLuminance();

  /// The line around a [surface] in one of the picked colours, when it would
  /// otherwise disappear in the background.
  Color? edgeOf(Color? surface) =>
      (surface == mine || surface == theirs) && _contrast(surface!, back) < 1.1
      ? quiet
      : null;
}

Color _cardOn(Color back, Color ink, {required bool dark}) {
  final hsl = HSLColor.fromColor(back);
  Color shade(double by) =>
      hsl.withLightness((hsl.lightness + by).clamp(0, 1)).toColor();
  if (dark) {
    final lighter = shade(0.09);
    return _contrast(lighter, ink) >= 7 ? lighter : shade(-0.07);
  }
  // White, unless the background is too light to see it on.
  final card = Color.lerp(
    back,
    Colors.white,
    ((hsl.lightness - 0.5) / 0.42).clamp(0.35, 1),
  )!;
  if (_contrast(card, back) >= 1.06) return card;
  var by = -0.05;
  while (_contrast(shade(by), back) < 1.06) {
    by -= 0.01;
  }
  return shade(by);
}

/// The three colours that people pick, as RRGGBB.
typedef Picked = ({int mine, int theirs, int back});

/// Up to 0.33.0 there were seven pairs to choose from. Who had chosen one
/// keeps its colours until they pick their own.
const _pairs = <String, ({Picked light, Picked dark})>{
  'blue': (
    light: (mine: 0x2450E0, theirs: 0xFFD84A, back: 0xF4F5F0),
    dark: (mine: 0x3D66F5, theirs: 0xFFD84A, back: 0x0E1730),
  ),
  'orange': (
    light: (mine: 0xFF7A2B, theirs: 0x96CFF9, back: 0xE9F4FC),
    dark: (mine: 0xFF7A2B, theirs: 0xA9D8FB, back: 0x12222E),
  ),
  'teal': (
    light: (mine: 0xFFB938, theirs: 0x0E5E5B, back: 0xE6F3EF),
    dark: (mine: 0xFFB938, theirs: 0xBFEDE3, back: 0x0B3B3C),
  ),
  'tomato': (
    light: (mine: 0xD23722, theirs: 0xFFFFFF, back: 0xFFDFD3),
    dark: (mine: 0xD23722, theirs: 0xFFD3C4, back: 0x2B100E),
  ),
  'lime': (
    light: (mine: 0x0F6B45, theirs: 0xCFF05E, back: 0xF2F6EA),
    dark: (mine: 0x1C7A50, theirs: 0xCFF05E, back: 0x0D2218),
  ),
  'navy': (
    light: (mine: 0x1D2C5E, theirs: 0xFFA9C0, back: 0xFFEFF3),
    dark: (mine: 0xF4F5FF, theirs: 0xFFA9C0, back: 0x121A38),
  ),
  'coral': (
    light: (mine: 0x00727E, theirs: 0xFF9E85, back: 0xEAF6F5),
    dark: (mine: 0x087C89, theirs: 0xFF9E85, back: 0x0C2529),
  ),
};
final _usual = _pairs['blue']!;

/// The settings with the picked colours. Light and dark each have their own
/// background, and share the two colours of the chat.
const mineKey = 'chat1', theirsKey = 'chat2';
String backKey({required bool dark}) => dark ? 'backDark' : 'back';
const colourKeys = [mineKey, theirsKey, 'back', 'backDark', 'colour'];

/// Whether someone has other colours than a new user.
bool ownColours(Map<String, String> settings) =>
    [
      mineKey,
      theirsKey,
      'back',
      'backDark',
    ].any((k) => readColour(settings[k]) != null) ||
    (_pairs.containsKey(settings['colour']) && settings['colour'] != 'blue');

/// A colour written as RRGGBB or RGB, with or without #. Null for anything
/// else.
int? readColour(String? text) {
  final code = RegExp(
    r'^#?([0-9a-f]{6}|[0-9a-f]{3})$',
    caseSensitive: false,
  ).firstMatch(text?.trim() ?? '')?[1];
  if (code == null) return null;
  return int.parse(
    code.length == 6 ? code : code.split('').map((c) => '$c$c').join(),
    radix: 16,
  );
}

/// How it is saved and shown.
String writeColour(Color colour) => (colour.toARGB32() & 0xFFFFFF)
    .toRadixString(16)
    .padLeft(6, '0')
    .toUpperCase();

Palette lookOf(Map<String, String> settings, {required bool dark}) {
  final pair = _pairs[settings['colour']] ?? _usual;
  final usual = dark ? pair.dark : pair.light;
  final other = readColour(settings[backKey(dark: !dark)]);
  final back =
      readColour(settings[backKey(dark: dark)]) ??
      (other == null ? null : _turned(other, dark: dark)) ??
      usual.back;
  return Palette(
    mine: solid(readColour(settings[mineKey]) ?? usual.mine),
    theirs: solid(readColour(settings[theirsKey]) ?? usual.theirs),
    back: solid(back),
  );
}

/// The background for dark that goes with one picked for light, or the other
/// way around.
int _turned(int back, {required bool dark}) {
  final hsl = HSLColor.fromColor(solid(back));
  return hsl
          .withSaturation(min(hsl.saturation, 0.55))
          .withLightness(dark ? 0.12 : 0.95)
          .toColor()
          .toARGB32() &
      0xFFFFFF;
}

Color solid(int rgb) => Color(0xFF000000 | rgb);

/// The colour of [budget] among all [budgets].
Color rowColour(Budget budget, Iterable<Budget> budgets) =>
    solid(coloursOf(budgets)[budget.id] ?? budget.colour ?? moreColours.first);

/// [colour] as a text colour that is easy to read on [back]: the same hue, as
/// much darker or lighter as it takes.
Color inkOf(Color colour, Color back) {
  final hsl = HSLColor.fromColor(colour);
  // Darker colours look dull unless they are strong. Greys stay grey.
  var ink = hsl.saturation < 0.2
      ? hsl
      : hsl.withSaturation(max(hsl.saturation, 0.85));
  final step = back.computeLuminance() > 0.179 ? -0.01 : 0.01;
  while (_contrast(ink.toColor(), back) < 4.5 &&
      ink.lightness > 0 &&
      ink.lightness < 1) {
    ink = ink.withLightness((ink.lightness + step).clamp(0, 1));
  }
  return ink.toColor();
}

/// The text colour of each category on [back], by name.
/// [gone] are deleted ones, which old replies still name.
Map<String, Color> categoryInks(
  List<Budget> budgets,
  Color back, {
  List<Budget> gone = const [],
}) {
  return {
    for (final b in gone.followedBy(budgets))
      if (b.name.trim().isNotEmpty) b.name: inkOf(rowColour(b, budgets), back),
  };
}

/// On any of those colours.
const rowInk = Color(0xFF1D2030);
