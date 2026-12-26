import 'days.dart';
import 'models.dart';
import 'order_parser.dart';
import 'spend_parser.dart';

RegExp _re(String pattern) =>
    RegExp(pattern, caseSensitive: false, unicode: true);

/// Words for the same thing, also across English and Malay.
const _same = [
  {'petrol', 'minyak', 'fuel', 'bensin', 'gas'},
  {'coffee', 'kopi'},
  {'tea', 'teh'},
  {'toll', 'tol'},
  {'bus', 'bas'},
  {'taxi', 'teksi', 'cab'},
  {'rent', 'sewa'},
  {'milk', 'susu'},
  {'bread', 'roti'},
  {'egg', 'telur'},
  {'chicken', 'ayam'},
  {'fish', 'ikan'},
  {'rice', 'nasi'},
  {'water', 'air'},
  {'movie', 'wayang', 'cinema'},
  {'medicine', 'ubat', 'medication', 'med'},
  {'electric', 'electricity', 'elektrik', 'tnb'},
  {'gift', 'hadiah', 'present'},
  {'book', 'buku'},
  {'shoe', 'kasut'},
  {'cake', 'kek'},
];

String _root(String word) {
  final one = word.length > 3 && word.endsWith('s') && !word.endsWith('ss')
      ? word.substring(0, word.length - 1)
      : word;
  for (final words in _same) {
    if (words.contains(one) || words.contains(word)) return words.first;
  }
  return one;
}

Set<String> _roots(String text) => {
  for (final word in text.toLowerCase().split(_re(r'[^\p{L}\p{N}]+')))
    if (word.isNotEmpty) _root(word),
};

/// "Fix gas bill to 46", but "Fix tyre 50" was paid.
final _changes = _re(
  r'^(?:(?:please|pls|tolong|can you|eh|oh|sorry|oops|alamak|no|nak|i want to)[\s,]+)*'
  r'(?:correct|fix|change|make|edit|update|adjust|set|ubah|tukar(?:kan)?|betulkan)\s+'
  r'(?:the\s.+|.+\s(?:to|jadi|ke|kepada|tu|be)\s.*)\d',
);
final _cue = _re(
  r'\b(?:actually|sebenarnya|sepatutnya|patutnya|should (?:be|have been)|supposed to be|instead|my mistake|(?:change|changed|tukar|ubah)(?: to| ke| jadi))\b|'
  r'\bjadi (?:rm ?)?\d|^(?:silap|salah|wrong)[\s,]*,|\b(?:silap|salah|wrong)$',
);

/// "Coffee tu 8 je"
final _pointed = _re(r'\p{L}+ (?:tu|itu)\s+(?:rm ?)?\d');
final _filler = _re(
  r'\b(?:actually|sebenarnya|sepatutnya|patutnya|should|have|been|supposed|instead|jadi|silap|salah|wrong|mistake|changed?|tukar(?:kan)?|ubah|correct|fix|make|edit|update|adjust|set|betulkan|'
  r'the|my|a|to|ke|kepada|be|is|it|was|were|are|eh|oh|no|sorry|oops|alamak|tu|itu|pun|je|jer|lah|la|only|just|ya|yer|price|fare|harga|cost|amount|jumlah|'
  r'bills?|bil|entry|record|spend|spending|rekod|please|pls|punya|from|dari|today|tadi|hari ni|hari ini|not|bukan|rm|ringgit|for|untuk|one|ones|yang|tolong|can|you|nak)\b',
);
final _amount = _re(
  r'(?<![\w.,])(?:rm\s*)?\d[\d,]*(?:\.\d{1,2})?(?:\s*(?:ringgit|rm)\b)?(?![\w.,]*\d)',
);
final _budgets = _re(r'\b(?:budgets?|bajet|limits?|categor\w+|kategori)\b');
final _asks = _re(
  r'\?$|^(?:should|can|could|may|boleh|if|kalau)\b|\b(?:berapa|how|what|apa|mana|when|bila)\b',
);

const _days = Duration(days: 2);

/// Puts a record right that [said] names in other words than the usual ones:
/// "eggs were actually 8", "fix gas bill to 46" or "grab tu yesterday". Null
/// when it names none of [records], the newest first.
Order? readFix(
  String said,
  Iterable<Entry> records,
  Iterable<Budget> budgets,
  String Function(Entry) nameOf,
  DateTime now,
) {
  if (_budgets.hasMatch(said)) return null;
  final since = now.subtract(_days).millisecondsSinceEpoch;
  final spends = [
    for (final e in records)
      if (e.kind == Kind.spend && e.at >= since) e,
  ];
  if (spends.isEmpty) return null;

  /// The newest record whose name has every word that is left of [text].
  Entry? named(String text) {
    final words = _roots(text.replaceAll(_filler, ' '));
    return words.isEmpty
        ? null
        : spends.where((e) => _roots(nameOf(e)).containsAll(words)).firstOrNull;
  }

  // The amount.
  final amounts = _amount.allMatches(said).toList();
  if (amounts.isNotEmpty) {
    if (_asks.hasMatch(said) ||
        !_changes.hasMatch(said) &&
            !_cue.hasMatch(said) &&
            !_pointed.hasMatch(said)) {
      return null;
    }
    // "From 10 to 12" and "12, not 10"
    final to =
        _re(
          r'\b(?:not|bukan)\s*$',
        ).hasMatch(said.substring(0, amounts.last.start))
        ? amounts.first
        : amounts.last;
    final sen = readAmountOf(to[0]!);
    final name = said.replaceAll(_amount, ' ');
    final entry = named(name);
    if (entry == null || sen == null || sen == 0) return null;
    // "Change food to 500" may well be about the budget.
    final words = _roots(name.replaceAll(_filler, ' '));
    final both = budgets.any(
      (b) => b.names.any((n) {
        final own = _roots(n);
        return own.length == words.length && own.containsAll(words);
      }),
    );
    if (both || sen > entry.sen * 5 || sen * 5 < entry.sen) return null;
    return Order(Do.amount, {Say.items: entry.id, Say.sen: '$sen'});
  }

  // The day.
  final m = _re(
    r'^(.+?)((?:\s+(?:tu|itu|was|is|were|punya|for|untuk|utk|on|to|ke))*)\s+'
    r'((?:bukan |not )?(?:yesterday|semalam|kelmarin|hari ni|hari ini|today|last night|(?:\d|two|three|dua|tiga) (?:days ago|hari (?:lepas|lalu))))'
    r'((?:\s+(?:actually|sebenarnya|please|pls|la|lah|ya|eh|je|punya|instead))*)$',
  ).firstMatch(said);
  if (m == null || _asks.hasMatch(said)) return null;
  final both = _together.firstMatch(m[1]!);
  // "Lunch semalam" alone is news.
  if (both == null &&
      m[2]!.isEmpty &&
      !_cue.hasMatch(said) &&
      !_re('^(?:bukan|not) ').hasMatch(m[3]!)) {
    return null;
  }
  final found = both != null
      ? [
          for (final e in spends)
            if (e.day == spends.first.day) e,
        ].take(both[1] == null ? 20 : 2).toList()
      : [?named(m[1]!)];
  if (found.isEmpty) return null;
  final items = {Say.items: found.map((e) => e.id).join(',')};
  if (_re('^(?:bukan|not) ').hasMatch(m[3]!)) return Order(Do.day, items);
  final day = readDay(
    m[3]!.toLowerCase() == 'kelmarin' ? 'semalam' : m[3]!,
    now,
  );
  if (day == null || found.every((e) => e.day == day)) return null;
  return Order(Do.day, {
    ...items,
    Say.day: day,
    if (found.length > 1) Say.sure: '1',
  });
}

/// "Both" and "all of them"
final _together = _re(
  r'^(?:(both|two|(?:ke)?dua-dua(?:nya)?|dua2)|all|semua)(?: (?:of )?(?:them|those|tu))?$',
);

/// The day that "both yesterday please" names for what was just sent. Null
/// when it is something else.
String? dayOfBoth(String said, DateTime now) {
  final m = _re(
    r'^(?:both|two|(?:ke)?dua-dua(?:nya)?|dua2|all|semua)(?: (?:of )?(?:them|those|tu))?(?: (?:was|were|are|for|untuk|utk|on))* (yesterday|semalam|last night)(?: (?:please|pls|actually|sebenarnya|la|lah|ya))*$',
  ).firstMatch(said.trim());
  return m == null ? null : readDay(m[1]!, now);
}

/// "RM8", "8 ringgit" and "1,200" in sen.
int? readAmountOf(String text) =>
    parseSpend(text.replaceAll(_re(r'\s*(?:ringgit|rm)$'), '')).sen;
