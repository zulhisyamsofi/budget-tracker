import 'models.dart';
import 'money_parser.dart';
import 'spend_parser.dart';

/// "Wrong category" or "Ayam gepuk should be eating out", said about a spend.
class Correction {
  const Correction(this.spend, {this.budget, this.tried});
  final Entry spend;

  /// Where it goes instead. Null when they didn't say, so the chat asks.
  final String? budget;

  /// A category they named that isn't there.
  final String? tried;
}

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

final _opening = _re(
  r"^(?:(?:no|nope|hey|eh|oh|oops|sorry|alamak|actually|please|i think|tak|"
  r"tolong|rasanya|sebenarnya|it['’]?s|it is|this is|that['’]?s|that is|this|"
  r'that|it|is|was|ni|tu|ini|itu|the|in|under|dalam)(?:[\s,]+|$))+',
);

const _in = r'(?:(?:in|into|to|under|for|as|ke|kepada|dalam|jadi|untuk)\s+)*';

/// Words that say that it goes somewhere, without a category it is no
/// correction: "it should be fine".
final _should = _re(
  "(?:^|\\s)(?:should(?:['’]ve| have)? (?:be|been|go)|belongs?|"
  '(?:se)?patut(?:nya)?(?: masuk| jadi)?|(?:se)?harusnya(?: masuk)?)\\s+$_in(.+)\$',
);
final _change = _re(
  r'(?:^|\s)(?:change|move|put|switch|tukar(?:kan)?|ubah|pindah(?:kan)?|masuk(?:kan)?|letak(?:kan)?)\s+'
  '(?:(?:it|this|that|ni|tu|the)\\s+)*(?:(?:category|kategori)\\s+)?'
  '(?:in|into|to|under|ke|kepada|dalam|jadi)\\s+(.+)\$',
);
final _not = _re(r"^(.*?)(?:^|\s)(?:not|isn['’]?t|bukan)\s+(.+)$");
final _instead = _re(
  r"\s*[,;]\s*|\s+(?:but|it['’]?s|tapi|should be|patutnya|sepatutnya)\s+",
);

/// The whole message, such as "wrong category" or "salah lah".
final _wrong = _re(
  r"^(?:(?:wrong|incorrect|not right|not correct|salah|silap)(?:\s+(?:one|la|lah|tu|ni))?|"
  r'.*\b(?:wrong|incorrect|not the right|not right|mistaken|salah|silap|change|switch|edit|fix|correct|'
  r'different|another|tukar|ubah|betulkan|lain)\b.*\b(?:category|kategori)\b.*|'
  r'.*\b(?:category|kategori)\b.*\b(?:wrong|incorrect|not right|not correct|salah|silap|tak betul|bukan)\b.*|'
  r'.*\b(?:wrong|salah|silap)\s+(?:budget|bajet)\b.*)$',
);

/// Reads a message that says a spend went to the wrong category. [spends] are
/// the ones that can be changed, the newest first.
Correction? readCorrection(
  String text,
  List<Entry> spends,
  Iterable<Budget> budgets,
  Iterable<Wallet> wallets,
) {
  if (spends.isEmpty) return null;
  var said = text
      .toLowerCase()
      .replaceAll(RegExp(r'[.!?]+(?=\s|$)'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  said = said.replaceFirst(_opening, '');

  // "Ayam gepuk should be …", or "wrong category for ayam gepuk".
  Entry? named;
  for (final e in spends) {
    final label = RegExp.escape(e.label.toLowerCase().trim());
    if (label.isEmpty) continue;
    final found = _re(
      '^$label(?=\\s)|\\s(?:for|of|on|untuk)\\s+(?:the\\s+)?$label\$',
    );
    if (!found.hasMatch(said)) continue;
    named = e;
    said = said.replaceFirst(found, '').trim().replaceFirst(_opening, '');
    break;
  }
  final spend = named ?? spends.first;
  String? budgetIn(String part) =>
      parseBudget(part.replaceFirst(_opening, ''), budgets);
  Correction to(Entry spend, String? budget, {String? tried}) => Correction(
    spend,
    budget: budget == spend.budget ? null : budget,
    tried: tried,
  );

  if (_not.firstMatch(said) case final m?) {
    final [wrong, ...rest] = m[2]!.split(_instead);
    final from = budgetIn(wrong);
    // Without a name it is about the newest spend that went there.
    final there = from == null
        ? null
        : named ?? spends.take(5).where((e) => e.budget == from).firstOrNull;
    if (there != null && there.budget == from) {
      final other = rest.isNotEmpty
          ? rest.join(' ')
          : m[1]!.replaceFirst(_re(r'^should (?:be|go)\s+'), '');
      return to(there, budgetIn(other));
    }
  }
  if (_should.firstMatch(said) case final m?) {
    if (budgetIn(m[1]!) case final budget?) return to(spend, budget);
  }
  if (_change.firstMatch(said) case final m?) {
    final other = m[1]!;
    if (budgetIn(other) case final budget?) return to(spend, budget);
    if (namedWallet(other, wallets) == null && other.split(' ').length < 4) {
      return to(spend, null, tried: other);
    }
  }
  // "It's eating out" counts with the category's own name only.
  if (named != null || said != text.toLowerCase().trim()) {
    for (final b in budgets) {
      if (b.names.any((n) => n.toLowerCase() == said) && b.id != spend.budget) {
        return to(spend, b.id);
      }
    }
  }
  if (_re(r'^(?:add|create|new|tambah|buat)\b').hasMatch(said)) return null;
  return _wrong.hasMatch(said) ? Correction(spend) : null;
}
