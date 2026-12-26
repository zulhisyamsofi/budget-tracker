import 'days.dart';
import 'models.dart';

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

const _ones = {
  ...{'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6},
  ...{'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11},
  ...{'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15},
  ...{'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19},
  ...{'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60},
  ...{'seventy': 70, 'eighty': 80, 'ninety': 90},
  ...{'satu': 1, 'dua': 2, 'tiga': 3, 'empat': 4, 'lima': 5, 'enam': 6},
  ...{'tujuh': 7, 'lapan': 8, 'sembilan': 9, 'sepuluh': 10, 'sebelas': 11},
  'seratus': 100,
};
const _times = {
  ...{'puluh': 10, 'hundred': 100, 'ratus': 100, 'thousand': 1000},
  'ribu': 1000,
};

/// The number that [words] spell, such as "twenty five" or "dua belas". Null
/// when they are anything else.
int? spelledNumber(Iterable<String> words) {
  if (words.isEmpty) return null;
  var total = 0, part = 0;
  for (final word in words) {
    if (word == 'seribu') {
      if (total + part > 0) return null;
      total = 1000;
    } else if (_ones[word] case final n?) {
      // "Five five" is no number, "twenty five" is.
      if (part % (n < 10 ? 10 : 100) != 0 && n < 100) return null;
      part += n;
    } else if (word == 'belas' && part % 100 > 1 && part % 100 < 10) {
      part += 10;
    } else if (_times[word] case final by? when part > 0) {
      if (by == 1000) {
        total += part * by;
        part = 0;
      } else {
        // "Seratus dua puluh": only the two is times ten.
        final last = by == 10 ? part % 10 : part;
        if (last == 0 || last >= 100) return null;
        part += last * by - last;
      }
    } else {
      return null;
    }
  }
  return total + part;
}

/// [text] with its amounts in digits: "Lunch ten ringgit" is "Lunch RM10". When
/// an amount is [waited] for, "dua belas" alone is one too.
String withDigits(String text, {bool waited = false}) {
  var said = text
      .replaceAllMapped(_re(r'^rm ((?:[a-z]+ ?)+)$'), (m) {
        final n = spelledNumber(m[1]!.trim().toLowerCase().split(' '));
        return n == null ? m[0]! : 'RM$n';
      })
      .replaceAllMapped(
        _re(r'\b(?:a )?(tenner|fiver)\b'),
        (m) => m[1]!.toLowerCase() == 'tenner' ? 'RM10' : 'RM5',
      );
  // "Laptop 1.2k", but not "5k run 30"
  if (_re(r'\d+').allMatches(said.replaceAll('.', '')).length == 1 &&
      !_re(r'\b(?:run|marathon|walk|steps?|race|larian|tv)\b').hasMatch(said)) {
    said = said.replaceFirstMapped(
      _re(r'(?<![\w.,])(rm ?)?(\d+(?:\.\d{1,2})?)k(?=\s|$)'),
      (m) => '${m[1] ?? ''}${(double.parse(m[2]!) * 1000).round()}',
    );
  }
  final words = said.split(RegExp(r'\s+'));
  final low = [for (final w in words) w.toLowerCase().replaceAll('-', ' ')];
  if (waited) {
    final alone = _bare(low.join(' '));
    if (spelledNumber(alone.split(' ')) case final n?) return '$n';
  }
  for (var end = 1; end < words.length; end++) {
    if (!_re(
      r'^(?:ringgit|bucks?|dollars?|hengg?[ei]t|hing+it)[.!,]*$',
    ).hasMatch(low[end])) {
      continue;
    }
    for (var start = 0; start < end; start++) {
      final n = spelledNumber(low.sublist(start, end).join(' ').split(' '));
      if (n == null) continue;
      final a = start > 0 && low[start - 1] == 'a' ? 1 : 0;
      return [
        ...words.take(start - a),
        'RM$n',
        ...words.skip(end + 1),
      ].join(' ');
    }
  }
  // "Sewa seribu dua ratus". One word, as in "lunch for two", is too little,
  // and without "RM" a time such as "at twenty past" stays a time.
  if (!RegExp(r'\d').hasMatch(said)) {
    for (var start = 1; start < words.length; start++) {
      final n = spelledNumber(low.skip(start).join(' ').split(' '));
      if (n != null && (words.length - start > 1 || n >= 1000)) {
        return [...words.take(start), '$n'].join(' ');
      }
    }
  }
  return said;
}

const _dayName =
    '(?:mon|tues|wednes|thurs|fri|satur|sun)day|isnin|selasa|rabu|khamis|jumaat|sabtu|ahad';
const _date =
    r'(?:\d{1,2}(?:st|nd|rd|th|hb)? (?:of )?(?:jan|feb|mar|mac|apr|may|mei|jun|jul|aug|ogo|sep|oct|okt|nov|dec|dis)[a-z]*|'
    r'(?:january|february|march|april|june|july|august|september|october|november|december) \d{1,2}(?:st|nd|rd|th)?)';

/// The day that [text] names for a spend, such as "Lunch 18 on 3 March" or
/// "Dinner 80 last friday", and the rest of it. Null when it names none, or
/// when no amount would be left.
({String text, String day})? withoutDay(String text, DateTime now) {
  for (final pattern in [
    '(?:on |pada )(?:the )?(?:$_date|\\d{1,2}/\\d{1,2}|\\d{1,2}(?:st|nd|rd|th|hb)|(?:hari )?(?:$_dayName)(?: (?:lepas|lalu))?)',
    '(?:last (?:$_dayName)|(?:hari )?(?:$_dayName) (?:lepas|lalu))',
    r'(?:\d{1,2}|two|three|dua|tiga) (?:days ago|hari (?:lepas|lalu))|(?:the )?day before yesterday',
  ]) {
    final m = _re('(?:^|\\s)($pattern)(?=\\s|,|\$)').firstMatch(text);
    if (_cut(text, m, now) case final found?) return found;
  }
  // Without "on" only at an end, for "Black Friday shoes 200" is a name.
  for (final pattern in [
    '^($_date),?\\s',
    '\\s($_date|\\d{1,2}/\\d{1,2})\$',
    '(?<!\\b(?:black|good|every|setiap|tiap|each))\\s((?:hari )?(?:$_dayName))\$',
  ]) {
    if (_cut(text, _re(pattern).firstMatch(text.trim()), now)
        case final found?) {
      return found;
    }
  }
  return null;
}

({String text, String day})? _cut(String text, Match? m, DateTime now) {
  if (m == null) return null;
  final day = readDay(m[1]!, now);
  if (day == null) return null;
  final rest = text
      .trim()
      .replaceFirst(m[1]!, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s,]+|[\s,]+$'), '');
  return RegExp(r'\d').hasMatch(rest) &&
          RegExp(r'\p{L}{2}', unicode: true).hasMatch(rest)
      ? (text: rest, day: day)
      : null;
}

String _bare(String said) => said
    .replaceFirst(_re(r'[.!]+$'), '')
    .replaceFirst(_re(r'(?:\s+(?:ringgit|je|only|la|ya|sahaja))+$'), '')
    .trim();

/// [text] about "her" or about nobody, as a message about [person], who the last
/// loan was with. [toMe] is whether they owe, and [owed] how much in sen. The
/// same text when it is about something else.
String aboutThem(
  String text, {
  required String person,
  required bool toMe,
  required int owed,
}) {
  final said = text.trim().replaceFirst(RegExp(r'[.!]+$'), '');
  // Their name does as well as "she".
  final they =
      '(?:dia|he|she|they|him|her|them|diorang|abang tu|kakak tu|${RegExp.escape(person)})';
  final all = owed % 100 == 0 ? '${owed ~/ 100}' : (owed / 100).toString();
  const money = r'(?:rm\s*)?\d[\d.,]*(?:\s*(?:ringgit|rm|bucks))?';
  const done =
      r'(?:settled?(?: up| it| already| dah)?|langsai(?:kan)?|clear(?:ed)?)';
  const now =
      r'(?: (?:already|dah|now|semua|all|everything|full|in full|hutang))*';
  String back(String sen) =>
      toMe ? '$person paid me back RM$sen' : 'paid back $person RM$sen';

  // "How much does she still owe?", "berapa dia hutang lagi"
  if (_re(
    '^(?:how much (?:does|do) $they (?:still )?owe(?: me)?(?: now| left)?|'
    'berapa (?:lagi )?$they (?:masih )?hutang(?: aku| saya)?(?: lagi)?|'
    '$they (?:still )?(?:owes?|hutang) (?:me |aku |saya )?(?:how much|berapa)(?: lagi)?|'
    'how much (?:do )?i (?:still )?owe $they(?: now)?|berapa (?:lagi )?(?:aku|saya) hutang $they(?: lagi)?|'
    'berapa lagi(?: hutang)?|how much left to pay|how much (?:is |.?s )?(?:still )?(?:outstanding|owing|owed)(?: now)?|(?:outstanding|baki hutang) (?:berapa|how much)(?: lagi)?)\\??\$',
  ).hasMatch(said)) {
    return 'how much does $person owe';
  }
  // With a name it may be a part, so the amount is asked.
  if (_re(
    '^${RegExp.escape(person)} (?:has |just |dah |sudah )*(?:paid (?:me )?back|bayar balik)\$',
  ).hasMatch(said)) {
    return said;
  }
  // Paid in full.
  if (_re(
        '^(?:$they )(?:has |have |just |dah |sudah )*(?:$done|paid (?:me )?back|bayar (?:balik|semua|habis))$now\$',
      ).hasMatch(said) &&
      toMe) {
    return back(all);
  }
  if (_re(
    '^(?:i |i.ve |aku |saya )?(?:just |have )?(?:dah |sudah )(?:$done|bayar (?:balik|semua|habis))$now(?: $they)?\$|'
    '^(?:i |i.ve |aku |saya )(?:just |have |dah )*(?:$done|paid $they back|paid back $they|bayar balik $they)$now\$',
  ).hasMatch(said)) {
    return back(all);
  }
  if (_re(
        '^$they (?:has |just |dah |sudah |baru )*(?:paid|bayar)(?: me| aku)?(?: back)? (?:half|separuh|setengah)(?: dulu)?\$',
      ).hasMatch(said) &&
      toMe) {
    return back((owed / 200).toStringAsFixed(2));
  }
  // How much is asked then.
  if (toMe
      ? _re(r'^(?:dah |sudah )?(?:paid|bayar)$').hasMatch(said)
      : _re(
          r'^(?:i |aku |saya )?(?:just |dah |sudah |baru )*(?:paid|bayar)$',
        ).hasMatch(said)) {
    return toMe ? '$person paid me back' : 'paid back $person';
  }
  if (_re(
        '^$they (?:has |just |dah |sudah |baru )*(?:paid|bayar)(?: me| aku| saya)?\$',
      ).hasMatch(said) &&
      toMe) {
    return '$person paid me back';
  }
  // A part of it.
  if (_re(
        '^$they (?:has |just |dah |sudah |baru )*(?:paid|pay|gave|bayar|bagi|returned|return|pulangkan)(?: me| aku| saya)?(?: back| balik)?(?: hutang)? ($money)(?: (?:back|balik|dulu|first|today|tadi|hari ni|hari ini|just now))*\$',
      ).firstMatch(said)
      case final m? when toMe) {
    return '$person paid me back ${m[1]}';
  }
  if (_re(
        '^(?:i |aku |saya )?(?:just |dah |sudah |baru )*(?:paid|pay|gave|bayar|bagi)(?: back| balik)? $they(?: back| balik)? ($money)(?: (?:back|balik|dulu|first))?\$|'
        '^(?:i |aku |saya )?(?:just |dah |sudah |baru )*(?:paid back|pay back|bayar balik|bayar hutang) ($money)\$',
      ).firstMatch(said)
      case final m? when !toMe) {
    return 'paid back $person ${m[1] ?? m[2]}';
  }
  if (_re('^(?:dah|sudah) bayar(?: balik)? ($money)\$').firstMatch(said)
      case final m?) {
    return toMe ? '$person paid me back ${m[1]}' : 'paid back $person ${m[1]}';
  }
  return text;
}

/// Whether [e] is about a loan.
bool isLoan(Entry e) => const {
  Kind.lend,
  Kind.borrow,
  Kind.paidBack,
  Kind.payBack,
}.contains(e.kind);

/// The lines of a pasted list, without its bullets and numbers. Some fields
/// drop the line breaks, which leaves "Nasi 20Teh 5". Null when it is no list.
List<String>? listLines(String text) {
  var said = text.trim();
  if (!said.contains('\n')) {
    said = said.replaceAllMapped(
      RegExp(
        r'((?:^|\s)(?:[rR][mM]\s?)?\d[\d,]*(?:\.\d{1,2})?)(?=\p{Lu}\p{Ll})(?!Eleven)',
        unicode: true,
      ),
      (m) => '${m[1]}\n',
    );
  }
  final lines = [
    for (final line in said.split(RegExp(r'[\r\n]+')))
      line
          .replaceFirst(RegExp(r'^\s*(?:[-–—•*·▪]+|\d{1,2}[.)])\s+'), '')
          .trim(),
  ]..removeWhere((l) => l.isEmpty);
  return lines.length < 2 ? null : lines;
}

/// Whether [line] is the sum of a list, such as "Total 38".
bool isTotal(String line) =>
    _re(r'^(?:grand |sub ?)?(?:total|jumlah|sum)\b').hasMatch(line);

/// Whether [line] stands above a list, such as "Groceries:".
bool isHeading(String line) =>
    !RegExp(r'\d').hasMatch(line) &&
    (line.endsWith(':') ||
        _re(
          r'^(?:(?:belanja|spend(?:ing)?s?|spent|expenses?|beli|bought|shopping|senarai|list|my|today|tadi|hari (?:ni|ini)|semalam|yesterday|i|aku|saya|dah|just|barang|dapur|for|untuk|on)(?:\s+|$))+$',
        ).hasMatch(line));

/// The day in a heading such as "Belanja semalam".
String? headingDay(String line) =>
    _re(r'\b(?:yesterday|semalam)\b').firstMatch(line)?[0];
