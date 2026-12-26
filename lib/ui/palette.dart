import 'dart:math';

import 'package:flutter/material.dart';

import '../data/models.dart';

/// The colours of one look. Every screen reads from here.
class Palette {
  const Palette(
    this.back,
    this.ink,
    this.quiet,
    this.card,
    this.mine,
    this.onMine,
    this.theirs,
    this.onTheirs,
    this.link,
  );
  final Color back, ink, quiet, card, mine, onMine, theirs, onTheirs, link;

  bool get _dark => back.computeLuminance() < 0.2;

  /// Money gone, or a budget below zero.
  Color get down => _dark ? const Color(0xFFFFA99F) : const Color(0xFFB91C1C);

  /// Money that came in.
  Color get up => _dark ? const Color(0xFF6FE39A) : const Color(0xFF0B6E37);
}

class Look {
  const Look(this.name, this.light, this.dark);
  final String name;
  final Palette light, dark;
}

const defaultLook = 'blue';
const looks = <String, Look>{
  'blue': Look(
    'Blue and yellow',
    Palette(
      Color(0xFFF4F5F0),
      Color(0xFF12204A),
      Color(0xFF56607C),
      Color(0xFFFFFFFF),
      Color(0xFF2450E0),
      Color(0xFFFFFFFF),
      Color(0xFFFFD84A),
      Color(0xFF12204A),
      Color(0xFF2450E0),
    ),
    Palette(
      Color(0xFF0E1730),
      Color(0xFFF3F6FF),
      Color(0xFFB3C0E2),
      Color(0xFF1D2A50),
      Color(0xFF3D66F5),
      Color(0xFFFFFFFF),
      Color(0xFFFFD84A),
      Color(0xFF12204A),
      Color(0xFFFFD84A),
    ),
  ),
  'orange': Look(
    'Orange and sky',
    Palette(
      Color(0xFFE9F4FC),
      Color(0xFF10283A),
      Color(0xFF4B6272),
      Color(0xFFFFFFFF),
      Color(0xFFFF7A2B),
      Color(0xFF2A1203),
      Color(0xFF96CFF9),
      Color(0xFF10283A),
      Color(0xFFB34A08),
    ),
    Palette(
      Color(0xFF12222E),
      Color(0xFFEFF8FF),
      Color(0xFFAEC5D3),
      Color(0xFF223744),
      Color(0xFFFF7A2B),
      Color(0xFF2A1203),
      Color(0xFFA9D8FB),
      Color(0xFF10283A),
      Color(0xFFFF9D61),
    ),
  ),
  'teal': Look(
    'Teal and mango',
    Palette(
      Color(0xFFE6F3EF),
      Color(0xFF0B3032),
      Color(0xFF44625F),
      Color(0xFFFFFFFF),
      Color(0xFFFFB938),
      Color(0xFF0B3032),
      Color(0xFF0E5E5B),
      Color(0xFFFFFFFF),
      Color(0xFF0E5E5B),
    ),
    Palette(
      Color(0xFF0B3B3C),
      Color(0xFFF1FBF6),
      Color(0xFFB4D6CF),
      Color(0xFF17514F),
      Color(0xFFFFB938),
      Color(0xFF0B3032),
      Color(0xFFBFEDE3),
      Color(0xFF0B3032),
      Color(0xFFFFB938),
    ),
  ),
  'tomato': Look(
    'Tomato and peach',
    Palette(
      Color(0xFFFFDFD3),
      Color(0xFF3A1512),
      Color(0xFF7A443A),
      Color(0xFFFFEFE8),
      Color(0xFFD23722),
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFF3A1512),
      Color(0xFFA92514),
    ),
    Palette(
      Color(0xFF2B100E),
      Color(0xFFFFF0EB),
      Color(0xFFE3B5AA),
      Color(0xFF48201C),
      Color(0xFFD23722),
      Color(0xFFFFFFFF),
      Color(0xFFFFD3C4),
      Color(0xFF3A1512),
      Color(0xFFFF9E88),
    ),
  ),
  'lime': Look(
    'Green and lime',
    Palette(
      Color(0xFFF2F6EA),
      Color(0xFF10301F),
      Color(0xFF4E6658),
      Color(0xFFFFFFFF),
      Color(0xFF0F6B45),
      Color(0xFFFFFFFF),
      Color(0xFFCFF05E),
      Color(0xFF10301F),
      Color(0xFF0F6B45),
    ),
    Palette(
      Color(0xFF0D2218),
      Color(0xFFF1FAF0),
      Color(0xFFAECBB9),
      Color(0xFF1B3B2B),
      Color(0xFF1C7A50),
      Color(0xFFFFFFFF),
      Color(0xFFCFF05E),
      Color(0xFF10301F),
      Color(0xFFCFF05E),
    ),
  ),
  'navy': Look(
    'Navy and pink',
    Palette(
      Color(0xFFFFEFF3),
      Color(0xFF1D2C5E),
      Color(0xFF5E678A),
      Color(0xFFFFFFFF),
      Color(0xFF1D2C5E),
      Color(0xFFFFFFFF),
      Color(0xFFFFA9C0),
      Color(0xFF1D2C5E),
      Color(0xFFB3284F),
    ),
    Palette(
      Color(0xFF121A38),
      Color(0xFFF4F5FF),
      Color(0xFFB4BCDD),
      Color(0xFF232E58),
      Color(0xFFF4F5FF),
      Color(0xFF1D2C5E),
      Color(0xFFFFA9C0),
      Color(0xFF1D2C5E),
      Color(0xFFFFA9C0),
    ),
  ),
  'coral': Look(
    'Turquoise and coral',
    Palette(
      Color(0xFFEAF6F5),
      Color(0xFF0B3238),
      Color(0xFF48666A),
      Color(0xFFFFFFFF),
      Color(0xFF00727E),
      Color(0xFFFFFFFF),
      Color(0xFFFF9E85),
      Color(0xFF3A140B),
      Color(0xFF00727E),
    ),
    Palette(
      Color(0xFF0C2529),
      Color(0xFFEDFAFA),
      Color(0xFFA9C9CC),
      Color(0xFF1B3E43),
      Color(0xFF087C89),
      Color(0xFFFFFFFF),
      Color(0xFFFF9E85),
      Color(0xFF3A140B),
      Color(0xFFFF9E85),
    ),
  ),
};

/// Each budget's own colour in Grid.
const rowColours = <String, Color>{
  'groceries': Color(0xFFFFCF3F),
  'eating': Color(0xFFFF8A73),
  'transport': Color(0xFF7FC4FF),
  'bills': Color(0xFFC9CDD6),
  'fun': Color(0xFFFFAFC6),
  'health': Color(0xFF8CD9B0),
};

/// For budgets people add themselves, in turn. No two are the same, up to 30
/// categories.
const ownRowColours = [
  Color(0xFFC9B6FF),
  Color(0xFFCFE56E),
  Color(0xFF7FDFDD),
  Color(0xFFE6C3A0),
  Color(0xFF9F9530),
  Color(0xFFCA6BB5),
  Color(0xFF43A4A0),
  Color(0xFF8285EB),
  Color(0xFFB48480),
  Color(0xFF64BC65),
  Color(0xFF069CE4),
  Color(0xFFE79C27),
  Color(0xFF8E9AC1),
  Color(0xFF94AE88),
  Color(0xFFDE6672),
  Color(0xFFEA93E8),
  Color(0xFFC8BB31),
  Color(0xFF2EC3D5),
  Color(0xFFF982AA),
  Color(0xFFDA7134),
  Color(0xFFCA9FB7),
  Color(0xFFB591E2),
  Color(0xFF93D771),
  Color(0xFFC9A687),
];

/// The colour of [id] among all the budget [ids], in the order shown.
Color rowColour(String id, Iterable<String> ids) {
  final own = ids.where((i) => !rowColours.containsKey(i)).toList();
  return rowColours[id] ??
      ownRowColours[own.indexOf(id).clamp(0, own.length) %
          ownRowColours.length];
}

/// [colour] as a text colour that is easy to read on [back]: the same hue, as
/// much darker or lighter as it takes.
Color inkOf(Color colour, Color back) {
  final behind = back.computeLuminance();
  double contrast(Color c) {
    final l = c.computeLuminance();
    return (max(l, behind) + 0.05) / (min(l, behind) + 0.05);
  }

  final hsl = HSLColor.fromColor(colour);
  // Darker colours look dull unless they are strong. Greys stay grey.
  var ink = hsl.saturation < 0.2
      ? hsl
      : hsl.withSaturation(max(hsl.saturation, 0.85));
  final step = behind > 0.18 ? -0.01 : 0.01;
  while (contrast(ink.toColor()) < 4.5 &&
      ink.lightness > 0 &&
      ink.lightness < 1) {
    ink = ink.withLightness((ink.lightness + step).clamp(0, 1));
  }
  return ink.toColor();
}

/// The text colour of each category on [back], by name.
Map<String, Color> categoryInks(List<Budget> budgets, Color back) => {
  for (final b in budgets)
    if (b.name.trim().isNotEmpty)
      b.name: inkOf(rowColour(b.id, budgets.map((b) => b.id)), back),
};

const rowInk = Color(0xFF1D2030);
