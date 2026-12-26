import 'language.dart';
import 'models.dart';

const months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String dayName(String day, DateTime today) {
  final date = parseDay(day);
  if (day == dayKey(today)) return tr('Today');
  if (day == dayKey(DateTime(today.year, today.month, today.day - 1))) {
    return tr('Yesterday');
  }
  return '${date.day} ${tr(months[date.month - 1])}'
      '${date.year == today.year ? '' : ' ${date.year}'}';
}

/// Such as "1:58 PM".
String clockTime(DateTime at) {
  final hour = (at.hour + 11) % 12 + 1;
  final minute = '${at.minute}'.padLeft(2, '0');
  return '$hour:$minute ${tr(at.hour < 12 ? 'AM' : 'PM')}';
}

/// Such as "today, 1:58 PM", to go inside a sentence.
String momentName(DateTime at, DateTime now) {
  final day = dayName(dayKey(at), now);
  final named = day == tr('Today') || day == tr('Yesterday')
      ? day.toLowerCase()
      : day;
  return '$named, ${clockTime(at)}';
}

/// When something was written, on this phone's clock, from its milliseconds.
/// Null when that isn't known: a record from another app that only had a date
/// is saved at midnight, and one from outside can hold any number.
DateTime? writtenAt(int at) {
  if (at <= 0 || at >= 7258118400000) return null;
  final time = DateTime.fromMillisecondsSinceEpoch(at);
  return time.hour == 0 && time.minute == 0 && time.second == 0 ? null : time;
}

/// What a message under [day] says about when it was written: its time, or the
/// whole moment in [added] when that was on another day.
({String? time, String? added}) stampOf(int at, String day, DateTime now) =>
    switch (writtenAt(at)) {
      null => (time: null, added: null),
      final w when dayKey(w) == day => (time: clockTime(w), added: null),
      final w => (
        time: null,
        added: tr('Added {moment}', {'moment': momentName(w, now)}),
      ),
    };

const _weekdays = [
  ['monday', 'mon', 'isnin'],
  ['tuesday', 'tue', 'tues', 'selasa'],
  ['wednesday', 'wed', 'rabu'],
  ['thursday', 'thu', 'thur', 'thurs', 'khamis'],
  ['friday', 'fri', 'jumaat'],
  ['saturday', 'sat', 'sabtu'],
  ['sunday', 'sun', 'ahad'],
];
const _short = [
  ['jan', 'januari'],
  ['feb', 'februari'],
  ['mar', 'mac'],
  ['apr'],
  ['mei'],
  ['jun'],
  ['jul', 'julai'],
  ['aug', 'ogos'],
  ['sep', 'sept'],
  ['oct', 'okt', 'oktober'],
  ['nov'],
  ['dec', 'dis', 'disember'],
];

/// Which month [word] is, from 1, in English or Malay.
int? monthNumber(String word) {
  final low = word.toLowerCase();
  for (var i = 0; i < 12; i++) {
    if (months[i].toLowerCase() == low || _short[i].contains(low)) return i + 1;
  }
  return null;
}

/// Reads a day that was, such as "yesterday", "2 days ago", "last friday",
/// "23 dec" or "23/12". Null when [text] is anything else, or still to come.
String? readDay(String text, DateTime now) {
  final said = text
      .toLowerCase()
      .trim()
      .replaceFirst(RegExp(r'^(?:on|the|pada|hb)\s+(?:the\s+)?'), '')
      // "22 Dec 2026", when that is the last one there was
      .replaceFirst(
        RegExp(
          '(?<=^\\d{1,2}(?:st|nd|rd|th|hb)? [a-z]+),? '
          '(?:${now.year}|${now.year % 100})\$',
        ),
        '',
      );
  String back(int days) =>
      dayKey(DateTime(now.year, now.month, now.day - days));
  if (RegExp(r'^(?:today|hari (?:ini|ni))$').hasMatch(said)) return back(0);
  if (RegExp(
    r'^(?:yesterday|last night|semalam|malam (?:semalam|tadi))$',
  ).hasMatch(said)) {
    return back(1);
  }
  if (RegExp(r'^(?:the )?day before yesterday$').hasMatch(said)) return back(2);
  if (RegExp(
        r'^(\d{1,2}|two|three|dua|tiga) (?:days ago|hari (?:lepas|lalu))$',
      ).firstMatch(said)
      case final m?) {
    final days =
        const {'two': 2, 'dua': 2, 'three': 3, 'tiga': 3}[m[1]] ??
        int.parse(m[1]!);
    return back(days);
  }
  final week = said
      .replaceFirst(RegExp(r'^(?:last|hari)\s+'), '')
      .replaceFirst(RegExp(r'\s+(?:lepas|lalu|last week)$'), '');
  for (final (i, names) in _weekdays.indexed) {
    if (!names.contains(week)) continue;
    final days = (now.weekday - 1 - i) % 7;
    // "Friday" on a Friday is the last one, or they would say "today".
    return back(days == 0 ? 7 : days);
  }
  int? day, month;
  if (RegExp(
        r'^(\d{1,2})(?:st|nd|rd|th|hb)? (?:of )?([a-z]+)$',
      ).firstMatch(said)
      case final m?) {
    (day, month) = (int.parse(m[1]!), monthNumber(m[2]!));
    if (month == null) return null;
  } else if (RegExp(r'^([a-z]+) (\d{1,2})(?:st|nd|rd|th|hb)?$').firstMatch(said)
      case final m?) {
    (day, month) = (int.parse(m[2]!), monthNumber(m[1]!));
    if (month == null) return null;
  } else if (RegExp(r'^(\d{1,2})[/-](\d{1,2})$').firstMatch(said)
      case final m?) {
    (day, month) = (int.parse(m[1]!), int.parse(m[2]!));
  } else if (RegExp(r'^(\d{1,2})(?:st|nd|rd|th|hb)$').firstMatch(said)
      case final m?) {
    day = int.parse(m[1]!);
  }
  if (day == null) return null;
  // The last time there was such a day.
  final at = DateTime(
    now.year,
    month ?? (day > now.day ? now.month - 1 : now.month),
    day,
  );
  if (at.day != day || month != null && at.month != month) return null;
  return dayKey(at.isAfter(now) ? DateTime(at.year - 1, at.month, day) : at);
}
