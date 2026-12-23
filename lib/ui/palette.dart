import 'package:flutter/material.dart';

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

/// For budgets people add themselves, in turn.
const ownRowColours = [
  Color(0xFFC9B6FF),
  Color(0xFFCFE56E),
  Color(0xFF7FDFDD),
  Color(0xFFE6C3A0),
];

/// The colour of [id] among all the budget [ids], in the order shown.
Color rowColour(String id, Iterable<String> ids) {
  final own = ids.where((i) => !rowColours.containsKey(i)).toList();
  return rowColours[id] ??
      ownRowColours[own.indexOf(id).clamp(0, own.length) %
          ownRowColours.length];
}

const rowInk = Color(0xFF1D2030);
