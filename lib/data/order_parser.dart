import 'dart:math';

import 'book.dart';
import 'correction.dart';
import 'days.dart';
import 'casual.dart';
import 'fixes.dart';
import 'guide.dart';
import 'models.dart';
import 'money_parser.dart';
import 'small_talk.dart';
import 'spend_parser.dart';

/// What someone can ask for in the chat, next to writing down money.
enum Do {
  undo,
  redo,
  remove,
  amount,
  rename,
  day,
  wallet,
  category,

  /// "Edit it", without saying what is wrong.
  fix,
  again,
  newCategory,
  renameCategory,
  removeCategory,
  setBudget,
  newWallet,
  newJar,
  pour,
  left,
  afford,
  spent,
  wallets,
  owed,
  bills,
  saved,
  earned,
  help,

  /// A question about the app, see [Say.guide].
  guide,

  /// A question that nobody here knows the answer to.
  unsure,
  hello,

  /// Small talk, see [Say.talk].
  talk,
  thanks,
  fine,

  /// "Delete everything": never from a message.
  wipe,

  /// Something that has its own page, see [Say.page].
  page,
}

/// The names of what is known about an [Order]. They are saved.
abstract final class Say {
  static const name = 'name';
  static const sen = 'sen';

  /// Ids: of a budget, of records with commas between them, of a wallet and of
  /// a jar.
  static const budget = 'budget';
  static const items = 'items';
  static const wallet = 'wallet';
  static const jar = 'jar';

  /// A name that fits nothing here, as it was typed.
  static const unknown = 'unknown';
  static const day = 'day';

  /// The first and last day of a question about spends.
  static const from = 'from';
  static const until = 'until';

  /// Set for "raise it by 100", with [sen] what comes on top.
  static const more = 'more';
  static const person = 'person';

  /// "Who do I owe?" rather than "who owes me?".
  static const mine = 'mine';

  /// Money out of a jar.
  static const out = 'out';
  static const page = 'page';

  /// The name of a [Guide].
  static const guide = 'guide';

  /// The name of a [Talk].
  static const talk = 'talk';

  /// Asks for the biggest: a [budget], or one spend.
  static const most = 'most';

  /// Not asked for in so many words, so it is offered first.
  static const offer = 'offer';

  /// Asks which budgets are used up.
  static const over = 'over';

  /// Asks what is left for each day.
  static const daily = 'daily';

  /// The person said yes.
  static const sure = 'sure';

  /// They don't want to give what was asked for.
  static const skip = 'skip';

  /// Looks for records from before this moment, in milliseconds.
  static const before = 'before';
}

/// A request that was read from a message.
class Order {
  const Order(this.what, [this.facts = const {}]);
  final Do what;
  final Map<String, String> facts;
  String? operator [](String fact) => facts[fact];
  int? get sen => int.tryParse(facts[Say.sen] ?? '');
  Order plus(Map<String, String> more) => Order(what, {...facts, ...more});
}

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);
String _tidy(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

const _money = r'(?:rm\s*)?\d[\d.,]*k?(?:\s*(?:rm|ringgit|myr|bucks))?';
const _monthly =
    r'(?:\s*(?:(?:a|per|each|every|/)\s*month|monthly|sebulan|setiap bulan))?';

int? _sen(String? said) => said == null
    ? null
    : readAmount(_tidy(said.replaceAll(_re(r'\s*(?:ringgit|myr|bucks)$'), '')));

final _hasMoney = _re('(?:^|\\s)$_money(?=\\s|\$)');

final _manners = _re(
  r"^(?:please|pls|plz|kindly|can you(?! do)|could you|can u|will you|help me(?: to)?|"
  r"i want to|i wanna|i want|i would like to|i'd like to|i need to|i need|let's|lets|"
  r'tolong(?=\s)|boleh tolong|boleh kau|jom|saya nak|aku nak|nak|hey|hmm+|just|'
  r'now|and|then|bot|bro)[\s,]+',
);

/// Said when something was wrong, so what follows is about the last record.
final _oops = _re(
  r'^(?:actually|oops|ops|alamak|sorry|oh no|oh wait|oh|eh|wait|no|nope|i mean|'
  r'i meant|maksud (?:saya|aku)|sebenarnya|silap)[\s,]+',
);
final _ending = _re(
  r'[\s,]+(?:please|pls|plz|la|lah|je|ya|yer|eh|tau|bro|thanks|thank you|tq|for me|instead)$',
);

const _delete =
    r'(?:undo+|udno|unod|undu|cancel|delete|remove|erase|scrap|reverse|revert|discard|'
    r'batalkan|batal|padam(?:kan)?|buang(?:kan)?|hapus(?:kan)?)';
const _make =
    r'(?:create|add|make|start|new|open|set ?up|buat(?:kan)?|tambah(?:kan)?|cipta)';
const _category = r'(?:categor(?:y|ies)|catagory|cateogry|categry|kategori)';
const _budget = r'(?:budget|bajet|budjet)';

/// Only points at the last message, and says nothing about which one.
const _last =
    r"(?:that|it|this|these|those|them|the|my|last|latest|newest|recent|previous|one|ones|both|all|all of|two|dua-dua|dua2|kedua-dua(?:nya)?|semua tu|"
    r"spend|spends|spending|spendings|expense|expenses|record|entry|transaction|message|"
    r"chat|action|thing|just now|back|balik|semula|tu|itu|ni|ini|yang|tadi|terakhir|"
    r"terbaru|sebelum|belanja|perbelanjaan|rekod|mesej|please|"
    r"what i (?:just )?(?:did|said|added|sent|wrote)|i (?:just )?(?:added|sent|made|did|wrote))";

final _undo = _re('^$_delete(?:\\s+$_last)*\$');
final _undoOther = _re(
  r"^(?:(?:take|tarik) (?:it|that|this|tu)?\s*(?:back|balik)|tarik balik|go back|"
  r"tak jadi(?: beli)?|x jadi(?: beli)?|never ?mind|nvm|forget (?:it|that|about it)|"
  r"ignore (?:it|that|this)|lupakan(?: je)?|(?:that was |it was )?(?:a |my )?mistake|"
  r"by mistake|don'?t (?:add|count|save|record) (?:it|that|this)|"
  r"i did(?:n'?t| not) (?:buy|spend|pay for) (?:it|that|this)|jangan (?:tambah|simpan|rekod)(?: tu)?)$",
);
final _redo = _re(
  r'^(?:redo(?: (?:it|that))?|(?:bring|put|add|get) (?:it|that|them) back(?: in)?|'
  r'restore(?: (?:it|that))?|undo the undo|pulihkan(?: balik)?|'
  r'(?:letak|masukkan|bawa|tambah) (?:tu )?(?:balik|semula)|kembalikan(?: tu)?)$',
);
final _wipe = _re(
  '^(?:$_delete|clear|reset)\\s+(?:all|everything|every|semua|the app|app)\\b.*\$|'
  r'^(?:start over|reset|clear chat|mula semula)$',
);
final _again = _re(
  r'^(?:again|same(?: thing)?(?: again)?|one more(?: time)?|another one|'
  r'repeat(?: (?:it|that|last|the last one))?|(?:add|record) (?:it|that) again|'
  r'lagi satu|lagi sekali|sekali lagi|sama(?: macam tadi| lagi)?)$',
);

/// What the last record is called in a sentence about it.
const _it =
    r"(?:it|that|this|that one|this one|the last one|the (?:amount|price|total)|amount|price|"
    r'harga(?:nya)?|jumlah(?:nya)?|tu|itu|ni|ini|yang tadi)';
const _change =
    r'(?:change|make|set|edit|update|correct|fix|put|tukar(?:kan)?|ubah|betulkan|jadikan)';
const _is =
    r"(?:'s|s|is|was|be|should be|should have been|should've been|should be only|"
    r'supposed to be|patut(?:nya)?|sepatutnya|sebenarnya|jadi)';

/// "What else can I ask?"
final _topics = _re(
  r'^(?:(?:show|see|open|tunjuk|buka) (?:me )?)?(?:(?:the|all|all the|semua) )?(?:faqs?|q ?(?:&|and|n) ?a|questions?(?: and answers?)?|soalan(?: dan jawapan)?)$|'
  r'^(?:what|which) (?:else |other |questions? |kinds? of questions? )*(?:can|could|should|do) (?:i|we|you) (?:ask|answer)\b.*$|'
  r'^(?:where (?:is|are) (?:the |your )?(?:faqs?|questions?))$|'
  r'^(?:(?:aku|saya|kita) )?(?:boleh|nak) tanya apa\b.*$|^apa (?:yang |lagi |lagi yang )?(?:(?:aku|saya|kita) )?boleh (?:(?:aku|saya|kita) )?(?:di)?tanya\b.*$',
);
final _help = _re(
  // How to change a category is a correction.
  r'^(?!.*\b(?:category|kategori)\b)(?:help(?: me)?|tolong|what (?:else )?can (?:you|i|u) (?:do|say|type|ask|write|track|log|record|help)\b.*|'
  r'what (?:you|i) can (?:do|say|ask)|tolong (?:aku|saya)|'
  r'what (?:do|does|can|are) (?:you|this|it|the app|this app) (?:able to )?(?:do|help)(?: with| for me)?|'
  r'how|commands?|menu|'
  r'apa (?:yang )?(?:(?:kau|awak|you|u|aku|saya|anda) )?boleh .*|'
  r'(?:(?:kau|awak|you|u) )?boleh buat apa.*|macam ?mana|camne)$',
);
final _hello = _re(
  r'^(?:hi+|hey+|hello+|helo+|hye|yo|gm|salam sejahtera|e+h+|we+h+|we+i+|bro|boss|salam|assalamualaikum|hai+|'
  r'greetings|wassalam|(?:we+h+ |we+i+ |hai |hi )?(?:long time no see|lama (?:tak|x|dah tak) (?:jumpa|nampak))|sup(?= \D)|(?:g(?:oo|u)?d )?(?:morni+ng+|mornin|afternoon|evening)|(?:selamat )?(?:pagi|tengah ?hari|petang)|malam)'
  r'(?:\s+(?:there|everyone|guys|geng|korang|kawan(?:-kawan)?|sis|kak|abang|bang|dear|sayang|wbt|w\.?b\.?t|to you|all|semua|bro|bot|again|awak|kau|budget buddy|buddy|app|mate|boss|bossku|friend|pal|calculator|admin|tuan|puan))*(?:\s+ready\b\D*)?$',
);
final _thanks = _re(
  r'^(?:thanks?(?: you| u)?|thx|tq+|tqvm|tqsm|ty|t(?:e?ri|ri)ma ?kasih|makasih|mekasih|arigato|arigatou|kamsahamnida|gomawo|xie xie|nandri|appreciate it|tysm|tyvm|cheers(?= (?:that|for|mate|so much)))(?:\s+\D{1,24})?$',
);
final _fine = _re(
  r'^(?:ok(?:ay|ey)?|k|nice|cool|great|good|noted|got it|best(?:nya)?|wow|yay|alright|'
  r'perfect|awesome|okidoki|okey ?dokey|yes|yup|no|nope|sorry|well done|bagus|mantap|terbaik|power|(?:ha){2,}h?|lol)'
  r'(?: (?:one|la|lah|thanks|job))?$',
);
final _asks = _re(
  r"^(?:will|how|what|what's|whats|where|who|who's|which|when|do|did|does|am|is|are|have|any|"
  r'show|tell|check|list|see|view|berapa|brp|apa|siapa|mana|ada|tunjuk(?:kan)?|senarai(?:kan)?|semak|'
  r'balance|baki|total|jumlah|remaining|dah berapa)\b',
);
final _pages = {
  'wallets': _re(
    '^(?:$_delete|rename|edit|change|tukar nama|ubah)\\s+(?:the |my |this )*'
    r'(?:wallet|dompet|bank account|account|akaun)\b(?!.*\b(?:to|from|ke)\b).*$',
  ),
  'savings': _re(
    '^(?:$_delete|rename|edit|tukar nama|ubah)\\s+(?:the |my |this )*'
    r'(?:.+\s)?(?:jar|savings?(?: goal| jar)?|goal|tabung)(?:\s.+)?$',
  ),
};

/// Short words for the usual categories. Only these and the names of the
/// categories choose which one a budget is for: "hotel" is no budget.
const _short = {
  'eating': 'food makan makanan eat eating restaurant',
  'groceries': 'grocery groceries barang dapur market',
  'transport': 'car petrol minyak travel kereta transportation',
  billsBudget: 'bill bil utilities utility',
  'fun': 'entertainment hiburan leisure',
  'health': 'medical kesihatan',
};

String _plain(String s) => _tidy(
  s
      .toLowerCase()
      .replaceAll(RegExp(r'[“”"‘’]'), '')
      .replaceAll(
        _re('^(?:the|my|our|a|an)\\s+|\\s+(?:$_category|$_budget)\$'),
        '',
      ),
);

bool _kindOfSpend(String said, Iterable<Budget> budgets) {
  final read = parseSpend(said, budgets: budgets);
  return read.budget != null || read.suggest != null;
}

/// The category that [said] names, and nothing more than names.
Budget? namedBudget(String said, Iterable<Budget> budgets) {
  final name = _plain(said);
  if (name.isEmpty) return null;
  Budget? only(Iterable<Budget> found) =>
      found.length == 1 ? found.single : null;
  Set<String> words(Budget b) => {
    for (final n in b.names) ..._plain(n).split(' ').where((w) => w.length > 3),
  };
  return budgets
          .where((b) => b.names.any((n) => _plain(n) == name))
          .firstOrNull ??
      budgets
          .where(
            (b) => _short[plainId(b.id)]?.split(' ').contains(name) ?? false,
          )
          .firstOrNull ??
      only(budgets.where((b) => words(b).contains(name)));
}

/// What someone calls a new thing, out of "called “Cat food”".
String _title(String said) {
  final name = _tidy(
    said
        .replaceAll(RegExp(r'[“”"]'), '')
        .trim()
        .replaceFirst(
          _re(
            r'^(?:(?:called|named|name|for|as|bernama|nama(?:nya)?|untuk)\b|[:\-])\s*',
          ),
          '',
        ),
  );
  return titled(name);
}

/// [name] as a new thing is called, and no longer than a field would take.
String titled(String name) {
  if (name.isEmpty) return '';
  final short = String.fromCharCodes(name.runes.take(60)).trim();
  return short[0].toUpperCase() + short.substring(1);
}

({String name, int? sen, bool worded}) _nameAndSen(String tail) {
  final m = _re(
    '^(.*?)(?:^|\\s+)((?:with|at|of|to|dengan|sebanyak|target)(?: rm)?\\s+)?($_money)'
    '$_monthly(?:\\s+$_budget)?\$',
  ).firstMatch(tail.trim());
  final sen = _sen(m?[3]);
  return sen == null
      ? (name: _title(tail), sen: null, worded: false)
      : (name: _title(m![1]!), sen: sen, worded: m[2] != null);
}

Set<String> _words(String s) => {
  for (final w in s.toLowerCase().split(
    RegExp(r'[^\p{L}\p{N}]+', unicode: true),
  ))
    if (w.isNotEmpty) w,
};

/// The records that [said] names, the newest day that has any. Empty when none
/// fits.
List<Entry> _records(
  String said,
  List<Entry> records,
  String Function(Entry) nameOf,
  DateTime now,
) {
  var rest = ' ${said.toLowerCase()} ';
  String? day;
  for (final words in [
    r'(?:from |on |yang |hari )?(?:yesterday|semalam|today|hari ni|hari ini)',
    r"(?:from|on|pada)\s+[^\s]+(?:\s+[^\s]+)?",
  ]) {
    final m = _re('\\s($words)(?=\\s)').firstMatch(rest);
    if (m == null) continue;
    day = readDay(m[1]!.replaceFirst(_re(r'^(?:from|yang)\s+'), ''), now);
    if (day == null) continue;
    rest = rest.replaceRange(m.start, m.end, ' ');
    break;
  }
  int? sen;
  rest = rest.replaceFirst(_re(r'\s(?:ones?|tu|only|je|sahaja|saja)\s*$'), ' ');
  if (_re('^(.*?)\\s($_money)\$').firstMatch(rest.trimRight()) case final m?
      when _sen(m[2]) != null) {
    sen = _sen(m[2]);
    rest = m[1]!;
  }
  rest = _tidy(
    rest.replaceAll(
      _re(
        r'\b(?:the|my|last|latest|that|this|spend|spending|expense|record|entry|for|from|'
        r"yang|tu|tadi|rekod|belanja|terakhir|untuk|one|debt|loan|hutang)\b|'s\b",
      ),
      ' ',
    ),
  );
  if (rest.isEmpty && sen == null && day == null) return const [];
  final words = _words(rest);
  if (rest.isNotEmpty && words.isEmpty) return const [];
  bool fits(Entry e, bool Function(String) name) =>
      name(nameOf(e).toLowerCase()) &&
      (sen == null || e.sen == sen) &&
      (day == null || e.day == day);
  for (final name in <bool Function(String)>[
    (n) => _tidy(n) == rest,
    (n) => _words(n).containsAll(words),
  ]) {
    final found = records.where((e) => fits(e, name)).toList();
    if (found.isEmpty) continue;
    return [
      for (final e in found)
        if (e.day == found.first.day) e,
    ];
  }
  return const [];
}

/// Reads a request such as "undo that", "delete lunch", "new category Pets" or
/// "how much is left for food?", in English or Malay, also with typos and in
/// short forms, and small talk. Null when it is none, so that it is read as
/// money.
///
/// [records] are the person's own that can be changed, the newest first, and
/// [nameOf] is what each is called in the talk. While the chat [waits] for an
/// answer, short words are left for that.
Order? readOrder(
  String text,
  Book book,
  Book personal, {
  required List<Entry> records,
  required String Function(Entry) nameOf,
  required DateTime now,
  bool waits = false,
}) {
  final said = _tidy(
    text
        .replaceAll(RegExp('[’‘`]'), "'")
        .replaceAll(RegExp(r'[.!]+(?=\s|$)'), ''),
  );
  // Only dots
  if (said.isEmpty) {
    return waits || text.trim().isEmpty ? null : _talk(Talk.thinking);
  }
  if (soundsHurt(said)) return _talk(Talk.hurt);
  Order? read(String text) => _read(
    text,
    book,
    personal,
    records: records,
    nameOf: nameOf,
    now: now,
    waits: waits,
  );
  // What was understood for sure, so that no other reading is needed.
  bool sure(Order? o) =>
      o != null &&
      o.what != Do.unsure &&
      (o[Say.unknown] == null || o.what == Do.pour);

  final plain = plainly(said);
  for (final text in [said, ?plain]) {
    if (!waits && readTalk(text) == Talk.price) return _talk(Talk.price);
  }
  for (final text in [said, ?plain]) {
    final loose = _readLoose(text, now);
    if (loose != null &&
        (loose.what == Do.help ||
            loose[Say.most] == Say.before ||
            loose.what == Do.newJar && loose.sen == null ||
            (loose[Say.over] ?? loose[Say.daily] ?? loose[Say.guide]) !=
                null)) {
      return loose;
    }
  }
  if (someoneElsePaid(said)) return _talk(Talk.treated);
  // "Lunch 12 was not a spend"
  if (!waits &&
      _re(
        r"\d.* (?:(?:is|was|its|it's|that's|tu|ni) )?(?:not|isn.?t|wasn.?t|bukan) (?:a |an )?(?:spend(?:ing)?|expense|belanja|perbelanjaan)[.!]*$",
      ).hasMatch(said)) {
    final sen = parseSpend(said, budgets: const []).sen;
    final same = records.where((e) => e.kind == Kind.spend && e.sen == sen);
    return same.isEmpty
        ? _talk(Talk.noMoney)
        : Order(Do.remove, {Say.items: same.first.id});
  }
  // "Batal yang terakhir", after several in one message
  if (!waits &&
      _re(
        '^(?!undo)$_delete (?:the |yang |my )*(?:last|latest|paling akhir|terakhir|akhir|belakang)(?: (?:one|item|entry|spend|record|tu|sekali|je))*\$',
      ).hasMatch(said) &&
      records.length > 1 &&
      (records[0].at - records[1].at).abs() < 500) {
    return Order(Do.remove, {Say.items: records.first.id});
  }
  // Before a budget is read: "ubah minyak jadi 50" after petrol for 48.
  if (readFix(said, records, book.budgets, nameOf, now) case final fix?) {
    return fix;
  }
  if (!waits &&
      records.isNotEmpty &&
      readCorrection(
            said,
            records.where((e) => e.kind == Kind.spend).toList(),
            book.budgets,
            personal.wallets,
          ) ==
          null &&
      _re(
        r'^(?:(?:alah|alamak|eh|oh|oops|opps|aiyo|adoi) )*(?:ter)?(?:silap|salah)(?: (?:la|lah|tu|taip|type|la tu))*$',
      ).hasMatch(said)) {
    return const Order(Do.fix);
  }
  if (onlyPlanned(said)) return _talk(Talk.plan);
  if (wantsDaily(said)) return _talk(Talk.daily);
  if (!waits && [said, ?plain].any(wantsHabit)) return _talk(Talk.habit);
  if ([said, ?plain].any(asksElsewhere) &&
      [said, ?plain].every((t) => readTalk(t) == null)) {
    return const Order(Do.unsure);
  }
  for (final text in [said, ?plain]) {
    if (pauses(text)) return _talk(Talk.thinking);
  }
  final first = read(text);
  if (_readRoom(said) || plain != null && _readRoom(plain)) {
    return const Order(Do.left);
  }
  // These would get the answer to a question about the app or a report.
  for (final text in [said, ?plain]) {
    final talk = readTalk(text);
    if (_first.contains(talk) && (!waits || text.contains(' '))) {
      return _talk(talk!);
    }
  }
  if (sure(first)) return first;
  // "Not food" puts a category right.
  if (readCorrection(
        said,
        records.where((e) => e.kind == Kind.spend).toList(),
        book.budgets,
        personal.wallets,
      ) !=
      null) {
    return first;
  }
  for (final text in [said, ?plain]) {
    if (text != said) {
      final again = read(text);
      if (sure(again)) return again;
    }
    if (_readLoose(text, now) case final order?) return order;
    final talk = readTalk(text);
    if (talk == null) continue;
    if (talk == Talk.upset && records.isNotEmpty && _wrong.hasMatch(text)) {
      return waits ? null : const Order(Do.fix);
    }
    // One word may be the answer that is waited for.
    if (!waits ||
        (text.contains(' ') || talk == Talk.night || talk == Talk.bye) &&
            _chats.contains(talk) &&
            namedBudget(text, book.budgets) == null) {
      return _talk(talk);
    }
  }
  if (!waits && [said, ?plain].any(justNods)) return const Order(Do.fine);
  if (!waits || !_re(r'^(?:\d|rm\b|at\b|around\b|about\b)').hasMatch(said)) {
    if (readNumber(said) ?? (plain == null ? null : readNumber(plain))
        case final talk?) {
      return _talk(talk);
    }
  }
  if (!waits && !sure(first) && first?.what != Do.unsure) {
    // One word about a category still starts a spend.
    final short = said.split(' ').length < 3;
    if (!short || !_kindOfSpend(said, book.budgets)) {
      for (final text in [said, ?plain]) {
        if (guessTalk(text) case final talk?) return _talk(talk);
      }
      if (first == null && [said, ?plain].any(chatsOff)) {
        return const Order(Do.unsure);
      }
    }
  }
  return first;
}

Order _talk(Talk talk) => Order(Do.talk, {Say.talk: talk.name});

/// Small talk that looks like a request.
const _first = {
  Talk.maker,
  Talk.latePay,
  Talk.goodNews,
  Talk.eaten,
  Talk.regret,
  Talk.slow,
};

/// Small talk that is no answer to any question of the chat.
const _chats = {
  Talk.howAreYou,
  Talk.lost,
  Talk.ask,
  Talk.praise,
  Talk.love,
  Talk.upset,
  Talk.here,
  Talk.bye,
  Talk.night,
  Talk.maker,
  Talk.fresh,
  Talk.wish,
  Talk.eaten,
  Talk.cheer,
  Talk.goodNews,
  Talk.pricey,
  Talk.latePay,
  Talk.regret,
  Talk.slow,
  Talk.broke,
  Talk.sad,
};
final _wrong = _re(r'\b(?:wrong|not right|incorrect|not what i)\b');

/// "How much can I spend today?" is about what is left, not what was spent.
bool _readRoom(String said) => _re(
  r'^(?:how much (?:more )?(?:can|could) (?:i|we) (?:still )?(?:spend|use)|berapa (?:lagi )?(?:(?:aku|saya|kita) )?(?:lagi )?boleh (?:(?:aku|saya|kita) )?(?:guna|belanja|spend))(?: lagi| more| today| now| this week| this month| hari ni| bulan ni)*$',
).hasMatch(said.replaceAll('?', '').trim());

/// Questions and wishes in everyday words.
Order? _readLoose(String text, DateTime now) {
  final said = text.replaceAll('?', '').trim();
  Order guide(Guide guide) => Order(Do.guide, {Say.guide: guide.name});
  if (!RegExp(r'\d').hasMatch(said)) {
    if (_re(
      r'^(?:can (?:you|we|i)|boleh(?: ke| tak)?|ada|tukar|speak|cakap|pakai|guna|in|dalam)? ?(?:cakap |speak |guna |pakai |tukar |use |in |ke )*(?:bm|bi|b\.?m|malay|melayu|bahasa(?: melayu)?|english|inggeris)(?: (?:pls|please|boleh|ke|tak|mode|version))*$',
    ).hasMatch(said)) {
      return guide(Guide.language);
    }
    if (_re(
          r'\b(?:spendee|money ?manager|money ?lover|wallet app|(?:app|apps|aplikasi) lain|(?:other|another|old) apps?)\b',
        ).hasMatch(said) &&
        _re(
          r'\b(?:import|data|records?|rekod|move|bring|transfer|pindah(?:kan)?|masuk(?:kan)?|from|dari|in|have|ada)\b',
        ).hasMatch(said)) {
      return guide(Guide.import);
    }
    if (_re(
      r'^(?:i |aku |saya |alamak |oh )*(?:forgot|forget|lupa|terlupa|missed)\b.*\b(?:log|record|add|write|key in|enter|track|catat|rekod|masuk(?:kan)?|tulis|yesterday|semalam)\b.*$|'
      r'^(?:how|macam mana|nak|aku nak|saya nak)\b.*\b(?:log|record|add|write|key in|enter|catat|rekod|masuk(?:kan)?)\b.*\b(?:yesterday|semalam|last week|minggu lepas|past|old)\b.*$',
    ).hasMatch(said)) {
      return guide(Guide.otherDay);
    }
    if (_re(
      r'^(?:remind me|ingatkan (?:aku|saya))\b.*\b(?:bills?|bil|bayar|pay)\b.*$',
    ).hasMatch(said)) {
      return guide(Guide.bills);
    }
    if (_re(
      r'^(?:break|open|pecah(?:kan)?|keluar(?:kan)?|ambil|kosongkan|empty) (?:the |my |a )?(?:duit |money (?:from|in) )?(?:my |the )?(?:jar|savings?|tabung|simpanan)$',
    ).hasMatch(said)) {
      return guide(Guide.takeSavings);
    }
  }
  if (_re(
    r'^(?:apa |what is |what.s |whats )?(?:the )?(?:fungsi|purpose|function|kegunaan)(?: (?:of|for))?(?: (?:this|the|app|aplikasi|ni|it|kau))*$|'
    r'^what (?:is|are|does|do) (?:this|the|you|it)(?: (?:app|do|for))+$|^(?:app|aplikasi)(?: ni)? (?:untuk|buat|for) (?:apa|what)$|^(?:kau|awak) (?:ni )?(?:untuk|buat) apa(?: (?:tu|ni))?$',
  ).hasMatch(said)) {
    return const Order(Do.help);
  }
  if (_re(
    r'^(?:tabung|simpanan|savings?|jars?)(?: (?:aku|saya|tu))?(?: (?:ada|tinggal|baki|dah|is|has))*(?: (?:berapa|how much))(?: (?:lagi|dah|now))*$|'
    r'^berapa (?:dah |lagi )*(?:(?:aku|saya|kita) )?(?:dah )?(?:simpan|saved|terkumpul|dalam tabung|baki tabung|duit tabung)(?: (?:aku|saya|dah|lagi))*$|^(?:how much|total) (?:have i |i |did i )?(?:saved?|in savings)(?: so far)?$',
  ).hasMatch(said)) {
    return const Order(Do.saved);
  }
  if (_re(
    r'^(?:i want to |nak |aku nak )?(?:save|simpan|keep) (?:the |my )*(?:rest|balance|baki|lebih(?:an)?|leftovers?|extra)(?: (?:of|dari)?.*)?$',
  ).hasMatch(said)) {
    return const Order(Do.newJar);
  }
  // "Saving for a car"
  if (_re(
        r'^(?:(?:i.?m|i am|i|we|aku|saya|want to|wanna|nak|tengah|start|mula|plan to|trying to|cuba) )*(?:(?:save|saving|simpan|menabung|kumpul)(?: (?:up|duit|money|wang))*(?: (?:for|untuk|towards|nak))|kumpul (?:duit|wang)) (?:(?:a|an|my|the|beli|buy|new|some|to|pergi|go) )*(\D{2,40})$',
      ).firstMatch(said)
      case final m?
      when !_re(
        r'^(?:what|apa|later|nanti|me|this|that|it|aku|saya|tu|ni)$',
      ).hasMatch(m[1]!)) {
    return Order(Do.newJar, {Say.name: _title(m[1]!)});
  }
  if (_re(
        r'^(?:which|mana|what|(?:wallet|dompet|akaun|account|bank) mana)\b.*\b(?:most|least|biggest|highest|richest|lowest|banyak|sikit|tinggi)\b.*$|^(?:biggest|largest) (?:wallet|account)$',
      ).hasMatch(said) &&
      _re(r'\b(?:wallets?|dompet|accounts?|akaun|bank)\b').hasMatch(said)) {
    return const Order(Do.wallets);
  }
  if (_re(
    r'^(?:(?:what|how much) (?:did|was|have) (?:i|my) (?:just |last )+(?:spend|spent|buy|bought|add|added|record)(?: on)?|(?:what.?s |what was |what is |show )?(?:my |the )?(?:last|latest|previous|recent) (?:spend(?:ing)?|expense|record|entry|purchase|one)|'
    r'apa (?:yang )?(?:(?:last|terakhir|baru|tadi) )*(?:aku|saya) (?:(?:last|baru|tadi|dah|just) )*(?:spend|beli|belanja|catat|rekod)(?: (?:tadi|terakhir|last))?|(?:spend|belanja|rekod) (?:terakhir|last|tadi))$',
  ).hasMatch(said)) {
    return const Order(Do.spent, {Say.most: Say.before});
  }
  if (_re(
        r'^(.+?) (?:still |masih |ada )?(?:hutang|owes?) (?:aku|me|saya)(?: lagi)?(?: ke| tak)?$|^hutang (?:aku|saya) (?:dengan|kat|dekat|pada) (.+?)(?: (?:berapa|lagi))+$|^(?:berapa )?hutang (?:aku|saya) (?:dengan|kat|dekat|pada) (.+?)(?: lagi)?$',
      ).firstMatch(said)
      case final m?
      when !_re(
            r'^(?:who|siapa|berapa|anyone|anybody|how much|does|ada|sesiapa|did|orang)\b',
          ).hasMatch(said) ||
          m[2] != null ||
          m[3] != null) {
    if (text.contains('?') ||
        m[1] == null ||
        _re(r'(?: ke| tak)$').hasMatch(said)) {
      return Order(Do.owed, {Say.person: ?readPerson(m[1] ?? m[2] ?? m[3]!)});
    }
  }
  // Both ways
  if (_re(
    r'^(?:(?:do i have|have i got|are there|is there|got|ada) )?(?:any )?(?:outstanding|open|unpaid|active) (?:loans?|debts?|hutang)\b\D*$',
  ).hasMatch(said)) {
    return const Order(Do.owed, {Say.mine: Say.sure});
  }
  if (_re(
    r'^(?:can i|could i|boleh(?: aku| saya)?|how (?:do|can) i) (?:keep|put|store|simpan|asingkan) (?:my |the )?(?:savings?|simpanan|tabung)(?: money)? (?:separate(?:ly)?|apart|asing|on its own)$',
  ).hasMatch(said)) {
    return guide(Guide.savings);
  }
  if (_re(
    r'^(?:(?:do|does|can) (?:you|it|this|u) |boleh |ada )?(?:support|import|accept|baca|read)\b.*\b(?:csv|excel|xlsx?|spreadsheet|file|fail)\b\D*$',
  ).hasMatch(said)) {
    return guide(Guide.import);
  }
  if (_re(
        r'\b(?:notifications?|notifikasi|reminders?|peringatan)\b',
      ).hasMatch(said) &&
      _re(r'\b(?:bills?|bil)\b').hasMatch(said) &&
      !RegExp(r'\d').hasMatch(said)) {
    return guide(Guide.bills);
  }
  if (_re(r'^nama kau$').hasMatch(said)) return guide(Guide.who);
  if (_re(
    r'^(?:berapa|how many) (?:orang|people) (?:yang )?(?:hutang|owes?) (?:aku|me|saya)$',
  ).hasMatch(said)) {
    return const Order(Do.owed);
  }
  if (_re(
    '^(?:set|make|change|tukar|ubah|letak) (?:all|semua)(?: (?:the|my|of))* (?:$_budget|budgets|categories|kategori)\\b.*\$',
  ).hasMatch(said)) {
    return guide(Guide.budget);
  }
  Map<String, String> days(DateTime from) => {
    Say.from: dayKey(from),
    Say.until: dayKey(now),
  };
  final month = days(DateTime(now.year, now.month));
  if (_re(
        r"^(?:(?:what|which)(?:'s| is| was)? )?(?:my |the )?(?:biggest|top|highest|most expensive|paling (?:banyak|besar|mahal)) (?:(category|kategori)|spend(?:ing)?|expense|belanja)$",
      ).firstMatch(said)
      case final m?) {
    return Order(Do.spent, {
      ...month,
      Say.most: m[1] == null ? '1' : Say.budget,
    });
  }
  if (_re(
    r'^(?:aku |saya )?(?:dah |sudah )?(?:belanja|spend|guna|habis)(?: duit)? berapa(?: dah)?$|^(?:berapa|jumlah) semua$|^semua (?:sekali )?berapa$',
  ).hasMatch(said)) {
    return Order(Do.spent, month);
  }
  if (_re(
    r"^(?:i )?(?:want|need|nak|would like)(?: to)? (?:start )?(?:save|saving|simpan)(?: up| more| some)*(?: money| duit)?$|^(?:nak |aku nak |start |mula )*menabung$",
  ).hasMatch(said)) {
    return const Order(Do.newJar);
  }
  // "Goal RM 1k end of year" and "monthly budget 2k" say how much, not what for.
  if (_re(
        '^(?:savings? |my )?(?:goal|target) (?:of |is )?($_money)(?: .*)?\$',
      ).firstMatch(said)
      case final m? when _sen(m[1]) != null) {
    return Order(Do.newJar, {Say.sen: '${_sen(m[1])}'});
  }
  if (_re(
        '^(?:my |set )*(?:monthly|total|overall) $_budget (?:is |of |to )?($_money)\$|^$_budget (?:bulanan|sebulan) ($_money)\$',
      ).firstMatch(said)
      case final m? when _sen(m[1] ?? m[2]) != null) {
    return Order(Do.setBudget, {Say.sen: '${_sen(m[1] ?? m[2])}'});
  }
  // Several of them can be made.
  if (_re(
        r'^(?:can|could|boleh)\b.*\b(?:\d+|two|three|many|several|multiple|more than one|banyak|dua|tiga) (?:(jars?|tabung|goals?|savings)|(wallets?|dompet)|(?:categor\w+|kategori))',
      ).firstMatch(said)
      case final m?) {
    return Order(Do.guide, {
      Say.guide:
          (m[1] != null
                  ? Guide.savings
                  : m[2] != null
                  ? Guide.addWallet
                  : Guide.addCategory)
              .name,
    });
  }
  if (_re(
    r'^(?:am i|are we) (?:over ?spending|over|over ?budget|over (?:my|the) (?:budgets?|limits?))(?: this month| so far)?$|'
    r'^did (?:i|we) (?:over ?spen[dt]|go over(?: budget)?)(?: this month)?$|'
    r'^(?:is |are )?(?:any|which|what) (?:budgets?|categor(?:y|ies))(?: is| are)? (?:over|used up|finished)$|'
    r'^(?:bajet|budget)(?: aku| saya)?(?: dah| sudah)? (?:habis|over|lebih|terlebih|terlajak)(?: ke| tak| belum)?$',
  ).hasMatch(said)) {
    return const Order(Do.left, {Say.over: '1'});
  }
  if (_re(
        r'^(?:how much (?:more )?(?:can|could|should) (?:i|we) (?:still )?(?:spend|use)|berapa (?:(?:aku|saya|kita) )?boleh (?:(?:aku|saya|kita) )?(?:guna|belanja|spend)|(?:my )?daily (?:allowance|budget|limit)|(?:bajet|had) harian)(?: left)?(?: (?:a|per|each|every) day| daily| sehari| setiap hari)?$',
      ).hasMatch(said) &&
      _re(r'\b(?:day|daily|sehari|harian|hari)\b').hasMatch(said)) {
    return const Order(Do.left, {Say.daily: '1'});
  }
  if (_re(
    r'^(?:macam mana|how)(?: do i| to| can i| nak)* (?:betulkan|(?:fix|correct|change) (?:it|that|this))(?: tu)?$',
  ).hasMatch(said)) {
    return Order(Do.guide, {Say.guide: Guide.editSpend.name});
  }
  if (_re(r"^(?:what's |whats |what is )?my net ?worth$").hasMatch(said)) {
    return const Order(Do.wallets);
  }
  if (_re(
    r"^nama (?:apa|kau|awak)(?: apa)?$|^apa nama(?: kau| awak)?$",
  ).hasMatch(said)) {
    return Order(Do.guide, {Say.guide: Guide.who.name});
  }
  if (_re(
    r'^(?:am i|are we) (?:doing (?:ok|okay|fine|good|well|alright)|on track|broke|still ok(?:ay)?)(?: this month| so far)?$',
  ).hasMatch(said)) {
    return const Order(Do.left);
  }
  if (_re(
    r'^(?:duit|bajet) (?:aku |saya )?(?:tinggal|ada|lagi)(?: lagi)? berapa(?: lagi)?$',
  ).hasMatch(said)) {
    return const Order(Do.left);
  }
  if (_re(
        r'^(?:can (?:i|we)|boleh(?: ke| tak)?(?: aku| saya| kita)?|(?:aku|saya) boleh)(?: still| lagi| nak)* '
        r'(?:(eat(?: out)?|makan(?: luar| kat luar)?)|spend|shop|shopping|belanja)(?: some| more| lagi| again| money| today| now| tak| ke)*$',
      ).firstMatch(said)
      case final m?) {
    return Order(Do.left, {if (m[1] != null) Say.budget: 'eating'});
  }
  if (_re(
    r'^(?:are )?(?:you|kau|awak)(?: ni)? (?:a |an )?(?:real |human|person|robot|bot|ai|manusia|orang)+(?: ke| or not| kan)?$',
  ).hasMatch(said)) {
    return Order(Do.guide, {Say.guide: Guide.who.name});
  }
  return null;
}

Order? _read(
  String text,
  Book book,
  Book personal, {
  required List<Entry> records,
  required String Function(Entry) nameOf,
  required DateTime now,
  required bool waits,
}) {
  final raw = _tidy(
    text
        .replaceAll(RegExp('[’‘`]'), "'")
        .replaceAll(RegExp(r'[.!?]+(?=\s|$)'), ''),
  ).replaceFirst(RegExp(r'[,;:]+$'), '');
  if (raw.isEmpty) return null;
  if (_thanks.hasMatch(raw)) return const Order(Do.thanks);
  if (!waits) {
    if (_hello.hasMatch(withoutPictures(raw))) return const Order(Do.hello);
    if (_fine.hasMatch(raw)) return const Order(Do.fine);
  }
  var said = raw;
  var oops = false;
  for (var again = true; again;) {
    again = false;
    for (final (i, start) in [_manners, _oops].indexed) {
      if (!start.hasMatch(said)) continue;
      said = said.replaceFirst(start, '');
      oops |= i == 1;
      again = true;
    }
  }
  while (_ending.hasMatch(said)) {
    said = said.replaceFirst(_ending, '');
  }
  if (said.isEmpty) return null;
  final money = _hasMoney.hasMatch(said);
  final asks = _asks.hasMatch(said) || text.trim().endsWith('?');

  if (!money) {
    if (_topics.hasMatch(raw)) return const Order(Do.guide);
    if (_help.hasMatch(raw)) return const Order(Do.help);
    if (readGuide(raw) case final guide?) {
      // It is asked right away where the last spend should go.
      if (guide == Guide.moveCategory &&
          readCorrection(
                raw,
                records.where((e) => e.kind == Kind.spend).toList(),
                book.budgets,
                personal.wallets,
              ) !=
              null) {
        return null;
      }
      return Order(Do.guide, {Say.guide: guide.name});
    }
  }
  if (_undo.hasMatch(said) || _undoOther.hasMatch(said)) {
    return const Order(Do.undo);
  }
  if (_redo.hasMatch(said)) return const Order(Do.redo);
  if (_wipe.hasMatch(said)) return const Order(Do.wipe);
  if (!waits && _again.hasMatch(said)) return const Order(Do.again);

  final order =
      _readCategory(said, book, records) ??
      _readBudget(said, book, asks: asks) ??
      _readNewPlace(said) ??
      _readOffer(said, waits: waits) ??
      _readJar(said, book);
  if (order != null) return order;

  for (final MapEntry(:key, :value) in _pages.entries) {
    if (!money && value.hasMatch(said)) return Order(Do.page, {Say.page: key});
  }

  List<Entry> named(String name) => _records(name, records, nameOf, now);
  Map<String, String> ids(List<Entry> found) => {
    Say.items: found.map((e) => e.id).join(','),
  };

  if (_re('^($_delete)\\s+(.+)\$').firstMatch(said) case final m?) {
    final last = _re(
      r'^(?:the |my )*(?:last|latest) (two|2|three|3|four|4|five|5)\b(?!.*\d)|'
      r'^(dua|2|tiga|3) (?:yang )?(?:terakhir|tadi)$',
    ).firstMatch(m[2]!);
    if ((last?[1] ?? last?[2])?.toLowerCase() case final count?) {
      final many =
          const {
            ...{'two': 2, 'dua': 2, 'three': 3, 'tiga': 3, 'four': 4},
            'five': 5,
          }[count] ??
          int.parse(count);
      return Order(Do.remove, {
        ...ids(records.take(many).toList()),
        Say.sure: '1',
      });
    }
    final found = named(m[2]!);
    if (found.isNotEmpty) return Order(Do.remove, ids(found));
    // "Delete lunch and petrol"
    final each = [
      for (final part in m[2]!.split(_re(r',\s*|\s+(?:and|dan)\s+|\s*&\s*')))
        named(part),
    ];
    if (each.length > 1 && each.every((f) => f.length == 1)) {
      return Order(Do.remove, {
        ...ids([for (final f in each) f.single]),
        Say.sure: '1',
      });
    }
    // "Buang sampah 20" is a spend.
    if (!money) {
      return Order(Do.remove, {Say.unknown: _title(m[2]!)});
    }
  }

  final fix = _re(
    '^(?:i made a mistake|made a mistake|tersalah(?: .+)?|tersilap(?: .+)?|'
    r'(?:edit|change|fix|correct|ubah|tukar|betulkan)(?:\s+(.+))?)$',
  ).firstMatch(said);
  if (fix != null && !waits && !money && records.isNotEmpty) {
    final name = fix[1];
    if (name == null || _re('^$_last(?:\\s+$_last)*\$').hasMatch(name)) {
      return const Order(Do.fix);
    }
    final found = named(name);
    if (found.isNotEmpty) return Order(Do.fix, ids(found));
  }

  final change = _readChange(
    said,
    personal.wallets,
    budgets: book.budgets,
    records: records,
    named: named,
    now: now,
    oops: oops,
    waits: waits,
  );
  if (change != null) return change;

  return _readQuestion(said, raw, book, personal, now, asks: asks) ??
      (!money && (surelyAsks(raw) || justTalks(text))
          ? Order(Do.unsure, {
              if (aboutApp(raw) && !isElsewhere(text)) Say.guide: '1',
            })
          : null);
}

Order? _readCategory(String said, Book book, List<Entry> records) {
  if (_re(
        '^(?:rename|tukar nama|change (?:the )?name of)\\s+(?:the\\s+)?'
        '(?:(?:$_category|$_budget)\\s+)?(.+?)\\s+(?:to|as|into|jadi|ke|kepada)\\s+(.+)\$',
      ).firstMatch(said)
      case final m?) {
    if (namedBudget(m[1]!, book.budgets) case final budget?) {
      return Order(Do.renameCategory, {
        Say.budget: budget.id,
        Say.name: _title(m[2]!),
      });
    }
    if (records.isEmpty) {
      return Order(Do.renameCategory, {
        Say.unknown: _title(m[1]!),
        Say.name: _title(m[2]!),
      });
    }
  }
  final gone =
      _re(
        '^$_delete\\s+(?:the |my |a )*(?:$_category)(?:\\s+(.+))?\$',
      ).firstMatch(said) ??
      _re('^$_delete\\s+(?:the |my )*(.+?)\\s+$_category\$').firstMatch(said);
  if (gone != null) {
    final name = gone[1] ?? '';
    final budget = namedBudget(name, book.budgets);
    return Order(Do.removeCategory, {
      Say.budget: ?budget?.id,
      if (budget == null && name.isNotEmpty) Say.unknown: _title(name),
    });
  }

  Order make(String tail) {
    final read = _nameAndSen(tail);
    return Order(Do.newCategory, {
      if (read.name.isNotEmpty) Say.name: read.name,
      if (read.sen case final sen?) Say.sen: '$sen',
    });
  }

  if (_re(
        '^(?:$_make\\s+)+(?:me\\s+)?(?:(?:a|an|one|another|new|satu|more|own|my own|some)\\s+)*'
        '(?:(?:spending|expense|$_budget)\\s+)?$_category(?:\\s+(?:baru|baharu|new|lain|lagi))?'
        '(?=\\s|:|\$)(.*)\$',
      ).firstMatch(said)
      case final m?) {
    return make(m[1]!);
  }
  if (_re(
        '^(?:(?:a|an|another|one more|more|satu)\\s+)*$_category(?:\\s+baru)?\\s+((?:for|called|named|untuk|bernama)\\s.+)\$',
      ).firstMatch(said)
      case final m?) {
    return make(m[1]!);
  }
  if (_re('^$_category\\s+(?:baru|baharu)(?=\\s|:|\$)(.*)\$').firstMatch(said)
      case final m?) {
    return make(m[1]!);
  }
  if (_re(
        '^$_make\\s+(.+?)\\s+(?:as |jadi |sebagai )?(?:a |an |satu )?(?:new )?'
        '$_category(?:\\s+baru)?(\\s+.+)?\$',
      ).firstMatch(said)
      case final m?) {
    return make('${m[1]} ${m[2] ?? ''}'.trim());
  }
  return null;
}

Order? _readBudget(String said, Book book, {required bool asks}) {
  Order? to(
    String? name,
    int? sen, {
    required bool sure,
    int by = 0,
    bool create = false,
  }) {
    final named = name == null ? '' : _tidy(name);
    final budget = namedBudget(named, book.budgets);
    // "Budget hotel 150" is a night in one.
    if (budget == null &&
        named.isNotEmpty &&
        !sure &&
        usualFor(_plain(named)) == null) {
      return null;
    }
    if (create && budget == null && named.isNotEmpty) {
      return Order(Do.newCategory, {
        Say.name: _title(named),
        if (sen != null) Say.sen: '$sen',
      });
    }
    return Order(Do.setBudget, {
      Say.budget: ?budget?.id,
      if (budget == null && named.isNotEmpty) Say.unknown: _title(named),
      if (sen != null) Say.sen: '${by == 0 ? sen : by * sen}',
      if (by != 0 && sen != null) Say.more: '1',
    });
  }

  const verb =
      r'(set|change|make|update|put|edit|fix|increase|raise|lower|reduce|decrease|cut|create|add|new|'
      r'start|tetapkan|letak(?:kan)?|buat|tambah|naikkan|turunkan|kurangkan|tukar(?:kan)?|ubah)';
  int sign(String? v, String? word) {
    final low = (v ?? '').toLowerCase();
    final up = _re('^(?:increase|raise|naikkan|tambah|add)\$').hasMatch(low);
    final down = _re(
      '^(?:lower|reduce|decrease|cut|turunkan|kurangkan)\$',
    ).hasMatch(low);
    final by = _re(r'\b(?:by|sebanyak)\b').hasMatch(word ?? '');
    return !by
        ? 0
        : up
        ? 1
        : down
        ? -1
        : 0;
  }

  bool creates(String? v) =>
      v != null && _re('^(?:create|new|buat|start)\$').hasMatch(v);

  // "Add 100 to the food budget"
  if (_re(
        '^(?:add|tambah)\\s+($_money)\\s+(?:more\\s+)?(?:to|ke|untuk|dalam|kat)\\s+(?:the |my )*'
        '(?:(.+?)\\s+$_budget|$_budget\\s+(.+))\$',
      ).firstMatch(said)
      case final m?) {
    return to(m[2] ?? m[3], _sen(m[1]), sure: true, by: 1);
  }
  const joins =
      r'(?:\s+(?:to|at|is|of|with|by|should be|be|ke|kepada|jadi|sebanyak)|\s*=|\s*:)?';
  if (_re(
        '^(?:$verb\\s+)?(?:(?:a|the|my|new|monthly|another)\\s+)*$_budget'
        '(?:\\s+(?:bulanan|baru))?(?:\\s+(for|untuk|of|on|called))?\\s+(.+?)($joins)\\s+($_money)$_monthly\$',
      ).firstMatch(said)
      case final m?) {
    return to(
      m[3],
      _sen(m[5]),
      sure: m[2] != null || m[1] != null && !creates(m[1]),
      by: sign(m[1], m[4]),
      create: creates(m[1]),
    );
  }
  if (_re(
        "^(?:$verb\\s+)?(?:(?:a|the|my)\\s+)*(.+?)(?:'s)?\\s+(?:monthly\\s+)?(?:$_budget|limit)($joins)\\s+($_money)$_monthly\$",
      ).firstMatch(said)
      case final m?) {
    return to(m[2], _sen(m[4]), sure: m[1] != null, by: sign(m[1], m[3]));
  }
  if (_re(
        '^(?:limit|hadkan)\\s+(.+?)$joins\\s+($_money)$_monthly\$',
      ).firstMatch(said)
      case final m?) {
    return to(m[1], _sen(m[2]), sure: true);
  }
  if (_re(
        '^(?:set|change|make|tukar(?:kan)?|ubah|tetapkan)\\s+(.+?)\\s+(?:to|at|ke|kepada|jadi)\\s+($_money)$_monthly\$',
      ).firstMatch(said)
      case final m? when namedBudget(m[1]!, book.budgets) != null) {
    return to(m[1], _sen(m[2]), sure: true);
  }
  // Without an amount it is asked for.
  if (asks) return null;
  if (_re(
        '^$verb\\s+(?:(?:a|the|my|new|monthly|another|up)\\s+)*$_budget(?:\\s+(?:bulanan|baru))?'
        '(?:\\s+(?:for|untuk|of|on|called)?\\s*(.+))?\$',
      ).firstMatch(said)
      case final m?) {
    return to(m[2], null, sure: true, create: creates(m[1]));
  }
  if (_re(
        "^$verb\\s+(?:(?:a|the|my)\\s+)*(.+?)(?:'s)?\\s+(?:monthly\\s+)?$_budget\$",
      ).firstMatch(said)
      case final m?) {
    return to(m[2], null, sure: true, create: creates(m[1]));
  }
  if (_re('^$_delete\\s+(?:the |my )*(.+?)\\s+$_budget\$').firstMatch(said)
      case final m?) {
    return to(m[1], 0, sure: true);
  }
  return null;
}

/// "Create gifts" most likely means a category.
Order? _readOffer(String said, {required bool waits}) {
  final m = _re(
    '^(?:create|buat)\\s+(?:(?:a|an|new|satu)\\s+)*(\\D+)\$',
  ).firstMatch(said);
  if (m == null || waits || m[1]!.split(' ').length > 3) return null;
  if (_re(r'^(?:savings?|tabung|simpanan)$').hasMatch(m[1]!)) {
    return const Order(Do.newJar);
  }
  return Order(Do.newCategory, {Say.name: _title(m[1]!), Say.offer: '1'});
}

Order? _readNewPlace(String said) {
  for (final (what, word) in [
    (Do.newWallet, r'(?:wallet|dompet|bank account|account|akaun(?: bank)?)'),
    (
      Do.newJar,
      r'(?:savings? (?:goal|jar|target|pot)|goal|jar|tabung|simpanan)',
    ),
  ]) {
    final m =
        _re(
          '^($_make)\\s+(?:(?:a|an|another|new|one|my|satu)\\s+)*$word(?:\\s+(?:baru|baharu))?'
          '(?=\\s|:|\$)(.*)\$',
        ).firstMatch(said) ??
        // "Dompet baru TNG"
        _re(
          '^(new|)$word\\s+(?:baru|baharu)(?=\\s|:|\$)(.*)\$',
        ).firstMatch(said);
    if (m == null) continue;
    final tail = m[2]!.trim();
    final read = _nameAndSen(tail);
    // "New wallet 50" was bought. "New wallet TNG with 50" is one of theirs.
    if (read.sen != null &&
        (read.name.isEmpty ||
            what == Do.newWallet &&
                const {'new', ''}.contains(m[1]!.toLowerCase()) &&
                !read.worded &&
                !_re(r'^(?:called|named|for|untuk)\b').hasMatch(tail))) {
      return null;
    }
    return Order(what, {
      if (read.name.isNotEmpty) Say.name: read.name,
      if (read.sen case final sen?) Say.sen: '$sen',
    });
  }
  return null;
}

/// The jar that [said] names.
Jar? namedJar(String said, Iterable<Jar> jars) {
  final words = _words(
    said,
  ).difference(const {'the', 'my', 'jar', 'savings', 'goal', 'tabung', 'fund'});
  if (words.isEmpty) return null;
  final found = jars.where((j) => _words(j.name).containsAll(words));
  return found.where((j) => _plain(j.name) == _plain(said)).firstOrNull ??
      (found.length == 1 ? found.single : null);
}

Order? _readJar(String said, Book book) {
  final jars = book.openJars;
  if (_re(
        '^(?:(?:take|took)(?: out)?|withdraw|withdrew|ambil(?: balik)?|keluar(?:kan)?)\\s+($_money)\\s+(?:out )?(?:from|of|dari|daripada)\\s+(.+)\$',
      ).firstMatch(said)
      case final m?) {
    final jar = namedJar(m[2]!, jars);
    final some = _re(
      r'^(?:the |my )*(?:savings?(?: jar)?|jar|tabung|simpanan)$',
    ).hasMatch(m[2]!);
    return jar == null && !some || _sen(m[1]) == null
        ? null
        : Order(Do.pour, {
            Say.jar: ?jar?.id,
            Say.sen: '${_sen(m[1])}',
            Say.out: '1',
          });
  }
  // "Transfer 50 into my jar"
  if (_re(
        '^(?:transfer|move|pindah(?:kan)?|deposit)\\s+($_money)\\s+(?:to|into|in|ke|dalam)\\s+(?:the |my )*(?:(.+?)\\s+(?:jar|goal)|jar|(?:savings? jar|tabung)(?:\\s+(.+))?)\$',
      ).firstMatch(said)
      case final m? when _sen(m[1]) != null) {
    final name = m[2] ?? m[3];
    final jar = name == null ? null : namedJar(name, jars);
    return Order(Do.pour, {
      Say.sen: '${_sen(m[1])}',
      Say.jar: ?jar?.id,
      if (jar == null && name != null) Say.unknown: _title(name),
    });
  }
  final m =
      _re(
        '^(save|saved|simpan|(?:put|set) aside|asingkan|ketepikan|allocate|peruntukkan|put|add|added|masuk(?:kan)?|tabung|tambah|letak)\\s+($_money)'
        '(?:\\s+(?:today|just now|hari ni|hari ini|tadi))?'
        '(?:\\s+(?:more )?(?:for|to|into|in|towards|untuk|ke|dalam|kat)\\s+(.+))?\$',
      ).firstMatch(said) ??
      _re(
        '^(save|saved|simpan)\\s+(?:for|untuk)\\s+(?<name>.+?)\\s+(?<sen>$_money)\$',
      ).firstMatch(said);
  if (m == null) return null;
  final late = m.groupNames.contains('name');
  final name = late ? m.namedGroup('name') : m[3];
  final sen = _sen(late ? m.namedGroup('sen') : m[2]);
  if (sen == null) return null;
  final jar = name == null ? null : namedJar(name, jars);
  // "Put 50 in" something else is no saving.
  if (jar == null &&
      !_re(
        '^(?:saved?|simpan|(?:put|set) aside|asingkan|ketepikan)\$',
      ).hasMatch(m[1]!) &&
      !_re(r'\b(?:fund|jar|savings|tabung|simpanan)\b').hasMatch(name ?? '')) {
    return null;
  }
  return Order(Do.pour, {
    Say.sen: '$sen',
    if (jar != null) Say.jar: jar.id,
    if (jar == null &&
        name != null &&
        !_re(r'^(?:the |my )*(?:jar|savings?|tabung|simpanan)$').hasMatch(name))
      Say.unknown: _title(name),
  });
}

/// Puts something right about a record: "it was 20", "that was yesterday".
Order? _readChange(
  String said,
  List<Wallet> wallets, {
  required Iterable<Budget> budgets,
  required List<Entry> records,
  required List<Entry> Function(String) named,
  required DateTime now,
  required bool oops,
  required bool waits,
}) {
  if (records.isEmpty) {
    return !waits &&
            _re(
              '^(?:$_change\\s+(?:$_it\\s+)?(?:to|into|ke|jadi)\\s+$_money|(?:no|bukan),?\\s+$_money)\$',
            ).hasMatch(
              oops && _re('^$_money\$').hasMatch(said) ? 'no $said' : said,
            )
        ? const Order(Do.amount)
        : null;
  }
  // "The second one was 12", about what one message wrote down
  if (_re(
        r'^(?:the |yang |no |nombor )*(first|second|third|last|1st|2nd|3rd|pertama|kedua|ketiga|last|terakhir|akhir)(?: one| tu)?(?:\s+(?:was|is|should be|jadi|patut|sebenarnya|actually))*\s+(.+)$',
      ).firstMatch(said)
      case final m?) {
    final batch = records
        .takeWhile(
          (e) =>
              (records.first.at - e.at).abs() < 500 &&
              e.day == records.first.day,
        )
        .toList()
        .reversed
        .toList();
    // "Yang pertama tu 98", also when they came one by one
    if (batch.length == 1 && (_sen(m[2]) != null || !waits)) {
      final all = [
        for (final e in records)
          if (e.day == dayKey(now) && e.kind == Kind.spend) e,
      ];
      if (all.length > 1 || waits && all.isNotEmpty) {
        batch
          ..clear()
          ..addAll(all.reversed);
      }
    }
    final n = switch (m[1]!.toLowerCase()) {
      'first' || '1st' || 'pertama' => 0,
      'second' || '2nd' || 'kedua' => 1,
      'third' || '3rd' || 'ketiga' => 2,
      _ => batch.length - 1,
    };
    // "Last one yesterday" is clear for a single one too, "last friday" isn't.
    final clear = _re(r'^(?:the |yang )*(?:last (?:one|tu)|terakhir)\b');
    if (n < batch.length &&
        (batch.length > 1 || waits || clear.hasMatch(said))) {
      final facts = {Say.items: batch[n].id};
      if (_sen(m[2]) case final sen?) {
        return Order(Do.amount, {...facts, Say.sen: '$sen'});
      }
      if (readDay(m[2]!, now) case final day?) {
        return Order(Do.day, {...facts, Say.day: day});
      }
    }
  }
  if (_re('^(.+?)\\s+(?:tu|itu)\\s+($_money)\$').firstMatch(said) case final m?
      when _sen(m[2]) != null && !_re('^$_it\$').hasMatch(m[1]!)) {
    final found = named(m[1]!).where((e) => e.day == dayKey(now)).toList();
    if (found.isNotEmpty) {
      return Order(Do.amount, {
        Say.items: found.map((e) => e.id).join(','),
        Say.sen: '${_sen(m[2])}',
      });
    }
  }
  if (!waits &&
      _re(
        r'^(?:(?:that|it) was )?(?:last (?:month|week)|bulan lepas|minggu lepas)(?: tu| punya)?$',
      ).hasMatch(said)) {
    return const Order(Do.day);
  }
  final fresh = !waits && records.first.day == dayKey(now);
  // "Kawan bayar": then it was no spend.
  if (fresh && records.first.kind == Kind.spend && someonePaidThat(said)) {
    return Order(Do.remove, {Say.items: records.first.id});
  }

  /// What it is about. Null when [name] is no record.
  Map<String, String>? about(String? name) {
    if (name == null || _re('^(?:the )?$_it\$').hasMatch(name.trim())) {
      return const {};
    }
    final found = named(name);
    return found.isEmpty ? null : {Say.items: found.map((e) => e.id).join(',')};
  }

  bool today(Map<String, String>? facts) =>
      facts != null &&
      (facts.isEmpty
          ? fresh
          : records.any(
              (e) => facts[Say.items] == e.id && e.day == dayKey(now),
            ));

  Order? amount(Map<String, String>? facts, String? sen) =>
      facts == null || _sen(sen) == null
      ? null
      : Order(Do.amount, {...facts, Say.sen: '${_sen(sen)}'});

  // The amount.
  if (!waits &&
      _re(
        r'^(?:(?:the )?(?:wrong|incorrect|salah|silap) (?:amount|price|number|harga|jumlah)|'
        r'(?:amount|price|harga|jumlah)(?:nya)? (?:is |was )?(?:wrong|salah|silap)|'
        r'(?:change|edit|fix|tukar|ubah|betulkan) (?:the |its )?(?:amount|price|harga|jumlah)(?:nya)?)$',
      ).hasMatch(said)) {
    return const Order(Do.amount);
  }
  const no = r'(?:,?\s+(?:not|bukan|instead of)\s+' + _money + r')';
  if (_re(
        '^$_change\\s+(?:the (?:price|amount) (?:of|for)\\s+)?(?:(.+?)\\s+)?(?:from $_money\\s+)?'
        '(?:to|into|be|ke|kepada|jadi)\\s+($_money)$no?\$',
      ).firstMatch(said)
      case final m?) {
    if (amount(about(m[1]), m[2]) case final order?) return order;
  }
  if (_re('^$_change\\s+$_it\\s+($_money)\$').firstMatch(said) case final m?) {
    return amount(const {}, m[1]);
  }
  if (fresh) {
    final m =
        _re('^($_money)$no\$').firstMatch(said) ??
        _re(
          '^(?:not|bukan)\\s+$_money,?\\s*(?:(?:but|tapi|it\'?s|should be)\\s+)?($_money)\$',
        ).firstMatch(said) ??
        _re(
          '^(?:$_it\\s*)?(?:$_is\\s+)+(?:only |just |about |actually )?($_money)$no?\$',
        ).firstMatch(said) ??
        (oops ? _re('^($_money)\$').firstMatch(said) : null);
    if (m != null) return amount(const {}, m[1]);
  }
  if (_re(
        '^(?:the )?(.+?)\\s+($_is)\\s+(?:only |just |actually )?($_money)($no)?\$',
      ).firstMatch(said)
      case final m?) {
    final facts = about(m[1]);
    // "Lunch was 18" may well be news.
    final sure =
        oops ||
        m[4] != null ||
        _re('should|supposed|patut|sebenarnya').hasMatch(m[2]!);
    if (sure && today(facts)) return amount(facts, m[3]);
  }
  if (oops) {
    if (_re('^(.+?)\\s+($_money)\$').firstMatch(said) case final m?) {
      final facts = about(m[1]);
      if (today(facts)) return amount(facts, m[2]);
    }
  }

  // The day.
  Order? day(Map<String, String>? facts, String? said) {
    final day = said == null ? null : readDay(said, now);
    return facts == null || day == null
        ? null
        : Order(Do.day, {...facts, Say.day: day});
  }

  if (!waits &&
      _re(
        r'^(?:(?:wrong|incorrect|salah|silap) (?:date|day|tarikh|hari)|'
        r'(?:change|edit|fix|tukar|ubah|betulkan) (?:the )?(?:date|day|tarikh|hari))$',
      ).hasMatch(said)) {
    return const Order(Do.day);
  }
  if (_re(
        '^(?:change|move|set|put|tukar(?:kan)?|ubah|pindah(?:kan)?)\\s+(?:the )?(?:(?:date|day|tarikh|hari)'
        '(?:\\s+of)?\\s*)?(.+?)?\\s*(?:to|on|ke|kepada|jadi|pada)\\s+(.+)\$',
      ).firstMatch(said)
      case final m?) {
    if (day(about(m[1]), m[2]) case final order?) return order;
  }
  if (fresh) {
    final m = _re(
      "^(?:$_it\\s*(?:(?:'s|s|is|was|were)\\b)?\\s*)?(?:actually |bought |paid )?(?:from |for |on |untuk |utk )?(.+)\$",
    ).firstMatch(said);
    final order = day(const {}, m?[1]);
    if (order != null && order[Say.day] != dayKey(now)) return order;
  }
  if (_re(
        '^(?:the )?(.+?)\\s+(?:was|is|were)\\s+(?:from |on )?(.+)\$',
      ).firstMatch(said)
      case final m?) {
    if (day(about(m[1]), m[2]) case final order?) return order;
  }

  // The wallet.
  Order? wallet(Map<String, String>? facts, String said) {
    final wallet = namedWallet(said, wallets);
    return facts == null || wallet == null
        ? null
        : Order(Do.wallet, {...facts, Say.wallet: wallet.id});
  }

  if (!waits &&
      _re(
        r'^(?:(?:wrong|incorrect|salah|silap) (?:wallet|bank|account|dompet|akaun)|'
        r'(?:change|tukar|ubah) (?:the )?(?:wallet|dompet))$',
      ).hasMatch(said)) {
    return const Order(Do.wallet);
  }
  if (_re(
        '^(?:change|switch|tukar|ubah)\\s+(?:the )?(?:(?:wallet|dompet)(?:\\s+(?:of|for))?\\s*)?(.+?)?\\s*'
        '(?:to|ke|kepada|jadi|guna)\\s+(.+)\$',
      ).firstMatch(said)
      case final m?) {
    if (wallet(about(m[1]), m[2]!) case final order?) return order;
  }
  if (fresh) {
    if (_re(
          "^(?:i )?(?:(?:$_it)\\s*(?:(?:'s|s|is|was)\\b)?\\s*)?(?:actually )?(?:paid |bayar )?"
          '(?:(?:with|using|use|used|from|by|guna|pakai|dengan|dari)\\s+)?(.+?)$_notWallet\$',
        ).firstMatch(said)
        case final m?) {
      if (wallet(const {}, m[1]!) case final order?) return order;
    }
  }

  // The category or the name of one that is named.
  if (_re(
        '^(?:change|move|put|switch|tukar(?:kan)?|ubah|pindah(?:kan)?|letak(?:kan)?|masuk(?:kan)?)\\s+(?:the )?(.+?)\\s+'
        '(?:to|into|in|under|ke|dalam|jadi|kepada)\\s+(.+)\$',
      ).firstMatch(said)
      case final m? when !_re('^$_it\$|$_category').hasMatch(m[1]!)) {
    final facts = about(m[1]);
    if (facts != null && _sen(m[2]) == null) {
      final budget = namedBudget(m[2]!, budgets);
      return budget != null
          ? Order(Do.category, {...facts, Say.budget: budget.id})
          : Order(Do.rename, {...facts, Say.name: _title(m[2]!)});
    }
  }
  if (fresh) {
    // "It was dinner, not lunch"
    final m = _re(
      "^(?:$_it\\s*)?(?:$_is\\s+)(.+?)(?:,?\\s+(?:not|bukan)\\s+(.+))?\$",
    ).firstMatch(said);
    final name = m?[1] ?? (oops && m == null ? said : null);
    if (name != null &&
        !_hasMoney.hasMatch(said) &&
        namedBudget(name, budgets) == null &&
        name.split(' ').length <= 3 &&
        (m?[2] != null
            ? about(m![2])?.isNotEmpty ?? false
            : (oops || _re(r'^(?:that|it) was\b').hasMatch(said)) &&
                  _kindOfSpend(name, budgets))) {
      return Order(Do.rename, {
        Say.name: _title(name),
        // "Sorry, that was fuel", after groceries
        Say.budget: ?parseSpend(name, budgets: budgets).budget,
      });
    }
  }

  // The name.
  Order? name(Map<String, String>? facts, String name) =>
      facts == null || _sen(name) != null
      ? null
      : Order(Do.rename, {...facts, Say.name: _title(name)});
  if (_re(
        '^(?:change|edit|fix|tukar(?:kan)?|ubah)\\s+(?:the |its )?(?:name|description|nama)\\s+(?:to|jadi|ke|kepada)\\s+(.+)\$',
      ).firstMatch(said)
      case final m?) {
    return name(const {}, m[1]!);
  }
  if (_re(
        '^(?:call|name|rename)\\s+$_it\\s+(?:to |as )?(.+)\$',
      ).firstMatch(said)
      case final m?) {
    return name(const {}, m[1]!);
  }
  if (_re(
        '^(?:rename|tukar nama|change (?:the )?name of)\\s+(.+?)\\s+(?:to|as|jadi|ke|kepada)\\s+(.+)\$',
      ).firstMatch(said)
      case final m?) {
    return name(about(m[1]), m[2]!);
  }
  return null;
}

const _notWallet = r'(?:,?\s+(?:not|bukan)\s+.+)?';

const _periods = {
  'today|tonight|hari ini|hari ni': 0,
  'yesterday|semalam|last night': 1,
  'this week|minggu (?:ini|ni)': 2,
  'last week|minggu (?:lepas|lalu)': 3,
  'this month|bulan (?:ini|ni)': 4,
  'last month|bulan (?:lepas|lalu)': 5,
  'this year|tahun (?:ini|ni)': 6,
};

const _monthWords =
    '(?:jan|feb|mar|mac|apr|may|mei|jun|jul|aug|ogos|sep|oct|okt|nov|dec|dis)[a-z]*';
const _dayWords =
    r'monday|tuesday|wednesday|thursday|friday|saturday|sunday|isnin|selasa|rabu|khamis|jumaat|sabtu|ahad';

/// The days that a question names, such as "last friday", "2 days ago", "on 23
/// December" or "last weekend", and the question without them.
({DateTime from, DateTime until, String rest})? _readTime(
  String said,
  DateTime now,
) {
  DateTime day(int back) => DateTime(now.year, now.month, now.day - back);
  final text = ' $said ';
  String without(Match m) => _tidy(text.replaceRange(m.start, m.end, ' '));
  if (_re(
        r'\s(?:(?:in|for|over|during) )?(?:the )?(?:last|past) (\d{1,3}) days(?=\s)',
      ).firstMatch(text)
      case final m? when int.parse(m[1]!) > 0) {
    return (from: day(int.parse(m[1]!) - 1), until: day(0), rest: without(m));
  }
  if (_re(
        r'\s(?:(?:on|over|during|for) )?(?:the )?(?:(this|last|past) )?(?:weekend|hujung minggu)(?: (ini|ni|lepas|lalu))?(?=\s)',
      ).firstMatch(text)
      case final m?) {
    // On a weekend, "this" one runs. Else it is the one that was.
    final last = _re('last|lepas|lalu').hasMatch('${m[1]} ${m[2]}');
    final runs = now.weekday >= DateTime.saturday;
    final saturday = runs
        ? now.weekday - DateTime.saturday + (last ? 7 : 0)
        : now.weekday + 1;
    return (
      from: day(saturday),
      until: day(max(0, saturday - 1)),
      rest: without(m),
    );
  }
  for (final m in _re(
    r'\s(?:(?:on|pada|for|from|hari) )?(?:the )?('
    r'day before yesterday|'
    r'(?:\d{1,2}|two|three|dua|tiga) (?:days ago|hari (?:lepas|lalu))|'
    '(?:last )?(?:$_dayWords)(?: (?:lepas|lalu))?|'
    '\\d{1,2}(?:st|nd|rd|th|hb)? (?:of )?$_monthWords|$_monthWords \\d{1,2}(?:st|nd|rd|th|hb)?|'
    r'\d{1,2}[/-]\d{1,2}|\d{1,2}(?:st|nd|rd|th|hb))(?=\s)',
  ).allMatches(text)) {
    if (readDay(m[1]!, now) case final one?) {
      return (from: parseDay(one), until: parseDay(one), rest: without(m));
    }
  }
  return null;
}

Order? _readQuestion(
  String said,
  String raw,
  Book book,
  Book personal,
  DateTime now, {
  required bool asks,
}) {
  // "2 days ago" and "23 December" are no money.
  ({DateTime from, DateTime until})? named;
  if (_asks.hasMatch(said)) {
    if (_readTime(said, now) case final time?) {
      said = time.rest;
      named = (from: time.from, until: time.until);
    }
  }
  final money = _hasMoney.hasMatch(said);
  bool has(String words) => _re('\\b(?:$words)\\b').hasMatch(said);

  if (money) {
    final m = _re(
      r'^(?:can i|could i|should i|boleh(?:kah)?(?: tak)?(?: saya| aku)?(?: nak)?|mampu(?: tak| ke)?|'
      r'cukup(?: tak| ke)?(?: duit)?|enough(?: money)?(?: for)?|do i have enough(?: money)?(?: for)?)\s+'
      r'(?:(?:afford|buy|spend|get|pay|beli|belanja|bayar|guna|untuk|to)\s+)*(.+)$',
    ).firstMatch(said);
    if (m == null) return null;
    final read = parseSpend(
      _tidy(m[1]!.replaceAll(_re(r'\b(?:on|for|a|an|the|untuk|new)\b'), ' ')),
      budgets: book.budgets,
      history: book.entries,
    );
    return read.sen == null
        ? null
        : Order(Do.afford, {
            Say.sen: '${read.sen}',
            Say.name: _title(read.name),
            Say.budget: ?read.budget,
          });
  }

  final short = said.split(' ').length <= 4;
  if (_re(
    r'^(?:where (?:did|does|has) (?:all )?my money (?:go|gone)|mana pergi duit (?:aku|saya))$',
  ).hasMatch(said)) {
    said = 'how much did i spend';
    asks = true;
  }
  if (_re(
    r'\b(?:aku|saya) (?:ada )?hutang (?:siapa|berapa)\b',
  ).hasMatch(said)) {
    asks = true;
  }
  if (!asks &&
      !(short &&
          has(
            'budgets?|bajet|today|this month|hari ini|hari ni|bulan ini|bulan ni|left|balance|baki|spent|spending|remaining|unpaid|owes?|total|belum bayar',
          ))) {
    return _help.hasMatch(said) ? const Order(Do.help) : null;
  }

  // The time it is about, and what is left without it.
  var rest = ' $said ';
  DateTime day(int back) => DateTime(now.year, now.month, now.day - back);
  var from = DateTime(now.year, now.month), until = day(0);
  var timed = named != null;
  if (named != null) (:from, :until) = named;
  for (final MapEntry(:key, :value) in _periods.entries) {
    final found = _re('\\s(?:$key)(?=\\s)');
    if (timed || !found.hasMatch(rest)) continue;
    rest = rest.replaceFirst(found, ' ');
    timed = true;
    (from, until) = switch (value) {
      0 => (day(0), day(0)),
      1 => (day(1), day(1)),
      2 => (day(now.weekday - 1), day(0)),
      3 => (day(now.weekday + 6), day(now.weekday)),
      4 => (from, until),
      5 => (
        DateTime(now.year, now.month - 1),
        DateTime(now.year, now.month, 0),
      ),
      _ => (DateTime(now.year), day(0)),
    };
    break;
  }
  if (!timed) {
    for (final m in _re(
      r'\s(?:in|on|for|bulan|pada)\s+(\S+(?:\s\S+)?)',
    ).allMatches(rest)) {
      final word = m[1]!.split(' ').first;
      final month = monthNumber(word);
      if (month != null && m[1] == word) {
        from = DateTime(now.year - (month > now.month ? 1 : 0), month);
        until = DateTime(from.year, month + 1, 0);
      } else if (readDay(m[1]!, now) case final one?) {
        from = until = parseDay(one);
      } else {
        continue;
      }
      timed = true;
      rest = rest.replaceRange(m.start, m.end, ' ');
      break;
    }
  }

  if (has(
    'earn|earned|earnings|income|salary|gaji|pendapatan|get paid|got paid',
  )) {
    return Order(Do.earned, {Say.from: dayKey(from), Say.until: dayKey(until)});
  }
  if (has('owes?|owed|hutang|berhutang')) {
    final mine = has(
      r'do i owe|i owe|i still owe|(?:aku|saya) (?:ada )?hutang|berapa hutang (?:aku|saya)|my debts?',
    );
    final person = _re(
      r'(?:does|did|do|berapa|adakah)\s+(?!i\b|we\b|aku\b|saya\b)(.+?)\s+(?:still )?(?:owe|hutang)|'
      r'owe(?:d)?(?: to)?\s+(?!me\b|us\b)(.+)$|hutang (?:dengan|kat|pada)\s+(.+)$',
    ).firstMatch(said);
    final who = person?[1] ?? person?[2] ?? person?[3];
    return Order(Do.owed, {
      if (mine) Say.mine: '1',
      // Nobody knows who "she" is here.
      if (who != null &&
          !_re(
            r'^(?:dia|he|she|they|him|her|them|orang)(?: (?:lagi|masih|still))*$',
          ).hasMatch(who))
        Say.person: ?readPerson(who),
    });
  }

  /// What is left once the words that only ask are gone.
  final subject = _tidy(
    rest
        .replaceAll(
          _re(
            r"'s\b|\b(?:how|much|many|what|whats|which|where|did|do|does|have|has|is|are|am|was|i|we|"
            r'my|our|me|the|a|an|on|for|in|of|at|from|to|so far|more|punya|still|can|left|remaining|balance|money|'
            r'spent|spend|spending|spends|used|use|cost|bought|buy|total|all|expenses?|budgets?|there|'
            r'show|tell|check|list|see|view|now|right now|got|go|went|most|biggest|highest|largest|expensive|one|thing|things|purchase|purchases|pay|paid|be|any|over|doing|will|survive|'
            r'berapa|brp|apa|siapa|mana|ada|tunjuk(?:kan)?|senarai(?:kan)?|semak|baki|tinggal|lagi|'
            r'jumlah|dah|sudah|sekarang|skrg|saya|aku|kita|kami|untuk|dalam|di|kat|dekat|pada|belanja|habis(?:kan)?|'
            r'guna|beli|duit|wang|yang|je|bajet|kategori|category|ke|tak|bulan|banyak|paling|besar|mahal|barang)\b',
          ),
          ' ',
        )
        .replaceAll(RegExp(r"[^\p{L}\p{N}\s&'\-]", unicode: true), ' '),
  );
  Map<String, String> about() {
    if (subject.isEmpty) return const {};
    final budget = namedBudget(subject, book.budgets);
    if (budget != null) return {Say.budget: budget.id};
    return {Say.unknown: subject};
  }

  /// "What's the weather today?" is about something else.
  bool stranger() =>
      surelyAsks(raw) &&
      !_re(r'^(?:how|berapa)\b').hasMatch(said) &&
      about().containsKey(Say.unknown);

  final spent = has(
    'spent|spend|spending|spends|expenses?|belanja|habis|habiskan|used|bought|beli|cost',
  );
  if (has(r'bills?|bil') &&
      !spent &&
      (has('unpaid|due|pay|paid|belum|bayar') ||
          _re(r'^(?:what|which|any|apa|bil|show|list|ada)\b').hasMatch(said)) &&
      !has('budget|bajet')) {
    return const Order(Do.bills);
  }
  final jar = subject.isEmpty ? null : namedJar(subject, book.openJars);
  if (!spent &&
      (jar != null || has('saved|savings?|jars?|tabung|simpanan|goals?'))) {
    return Order(Do.saved, {if (jar != null) Say.jar: jar.id});
  }
  final wallet = subject.isEmpty
      ? null
      : namedWallet(subject, personal.wallets);
  if (!spent &&
      (wallet != null ||
          has('wallets?|dompet|bank|banks|account|accounts|akaun') ||
          _re(
            r'^how much (?:money )?(?:do i have|have i got|i have)(?: now| in total| altogether)?$|'
            r'^(?:berapa )?duit (?:aku|saya)(?: ada)?(?: berapa)?$|^berapa duit (?:aku|saya)(?: ada)?$',
          ).hasMatch(said))) {
    return Order(Do.wallets, {if (wallet != null) Say.wallet: wallet.id});
  }
  final show =
      subject.isNotEmpty &&
      _re(r'^(?:show|tunjuk|list)\b').hasMatch(said) &&
      book.entries.any(
        (e) =>
            ' ${e.label.toLowerCase()} '.contains(' ${subject.toLowerCase()} '),
      );
  if (spent ||
      show ||
      timed && !has('left|remaining|baki|balance|tinggal|survive|over')) {
    final most = has(
      'most|biggest|highest|largest|most expensive|paling (?:banyak|besar|mahal)',
    );
    if (!spent && !show && !most && stranger()) return null;
    final facts = about();
    final where =
        facts.isEmpty &&
        (has('category|kategori|where|mana') ||
            _re(r'\bmost on$').hasMatch(said));
    return Order(Do.spent, {
      ...facts,
      if (most) Say.most: where ? Say.budget : '1',
      Say.from: dayKey(from),
      Say.until: dayKey(until),
    });
  }
  if (isPlace(subject) && has('balance|baki|left|tinggal|ada|how much')) {
    return Order(Do.wallets, {Say.unknown: subject});
  }
  if (has(
    r'left|remaining|balance|baki|tinggal|lagi|budgets?|bajet|how am i doing|am i over|survive|total',
  )) {
    return stranger() ? null : Order(Do.left, about());
  }
  // "How much for food?"
  if (_re(r'^(?:how much|berapa)\b').hasMatch(said) &&
      about().containsKey(Say.budget)) {
    return Order(Do.left, about());
  }
  return _help.hasMatch(said) ? const Order(Do.help) : null;
}
