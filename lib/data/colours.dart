import 'models.dart';

/// The colours of the usual categories, as RRGGBB.
const usualColours = {
  'groceries': 0xFFCF3F,
  'eating': 0xFF8A73,
  'transport': 0x7FC4FF,
  'bills': 0xC9CDD6,
  'fun': 0xFFAFC6,
  'health': 0x8CD9B0,
};

/// For categories people add themselves, in turn. No two are the same, up to
/// 30 categories.
const moreColours = [
  0xC9B6FF,
  0xCFE56E,
  0x7FDFDD,
  0xE6C3A0,
  0x9F9530,
  0xCA6BB5,
  0x43A4A0,
  0x8285EB,
  0xB48480,
  0x64BC65,
  0x069CE4,
  0xE79C27,
  0x8E9AC1,
  0x94AE88,
  0xDE6672,
  0xEA93E8,
  0xC8BB31,
  0x2EC3D5,
  0xF982AA,
  0xDA7134,
  0xCA9FB7,
  0xB591E2,
  0x93D771,
  0xC9A687,
];

/// Every colour there is to choose from.
final allColours = [...usualColours.values, ...moreColours];

/// The colour of each category by id, given all of them in the order shown.
/// One that was chosen is kept. The others get one that nobody has.
Map<String, int> coloursOf(Iterable<Budget> budgets) {
  // The family's keep theirs, so that they look the same on every phone.
  final theirs = {
    for (final b in budgets)
      if (b.shared) ?b.colour,
  };
  final colours = {
    for (final b in budgets)
      if (b.shared || !theirs.contains(b.colour)) b.id: ?b.colour,
  };
  final used = colours.values.toSet();
  // Those that can keep their place go first, so that one choice does not
  // change the colours of the rest.
  final homeless = <String>[];
  var own = 0;
  for (final b in budgets) {
    final home =
        usualColours[plainId(b.id)] ?? moreColours[own++ % moreColours.length];
    if (colours.containsKey(b.id)) continue;
    if (used.add(home)) {
      colours[b.id] = home;
    } else {
      homeless.add(b.id);
    }
  }
  for (final (i, id) in homeless.indexed) {
    final free = _free(used) ?? moreColours[i % moreColours.length];
    used.add(free);
    colours[id] = free;
  }
  return colours;
}

int? _free(Set<int> used) => moreColours
    .followedBy(usualColours.values)
    .where((c) => !used.contains(c))
    .firstOrNull;

/// The colour that a new category starts with.
int nextColour(Iterable<Budget> budgets) =>
    _free(coloursOf(budgets).values.toSet()) ??
    moreColours[budgets.length % moreColours.length];
