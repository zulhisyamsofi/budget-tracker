import 'book.dart';
import 'chat.dart';
import 'language.dart';
import 'models.dart';
import 'spend_parser.dart';

/// What the chat still has to ask about money that isn't a spend.
enum Ask {
  /// In the family space: is it for the person's own records?
  own,

  /// "Allowance 300" can come in or go out.
  inOrOut,

  /// "Pinjam Ali 50" can go both ways.
  direction,
  person,
  amount,

  /// No open debt with this person.
  debt,

  /// More than what is owed.
  tooMuch,

  /// Which wallets it moves between.
  from,
  to,

  /// Which wallet it came into.
  into,
}

/// A chat message about money in, a loan or a move between wallets.
class MoneyMessage {
  const MoneyMessage(
    this.kind, {
    this.sen,
    this.person,
    this.wallet,
    this.to,
    this.label = '',
    this.owed = 0,
    this.ask,
  });
  final Kind kind;
  final int? sen;
  final String? person;

  /// Its wallet. For a move, the one it leaves.
  final String? wallet;
  final String? to;

  /// What money in was for, such as "Salary".
  final String label;

  /// What is still owed, for a payment on a debt or to a pay later wallet. The
  /// name of that wallet is in [person] then.
  final int owed;

  /// The next question, or null when everything is known.
  final Ask? ask;
}

/// Answers given to the chat's questions about one message, by these names.
abstract final class Fact {
  static const sen = 'sen';
  static const person = 'person';
  static const wallet = 'wallet';
  static const to = 'to';

  /// Set once the person agreed to keep it in their own records.
  static const own = 'own';

  /// What an unclear message was: [spend], [income], [lend] or [borrow].
  static const kind = 'as';
  static const spend = 'spend';
  static const income = 'income';
  static const lend = 'lend';
  static const borrow = 'borrow';

  /// The saved spend whose category is asked for, and the one it is in.
  static const fix = 'fix';
  static const from = 'from';
}

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

const _from = r'(?:from|using|via|dari|daripada|guna)';
const _to = r'(?:to|into|ke|kepada)';

final _opening = _re(
  r"^(?:i|i['’]ve|we|we['’]ve|just|have|already|also|saya|aku|kami|dah|sudah|"
  r'baru|baru je|telah)\s+',
);
final _asking = _re(
  r'^(?:what|how|why|when|where|who|which|can|could|should|do|does|did|is|are|'
  r'show|tell|help|apa|berapa|kenapa|bila|siapa|macam|boleh|tolong)\b',
);
final _day = _re(
  r'\b(?:yesterday|semalam|last night|today|tonight|just now|hari ini|tadi)\b',
);

/// Going out for sure, also when the rest says "gaji".
final _paying = _re(r'^(?:paid|pay|paying|bayar|bagi|kasi|beri|gave|give)\b');

const _pay = r'(?:salary|gaji|pay ?check|payday|payroll|wages?|bonus)';
const _comesIn =
    '(?:$_pay|income|pendapatan|commission|komisen|dividends?|dividen|'
    'cashback|claims?(?= (?:from|dari))|refund(?:ed)?|interest earned|(?:side|part[ -]?time) job|freelance|side income|money in|duit masuk)';
const _eitherWay =
    '(?:allowance|elaun|upah|duit raya|ang ?pow|ang ?pau|pocket money|duit poket)';

/// Fine beside "salary". Other words, as in "Salary maid", need a question.
final _besidePay = _re(
  r'\b(?:my|duit|wang|money|for|of|the|this|last|month|half|advance|masuk|in|got|untuk|bulan|'
  r'ini|lepas|saya|jan(?:uary|uari)?|feb(?:ruary|ruari)?|mar(?:ch)?|mac|'
  r'apr(?:il)?|may|mei|june?|jun|july?|julai|aug(?:ust)?|ogos|sept?(?:ember)?|'
  r'oct(?:ober)?|okt(?:ober)?|nov(?:ember)?|dec(?:ember)?|dis(?:ember)?)\b',
);

String _tidy(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

final _cashName = _re(r'\b(?:cash|tunai|purse|dompet)\b');

/// The wallet for notes and coins, going by its name.
Wallet? cashWallet(Iterable<Wallet> wallets) =>
    wallets.where((w) => w.names.any(_cashName.hasMatch)).firstOrNull;

/// Whether a wallet of this name is most likely one to pay back later.
bool soundsLater(String name) => _re(
  r'pay\s?-?later|\batome\b|\bcredit\s?card\b|\bkad kredit\b|\bbnpl\b|'
  r'bayar kemudian',
).hasMatch(name);

/// The wallet that [said] means, such as "my maybank account" or "tunai".
Wallet? namedWallet(String said, Iterable<Wallet> wallets) {
  String plain(String s) => _tidy(
    s
        .toLowerCase()
        .replaceAll(_re(r"touch ['’]?(?:n|and) go"), 'tng')
        .replaceAll(_re(r'^(?:my|the)\s+|\s+(?:account|acc|akaun)$'), ''),
  );
  final name = plain(said);
  if (name.isEmpty) return null;
  Wallet? only(Iterable<Wallet> found) =>
      found.length == 1 ? found.single : null;
  // "shopeepaylater" and "Shopee Pay Later" are the same wallet.
  String joined(String s) => plain(s).replaceAll(' ', '');
  return wallets
          .where((w) => w.names.any((n) => plain(n) == name))
          .firstOrNull ??
      only(
        wallets.where((w) => w.names.any((n) => joined(n) == joined(said))),
      ) ??
      only(
        wallets.where(
          (w) => name.length > 2 && plain(w.name).split(' ').first == name,
        ),
      ) ??
      (_re('^(?:cash|tunai|duit tunai)\$').hasMatch(name)
          ? cashWallet(wallets)
          : null) ??
      (name == 'bank'
          ? only(
              wallets.where(
                (w) => !w.later && !w.names.any(_cashName.hasMatch),
              ),
            )
          : null);
}

/// The amount in an answer such as "50", "RM 50" or "5k".
int? readAmount(String text) {
  final read = parseSpend(_thousands(text));
  return read.name.isEmpty && read.sen != 0 ? read.sen : null;
}

String _thousands(String text) => text.replaceAllMapped(
  _re(r'(?<![\w.,])(rm\s*)?(\d+(?:\.\d{1,2})?)k\b'),
  (m) => '${m[1] ?? ''}${(double.parse(m[2]!) * 1000).round()}',
);

/// The name in "to Ali for lunch". Null when it is no name.
String? readPerson(String text) {
  var name = _tidy(text);
  if (_re(
        '(?:^|\\s)(?:to|kepada|kat|dekat|dengan|with)\\s+(.+)\$',
      ).firstMatch(name)
      case final to?) {
    name = to[1]!;
  }
  name = _tidy(
    name
        .replaceAll(_re(r'\s+(?:for|untuk|sebab|because)\s.*$'), '')
        .replaceAll(
          _re(
            r'\b(?:some|money|duit|wang|cash|tunai|from|dari|daripada|back|'
            r'balik|it was|it’s|my|me|him|her|them)\b',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'[.!?,;]+(?=\s|$)'), ''),
  );
  if (name.isEmpty || name.split(' ').length > 4) return null;
  return name == name.toLowerCase()
      ? name
            .split(' ')
            .map((w) => w[0].toUpperCase() + w.substring(1))
            .join(' ')
      : name;
}

/// [lost] is for a place that is no wallet here, such as "cimb", so nothing is
/// guessed.
typedef _Move = ({Wallet? from, Wallet? to, bool cashOut, bool lost});

/// Banks, e-wallets and other places where people keep money.
final _place = _re(
  r'^(?:my )?(?:maybank2?u?|mae|cimb|rhb|bsn|ambank|public bank|hong leong|hlb|bank islam|bank rakyat|affin|alliance(?: bank)?|'
  r'uob|ocbc|hsbc|gx ?bank|aeon bank|boost(?: bank)?|bigpay|big pay|tng|touch ?.?n ?go|grab ?pay|shopee ?pay|e-?wallet|bank|asb|tabung haji|'
  r'(?:savings?|current|bank|akaun)(?: account| acc| simpanan| semasa| bank)?|(?:other|another|different|second|2nd) (?:wallet|account|acc|bank)|(?:wallet|dompet|akaun|bank) (?:lain|satu lagi))$',
);

/// Whether [name] is a bank or an e-wallet, also when it is no wallet here.
bool isPlace(String name) => name != 'bank' && _place.hasMatch(name);

/// Reads "withdrew from maybank" and the like. Null when it is something else.
_Move? _readMove(String text, List<Wallet> wallets) {
  final cash = cashWallet(wallets);
  final atm = _re(r'\batm\b').hasMatch(text);
  // "At the ATM" says nothing more.
  final said = _tidy(
    text
        .replaceAll(RegExp('\\s*(?:->|=>|→|\u{27a1}\u{fe0f}?)\\s*'), ' to ')
        .replaceAll(
          _re(
            r'(?<=\s)(?:(?:from|at|kat|di|dekat|dari)\s+(?:the\s+)?atm\b.*|atm)$',
          ),
          '',
        ),
  );
  if (_re('^(.+?)\\s+$_to\\s+(.+)\$').firstMatch(said) case final m?) {
    final a = namedWallet(m[1]!, wallets), b = namedWallet(m[2]!, wallets);
    if (a != null && b != null && a != b) {
      return (from: a, to: b, cashOut: false, lost: false);
    }
    // "Cash to tng", without a wallet for TNG.
    if ((a != null || _place.hasMatch(m[1]!)) &&
        (b != null || _place.hasMatch(m[2]!)) &&
        (a == null || b == null)) {
      return (from: a, to: b, cashOut: false, lost: true);
    }
  }

  // "Move bank to cash", "transfer between wallets"
  if (_re(
        '^(?:transfer(?:red)?|moved?|shift|pindah(?:kan)?|alih(?:kan)?|tukar(?:kan)?)\\s+(?:from\\s+|dari\\s+)?(.+?)\\s+$_to\\s+(.+)\$',
      ).firstMatch(said)
      case final m?) {
    final a = namedWallet(m[1]!, wallets), b = namedWallet(m[2]!, wallets);
    if (a != null && b != null && a != b) {
      return (from: a, to: b, cashOut: false, lost: false);
    }
  }
  if (_re(
    r'^(?:transfer|move|pindah(?:kan)?|alih(?:kan)?) (?:between|antara) (?:my )?(?:wallets?|accounts?|dompet|akaun)$',
  ).hasMatch(said)) {
    return (from: null, to: null, cashOut: false, lost: true);
  }

  /// Takes the wallets out of the words after the verb.
  ({String? from, String? to, String rest}) split(String tail) {
    String? from, to;
    var rest = ' $tail ';
    String? take(String word, String other) {
      final m = _re(
        '\\s$word\\s+(.+?)(?=\\s$other\\s|\\s*\$)',
      ).firstMatch(rest);
      if (m == null) return null;
      rest = rest.replaceRange(m.start, m.end, ' ');
      return m[1];
    }

    from = take(_from, _to);
    to = take('(?:$_to|in)', _from);
    rest = _tidy(
      rest.replaceAll(_re(r'\b(?:some|money|duit|wang|out|my|the)\b'), ' '),
    );
    return (from: from, to: to, rest: rest);
  }

  Wallet? find(String? name) =>
      name == null ? null : namedWallet(name, wallets);
  bool isCash(String text) => _re(r'^(?:cash|tunai)$').hasMatch(text);

  if (_re(
        r'^(?:withdr(?:e|a)wn?|withdrawal|cash(?:ed)? ?out|atm|cucuk|keluarkan|'
        r'(?:keluar|ambil|took out|take out)(?= (?:duit|cash|tunai|money|wang|dari bank|from (?:the )?bank)\b)|keluar(?=\s*$))'
        r'\b(.*)$',
      ).firstMatch(said)
      case final m?) {
    if (_re(r'^keluar\s*$').hasMatch(said) && !atm) return null;
    final part = split(m[1]!);
    final bare = isCash(part.rest) || part.rest.isEmpty
        ? null
        : find(part.rest);
    if (!isCash(part.rest) && part.rest.isNotEmpty && bare == null) return null;
    // "Ambil duit dari Ali" is a person. A bank with no wallet gets asked.
    if (_re('^ambil').hasMatch(said) &&
        part.from != null &&
        find(part.from) == null) {
      return null;
    }
    final from = find(part.from) ?? bare;
    return (
      from: from == cash ? null : from,
      to: cash,
      cashOut: true,
      lost: false,
    );
  }

  if (_re(
        r'^(?:bank(?:ed)? ?in|deposited|cash(?:ed)? ?in|'
        r'(?:deposit|masukkan)(?= (?:duit|cash|tunai|money|wang|to|into|in|ke)\b))'
        r'\b(.*)$',
      ).firstMatch(said)
      case final m?) {
    final part = split(m[1]!);
    final name = part.to ?? (isCash(part.rest) ? '' : part.rest);
    final to = find(name);
    if (name.isNotEmpty && to == null) return null;
    final others = wallets.where((w) => w != cash && !w.later);
    return (
      from: find(part.from) ?? cash,
      to: to ?? (others.length == 1 ? others.single : null),
      cashOut: false,
      lost: false,
    );
  }

  if (_re(
        r'^(?:transfer(?:red)?|moved?|shift(?:ed)?|pindah(?:kan)?|alih(?:kan)?|(?:tukar(?:kan)?|send|sent|hantar)(?=\b.*\b(?:to|ke|into)\b))\b(.*)$',
      ).firstMatch(said)
      case final m?) {
    final part = split(m[1]!);
    if (part.rest.isNotEmpty && !isCash(part.rest)) return null;
    final from = find(part.from), to = find(part.to);
    bool place(String? name) => name == null || _place.hasMatch(name);
    if ((part.from != null && from == null || part.to != null && to == null) &&
        (from != null || place(part.from)) &&
        (to != null || place(part.to))) {
      return (
        from: from ?? (isCash(part.rest) && to != cash ? cash : null),
        to: to,
        cashOut: false,
        lost: true,
      );
    }
    // Someone else's name, so it is no move between wallets.
    if (part.from != null && from == null) return null;
    if (part.to != null && to == null) return null;
    return (
      from: from ?? (isCash(part.rest) && to != cash ? cash : null),
      to: to,
      cashOut: false,
      lost: false,
    );
  }

  // "Paid Shopee PayLater 50". The spends were counted when they were made, so
  // paying for them is no spend.
  if ((_re(
            r'^(?:paid|pay|paying|repaid|repay|settled?|bayar|langsaikan)'
            r'(?:\s+(?:back|off|up|balik|hutang|duit))?(?=\s)(.*)$',
          ).firstMatch(said) ??
          _re(
            '^((?!$_from\\s).+)\\s+(?:paid|bayar|bill|bil|payment)\$',
          ).firstMatch(said) ??
          _re(r'^(?:bill|bil|payment|bayaran)\b(.*)$').firstMatch(said))
      case final m?) {
    final part = split(
      m[1]!.replaceAll(
        _re(r'\s+(?:back|balik)(?=\s|$)|\b(?:bills?|bil|payment|hutang)\b'),
        ' ',
      ),
    );
    final to = part.rest.isEmpty ? find(part.to) : find(part.rest);
    if (to != null && to.later) {
      return (from: find(part.from), to: to, cashOut: false, lost: false);
    }
  }

  const topUp = r'(?:top(?:ped)? ?up|reload(?:ed)?|tambah nilai)';
  final after = _re('^$topUp\\b(.*)\$').firstMatch(said)?[1];
  final before = _re('^(.+?)\\s+$topUp(\\s+$_from\\s.+)?\$').firstMatch(said);
  if (after ?? (before == null ? null : '${before[1]} ${before[2] ?? ''}')
      case final tail?) {
    final part = split(tail);
    final to = find(part.to ?? part.rest);
    // "Top up Boost from Maybank", without a wallet for Boost
    if (to == null &&
        find(part.from) != null &&
        _place.hasMatch(part.to ?? part.rest)) {
      return (from: find(part.from), to: null, cashOut: false, lost: true);
    }
    if (to == null || to == cash) return null;
    return (from: find(part.from), to: to, cashOut: false, lost: false);
  }
  return null;
}

/// Reads a message such as "Salary 5000", "Lent Ali 50", "Mei paid me back 20"
/// or "Withdrew 200", in English or Malay. Null when it is not about money in,
/// a loan or a move, so that it is read as a spend.
///
/// [book] is the person's own. [spends] are records whose names are known to be
/// spends. [facts] are the answers so far, see [Fact].
MoneyMessage? readMoney(
  String text,
  Book book, {
  Iterable<Entry> spends = const [],
  Map<String, String> facts = const {},
}) {
  final as = facts[Fact.kind];
  if (as == Fact.spend || text.trim().endsWith('?')) return null;
  final wallets = book.wallets;
  final plain = _tidy(
    _thousands(text)
        .replaceAllMapped(
          _re(r'(?<![\w.,])(\d[\d,.]*)\s*(?:ringgit|rm|myr)\b(?!\s*\d)'),
          (m) => 'RM${m[1]}',
        )
        .replaceAll(RegExp(r'[.!,;]+(?=\s|$)'), '')
        .replaceAll(_day, ' '),
  );
  final read = parseSpend(plain);
  final sen =
      int.tryParse(facts[Fact.sen] ?? '') ?? (read.sen == 0 ? null : read.sen);
  var said = read.name;
  while (_opening.hasMatch(said)) {
    said = said.replaceFirst(_opening, '');
  }
  said = _tidy(said.replaceAll(_re(r'\s(?:dah|sudah|already)(?=\s)'), ' '));
  if (said.isEmpty || sen == null && _asking.hasMatch(said)) return null;
  // What they chose before for the same words goes first.
  String like(String s) => _tidy(s.toLowerCase());
  bool isLabel(Entry e) => like(e.label) == like(said);
  if (as == null &&
      (spends.any((e) => e.kind == Kind.spend && isLabel(e)) ||
          book.bills.any((b) => like(b.name) == like(said)) ||
          book.budgets.any((b) => like(b.name) == like(said)))) {
    return null;
  }

  final picked = book.wallet(facts[Fact.wallet])?.id;

  // Moves come first, because they name wallets.
  if (_readMove(said, wallets) case final move?) {
    var from = picked ?? move.from?.id;
    var to = book.wallet(facts[Fact.to])?.id ?? move.to?.id;
    if (from == to) from = null;
    // Money that is still owed is never the one to guess.
    Iterable<Wallet> but(String? id) =>
        book.ownWallets.where((w) => w.id != id);
    if (move.lost) {
      // It is asked.
    } else if (from == null && to != null) {
      from = but(to).length == 1
          ? but(to).single.id
          // The same way as the last time.
          : book.entries
                .where((e) => e.kind == Kind.move && e.to == to)
                .lastOrNull
                ?.wallet;
    } else if (from == null && move.cashOut && wallets.length == 1) {
      from = wallets.single.id;
    }
    // With no wallet for cash, any other one would be a guess.
    if (!move.lost &&
        to == null &&
        from != null &&
        !move.cashOut &&
        but(from).length == 1) {
      to = but(from).single.id;
    }
    final into = book.wallet(to);
    return MoneyMessage(
      Kind.move,
      sen: sen,
      person: into != null && into.later ? into.name : null,
      owed: into == null ? 0 : book.owedOn(into),
      wallet: from,
      to: to,
      ask: sen == null
          ? Ask.amount
          : from == null
          ? Ask.from
          : to == null
          ? Ask.to
          : null,
    );
  }

  final paid = takeWallet(said, wallets);
  final wallet = picked ?? paid.wallet;
  final whole = said;
  said = _tidy(
    paid.text.replaceAll(_re('\\s+(?:$_to|$_from|in|dalam)\\s*\$'), ''),
  );

  MoneyMessage loan(Kind kind, String who, {bool unsure = false}) {
    final person = facts[Fact.person] ?? readPerson(who);
    final known = person == null
        ? null
        : book.debts
              .where((d) => like(d.person) == like(person))
              .lastOrNull
              ?.person;
    return MoneyMessage(
      as == Fact.lend
          ? Kind.lend
          : as == Fact.borrow
          ? Kind.borrow
          : kind,
      sen: sen,
      person: known ?? person,
      wallet: wallet,
      ask: unsure && as == null
          ? Ask.direction
          : person == null
          ? Ask.person
          : sen == null
          ? Ask.amount
          : null,
    );
  }

  int owedBy(String person, bool toMe) => book
      .debtsWith(person, toMe: toMe)
      .fold(0, (sum, d) => sum + book.owed(d));

  /// A payment on a debt. When not [sure], only someone with an open debt
  /// makes it one.
  MoneyMessage? payment(Kind kind, String who, {required bool sure}) {
    final person = facts[Fact.person] ?? readPerson(who);
    if (person == null) return null;
    final toMe = kind == Kind.paidBack;
    final owed = owedBy(person, toMe);
    if (owed == 0 && !sure) return null;
    return MoneyMessage(
      kind,
      sen: sen,
      person: book.debtsWith(person, toMe: toMe).firstOrNull?.person ?? person,
      wallet: wallet,
      owed: owed,
      ask: owed == 0
          ? Ask.debt
          : sen == null
          ? Ask.amount
          : sen > owed
          ? Ask.tooMuch
          : null,
    );
  }

  MoneyMessage income(String label, {bool unsure = false}) {
    final name = _tidy(label).replaceFirst(_re(r'^my\s+'), '');
    final before = book.entries.where((e) => e.kind == Kind.income).toList();
    bool same(Entry e) => like(e.label) == like(name);
    final into =
        wallet ??
        (book.ownWallets.length == 1
            ? book.ownWallets.single.id
            : (before.where(same).lastOrNull ?? before.lastOrNull)?.wallet);
    return MoneyMessage(
      Kind.income,
      sen: sen,
      wallet: into,
      label: name.isEmpty ? '' : name[0].toUpperCase() + name.substring(1),
      ask: unsure && as == null && !before.any(same)
          ? Ask.inOrOut
          : sen == null
          ? Ask.amount
          : into == null
          ? Ask.into
          : null,
    );
  }

  if (as == Fact.income) {
    return income(
      _re('^(?:got|received|terima|dapat)\\s+').hasMatch(said)
          ? said.substring(said.indexOf(' ') + 1)
          : facts[Fact.person] != null
          ? tr('From {from}', {'from': facts[Fact.person]!})
          : said,
    );
  }

  String? found(String pattern) {
    final m = _re('^(?:$pattern)\$').firstMatch(said);
    return m == null
        ? null
        : [for (var i = 1; i <= m.groupCount; i++) ?m[i]].firstOrNull ?? '';
  }

  // Paying back, before "hutang" and "borrowed" are read as a new loan.
  if (found(
        r'(?:paid|pay|paying) (.+?) back|bayar (.+?) balik|'
        r'(?:paid back|pay back|payback|repaid|repay|bayar balik|bayar hutang|settle hutang|langsaikan hutang|clear hutang)'
        r'(?: (?:to|kepada|kat))? (.+)',
      )
      case final who?) {
    return payment(Kind.payBack, who, sure: true);
  }
  if (found(
        r'(?:paid|pay|bayar|gave|returned?|settled?(?: up)?(?: with)?|'
        r'pulangkan|langsaikan(?: hutang)?|transferred|transfer(?: duit)?)'
        r'(?: to)? (.+)',
      )
      case final who?) {
    if (payment(Kind.payBack, who, sure: false) case final back?) return back;
  }
  if (found(
        r'(.+?) (?:paid|pays|pay)(?: me| us)? back(?: (?:me|us))?|'
        r'(.+?) (?:bayar|pulangkan)(?: (?:saya|aku))? (?:balik|hutang|duit)|'
        r'(?:got|received)(?: money)? back from (.+)',
      )
      case final who?) {
    return payment(Kind.paidBack, who, sure: true);
  }
  if (found(
        r'(.+?) (?:paid|pays|bayar|returned|settled|pulangkan)'
        r'(?: (?:me|us|up|saya|aku))?|'
        r'(?:got|received|terima|dapat)(?: money| duit)? '
        r'(?:from|dari|daripada) (.+)',
      )
      case final who?) {
    if (payment(Kind.paidBack, who, sure: false) case final back?) return back;
  }

  // Loans.
  const lend =
      '(?:lent|lend|loaned|fronted(?: for)?|pinjamkan|(?:bagi|kasi|beri) pinjam(?: (?:kat|kepada|'
      'dekat))?)';
  if (found('$lend(?: (.+))?|(?:bagi|kasi|beri) (.+?) pinjam')
      case final who?) {
    return loan(Kind.lend, who);
  }
  if (found(
        '(.+?) (?:lent|loaned|pinjamkan)(?: to)? (?:me|us|saya|aku)|'
        '(.+?) (?:bagi|kasi) (?:saya |aku )?pinjam',
      )
      case final who?) {
    return loan(Kind.borrow, who);
  }
  if (found('(?:borrow(?:ed)?|owe)(?: (.+))?') case final who?) {
    // "Borrowed 50 from Cash" took the wallet for the person.
    return loan(Kind.borrow, who);
  }
  if (found('pinjam (?:duit )?(?:dari|daripada|dengan|from) (.+)')
      case final who?) {
    return loan(Kind.borrow, who);
  }
  // "Aku hutang Mei 40"
  if (_re(
    r'^\s*(?:aku|saya|i) (?:dah |ada |just )*(?:hutang|berhutang|pinjam)\b',
  ).hasMatch(text)) {
    if (found(
          '(?:pinjam|hutang|berhutang)(?: (?:dengan|kat|dekat|duit))*(?: (.+))?',
        )
        case final who?) {
      return loan(Kind.borrow, who);
    }
  }
  if (found('(?:pinjam|hutang)(?: (.+))?') case final who?) {
    return loan(Kind.lend, who, unsure: true);
  }
  if (found(
        '(.+?) (?:borrow(?:ed|s)?|owes?|hutang|berhutang|pinjam)(?: money| duit)?'
        '(?: (?:from )?(?:me|us|saya|aku))?',
      )
      case final who?) {
    return loan(Kind.lend, who);
  }

  // Money in.
  if (_paying.hasMatch(said) ||
      _re(r'\b(?:income tax|cukai)\b').hasMatch(said)) {
    return null;
  }
  if (found('got paid|dapat gaji|gaji masuk') != null) {
    return income(_re('gaji').hasMatch(said) ? 'Gaji' : 'Salary');
  }
  // "Mak bagi 100"
  if (found(
        r'((?:mak|mama|mum|mom|ibu|abah|ayah|papa|dad|father|mother|nenek|atuk|tok|abang|kakak|kak|adik|suami|isteri|husband|wife|hubby|boss?|majikan)(?: (?:aku|saya))?) (?:bagi|kasi|beri|gave|hulur)(?: (?:duit|money|cash|me|aku|saya))*',
      )
      case final who?) {
    return income(tr('From {from}', {'from': readPerson(who) ?? who}));
  }
  if (found(r'(.+?) (?:paid|gave) (?:me|us)') case final who?) {
    return income(tr('From {from}', {'from': readPerson(who) ?? who}));
  }
  if (found(
        r'(?:got|received|terima|dapat)(?: money| duit)? '
        r'(?:from|dari|daripada) (.+)',
      )
      case final who?) {
    return income(tr('From {from}', {'from': who}));
  }
  if (found('received|terima|dapat(?: duit)?|money in|duit masuk') != null) {
    // "Received 100 from Cash" leaves only the verb.
    return income('');
  }
  final got = _re('^(?:got|received|terima|dapat)\\s+').firstMatch(whole);
  final name = got == null
      ? said
      : said.replaceFirst(_re('^(?:got|received|terima|dapat)\\s+'), '');
  if (_re('\\b$_comesIn\\b').hasMatch(name)) {
    // "Salary maid 800" is most likely what the maid gets.
    final pay = _re('\\b$_pay\\b');
    final rest = _tidy(name.replaceAll(pay, ' ').replaceAll(_besidePay, ' '));
    return income(
      name,
      unsure:
          got == null &&
          pay.hasMatch(name) &&
          rest.isNotEmpty &&
          !_re('^$_from\\s').hasMatch(rest),
    );
  }
  if (found(
        r'made (?:from |by )?(?:selling|jual) (.+)|made (?:from|by) (.+)|'
        r'(?:hasil|untung|profit|proceeds)(?: (?:from|dari|jual|jualan|selling|of))* (.+)',
      )
      case final what?) {
    return income(what);
  }
  if (_re('\\b$_eitherWay\\b').hasMatch(name)) {
    return income(
      name,
      unsure:
          got == null &&
          !_re('\\s(?:$_from|into|masuk)(?:\\s|\$)').hasMatch(whole),
    );
  }
  if (found(r'(?:sold|jual) .+') != null) return income(name);
  if (found(r'(.+) (?:earned|dapat|received)|(?:earned|earn)(?: from)? (.+)')
      case final what?) {
    return income(what);
  }
  if (found('masuk duit|earned') != null) return income('');
  return null;
}
