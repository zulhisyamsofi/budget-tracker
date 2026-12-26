import 'book.dart';
import 'controller.dart';
import 'models.dart';

/// Where the app reacts to a message with an emoji, like a friend would: when
/// a spend is a shock, and when one of its questions is answered with a tap.
/// Everything else gets words only.

/// What the app feels about [entry], or null for a spend like any other.
/// Worked out from the records, like the replies.
String? shockAt(Book book, Budget budget, Entry entry) {
  if (entry.kind != Kind.spend) return null;
  final earlier = book.spendsBefore(entry).toList();
  if (budget.monthly > 0) {
    final month = entry.day.substring(0, 7);
    final spent = [
      for (final e in earlier)
        if (e.day.startsWith(month)) e.sen,
    ];
    final before = budget.monthly - spent.fold(0, (sum, sen) => sum + sen);
    // The one that crosses the line, and the next. After that it is no news.
    if (before >= 0 && before < entry.sen) return '😱';
    if (before < 0) return before + spent.last >= 0 ? '💀' : null;
  }
  // More than twice as much as ever before. Bills differ by nature.
  if (budget.id == billsBudget || entry.sen < 5000 || earlier.length < 5) {
    return null;
  }
  final most = earlier.fold(0, (most, e) => e.sen > most ? e.sen : most);
  return entry.sen > most * 2 ? '😮' : null;
}

/// For an answer. Always the same one for the same [id].
String okay(String id) => id.codeUnits.last.isEven ? '👍' : '👌';

extension Agreed on Controller {
  static const _kept = 100;

  /// Records that a tap on one of the app's choices made or moved.
  Set<String> get agreed => (settings['agreed'] ?? '').split(',').toSet();

  /// Does [act], a tap on one of the choices in the talk, and remembers the
  /// record it made, or [entry] that it changed.
  T agree<T>(T Function() act, {Entry? entry}) {
    Set<String> ids() => {
      for (final e in personal.entries) e.id,
      if (shared)
        for (final e in book.entries) e.id,
    };
    final before = ids();
    final done = act();
    final made = entry == null ? ids().difference(before) : {entry.id};
    if (made.isNotEmpty) {
      final all = {...agreed.where((id) => id.isNotEmpty), ...made};
      set(
        'agreed',
        all.skip(all.length > _kept ? all.length - _kept : 0).join(','),
      );
    }
    return done;
  }
}
