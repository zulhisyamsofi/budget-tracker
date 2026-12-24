import 'book.dart';
import 'models.dart';
import 'money.dart';

/// What was spent, looked back on.
extension History on Book {
  /// The first month with a spend, as yyyy-mm.
  String? get firstMonth => entries
      .where((e) => e.kind == Kind.spend)
      .firstOrNull
      ?.day
      .substring(0, 7);

  /// Every spend that has all the words of [text] in its name or category, or
  /// as its amount. Newest first.
  List<Entry> find(String text) {
    final words = text.toLowerCase().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) return const [];
    return [
      for (final e in entries.reversed)
        if (e.kind == Kind.spend)
          if ([e.label, ...?budget(e.budget)?.names].join(' ').toLowerCase()
              case final name)
            if (words.every((w) => name.contains(w) || parseSen(w) == e.sen)) e,
    ];
  }
}

/// [spends] put together by day, in the order given.
List<({String day, List<Entry> spends, int sen})> byDay(
  Iterable<Entry> spends,
) {
  final days = <String, List<Entry>>{};
  for (final e in spends) {
    (days[e.day] ??= []).add(e);
  }
  return [
    for (final MapEntry(:key, :value) in days.entries)
      (day: key, spends: value, sen: value.fold(0, (sum, e) => sum + e.sen)),
  ];
}
