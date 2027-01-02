import 'dart:convert';

import 'book.dart';
import 'clean.dart';
import 'casual.dart';
import 'controller.dart';
import 'correction.dart';
import 'days.dart';
import 'everyday.dart';
import 'language.dart';
import 'models.dart';
import 'money.dart';
import 'money_parser.dart';
import 'orders.dart';
import 'small_talk.dart' show readNumber;
import 'spend_parser.dart';

/// What a message leaves out. The chat asks for these in this order.
enum Missing { amount, name, bill, budget }

/// A chat message as a spend, as far as it can be read.
class Message {
  const Message({
    this.sen,
    this.name = '',
    this.budget,
    this.suggest,
    this.wallet,
    this.yesterday = false,
    this.talk = false,
  });
  final int? sen;
  final String name;
  final String? budget, wallet;

  /// The usual category it belongs to, when the person has none like it.
  final String? suggest;
  final bool yesterday;

  /// Whether it says what kind of spend it is.
  bool get known => budget != null || suggest != null;

  /// No amount, and nothing in it that sounds like a spend, such as "hello".
  final bool talk;

  Missing? get missing => sen == null
      ? Missing.amount
      : name.isEmpty
      ? budget == billsBudget
            ? Missing.bill
            : Missing.name
      : budget == null
      ? Missing.budget
      : null;
}

/// A message that isn't saved yet, because something is missing.
class Waiting {
  const Waiting(
    this.text,
    this.day, {
    this.at,
    this.tried,
    this.facts = const {},
  });
  final String text;

  /// The day it was about when it was written.
  final String day;

  /// When it was sent, in milliseconds. Null for one from before this was kept.
  final int? at;

  /// The last answer that was not a category or a wallet.
  final String? tried;

  /// What the answers so far said, see [Fact].
  final Map<String, String> facts;

  /// The day it was sent, which is where it stands in the talk.
  String get sentDay => switch (writtenAt(at ?? 0)) {
    final sent? => dayKey(sent),
    null => day,
  };

  /// Whether something from [day] that was written [at] comes after it.
  bool isBefore(String day, int at) => switch (day.compareTo(sentDay)) {
    0 => at > (this.at ?? 0),
    final days => days > 0,
  };

  /// It is about the category of a spend that is saved already.
  bool get fixes => facts.containsKey(Fact.fix);
}

/// Said around a spend, but not part of its name.
const _chatter = {
  ...{'i', 'i’ve', "i've", 'ive', 'we', 'just', 'have', 'had', 'spent'},
  ...{'spend', 'paid', 'pay', 'bought', 'buy', 'got', 'used', 'for', 'on'},
  ...{'at', 'a', 'an', 'the', 'some', 'it', 'its', "it's", 'it’s', 'was'},
  ...{'is', 'about', 'around', 'to', 'beli', 'bayar', 'untuk', 'saya'},
  ...{'aku', 'kami', 'kita', 'dah', 'sudah', 'telah', 'belanja', 'habis'},
  ...{'guna', 'pakai', 'sebanyak', 'dekat', 'kat', 'di', 'pada', 'tu', 'ni'},
  ...{'itu', 'ini', 'je', 'sahaja', 'kena', 'nak'},
};

final _adding = RegExp(
  r'^\s*(?:add|record|catat(?:kan)?|rekod(?:kan)?|tambah(?!\s+(?:nilai|angin)\b))\s+(?=\S)',
  caseSensitive: false,
);

final _otherDay = RegExp(
  r'\b(yesterday|malam semalam|malam tadi|semalam|last night)\b',
  caseSensitive: false,
);
final _sameDay = RegExp(
  r'\b(today|tonight|just now|hari ini|hari ni|(?:pagi |tengah hari |petang )?tadi|malam ini|malam ni)\b',
  caseSensitive: false,
);
final _moneyWord = RegExp(
  r'(?<![\w.,])(\d[\d,.]*)\s*(?:ringgit|rm|myr|bucks|hengg?[ei]t)\b(?!\s*\d)',
  caseSensitive: false,
);
final _question = RegExp(
  r'\?\s*$|^(what|how|why|when|where|who|which|can|could|do|does|did|is|are|'
  r'show|tell|help|apa|berapa|kenapa|bila|siapa|macam|bagaimana|mana|adakah|apakah|tunjuk|boleh|tolong)\s',
  caseSensitive: false,
);

/// "Beli barang" is a spend, whatever it was.
final _bought = RegExp(
  r'^(?:(?:i|aku|saya|just|baru|dah|tadi)\s+)*(?:beli|bought|purchased)(?:\s+\p{L}{2,}){1,4}$',
  caseSensitive: false,
  unicode: true,
);

final _cancel = RegExp(
  r'^(cancel|never ?mind|forget it|skip|no|batal|batalkan|tak jadi|tak payah|tak|tidak|lupakan)[.!]*$',
  caseSensitive: false,
);

/// Banks and e-wallets that people name, also when their wallet in the app is
/// just called "Bank".
const _banks = [
  ...['maybank', 'mae', 'cimb', 'rhb', 'bsn', 'ambank', 'public bank'],
  ...['hong leong', 'bank islam', 'bank rakyat', 'affin', 'alliance bank'],
  ...['uob', 'ocbc', 'hsbc', 'gxbank', 'tng', "touch 'n go", 'touch n go'],
  ...['grabpay', 'boost', 'shopeepay', 'shopee paylater', 'spaylater'],
  ...['grab paylater', 'tiktok paylater', 'paylater', 'atome'],
];

/// Takes the wallet out of a message, such as the "cash" in "Lunch 18 cash".
///
/// A name counts at the end, after a word such as "from", or as the whole
/// message. The family sees the message but must not see the wallet, so when
/// [private] a wallet's name goes wherever it is, and so do known banks.
({String text, String? wallet}) takeWallet(
  String text,
  Iterable<Wallet> wallets, {
  bool private = false,
}) {
  const by =
      r'(?:(?:paid|using|with|from|by|via|bayar|guna|pakai|dengan|dari|daripada|'
      r'melalui)\s+)+(?:my\s+|duit\s+)?';
  const money = r'(?:rm\s*)?[\d.,]*';
  String? without(String name, {bool anywhere = false}) {
    if (name.trim().isEmpty) return null;
    // "shopeepaylater" and "Shopee Pay Later" are the same wallet.
    final n = name
        .trim()
        .replaceAll(RegExp(r'pay\s?later', caseSensitive: false), 'pay later')
        .split(RegExp(r'\s+'))
        .map(RegExp.escape)
        .join(r'\s*');
    for (final said in [
      '(?<=^|\\s)$by$n(?=\\s|\$)',
      '(?<=^|\\s)$n(?=\\s*$money\$)',
      if (anywhere) '(?<=^|\\s)$n(?=\\s|\$)',
    ]) {
      final found = RegExp(said, caseSensitive: false);
      if (found.hasMatch(text)) {
        return text
            .replaceAll(found, ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
      }
    }
    return null;
  }

  String? wallet;
  final all = wallets.toList()
    ..sort((a, b) => b.name.length.compareTo(a.name.length));
  for (final w in all) {
    for (final name in w.names) {
      if (without(name, anywhere: private) case final rest?) {
        text = rest;
        wallet ??= w.id;
        if (!private) return (text: text, wallet: wallet);
      }
    }
  }
  // "maybank" is enough for the wallet "Maybank Savings".
  final short = <String, List<Wallet>>{};
  for (final w in all) {
    final first = w.name.trim().toLowerCase().split(' ').first;
    if (first.length > 3) (short[first] ??= []).add(w);
  }
  for (final MapEntry(:key, :value) in short.entries) {
    if (without(key) case final rest?) {
      text = rest;
      if (value.length == 1) wallet ??= value.single.id;
    }
  }
  if (private) {
    for (final bank in _banks) {
      text = without(bank) ?? text;
    }
  }
  return (text: text, wallet: wallet);
}

/// Reads a message such as "I spent RM 18 on lunch yesterday, from Cash".
///
/// [private] is for the family space, see [takeWallet].
Message readMessage(
  String text,
  Book book,
  Iterable<Wallet> wallets, {
  bool private = false,
}) {
  var rest = text
      .replaceAllMapped(_moneyWord, (m) => 'RM${m[1]}')
      .replaceAll(RegExp(r'[.!?,;:]+(?=\s|$)'), '')
      .replaceAll(RegExp(r'\s[-–—=]+(?=\s|$)'), '');
  final yesterday = _otherDay.hasMatch(rest);
  rest = rest.replaceAll(_otherDay, ' ').replaceAll(_sameDay, ' ').trim();

  ParsedSpend parse(String text) => parseSpend(
    text,
    bills: book.bills,
    budgets: book.budgets,
    history: book.entries,
  );
  String strip(String name) {
    // "Add lunch 18" is about lunch. "Tambah nilai" is a top-up.
    final words = name.replaceFirst(_adding, '').split(' ')
      ..removeWhere((w) => w.isEmpty);
    while (words.isNotEmpty && _chatter.contains(words.first.toLowerCase())) {
      words.removeAt(0);
    }
    while (words.isNotEmpty && _chatter.contains(words.last.toLowerCase())) {
      words.removeLast();
    }
    return words.join(' ');
  }

  final paid = takeWallet(rest, wallets, private: private);
  final wallet = paid.wallet;
  rest = paid.text;

  final first = parse(rest);
  final sen = first.sen == 0 ? null : first.sen;
  // Read again without the chatter, so that the name can be recognised.
  var name = strip(first.name);
  final read = parse(sen == null ? name : 'RM${amount(sen)} $name');
  if (read.name.isNotEmpty) name = read.name;
  if (read.budget == billsBudget && read.bill == null) {
    name = name
        .replaceAll(
          RegExp(r'^(bills?|bil)\b|\b(bills?|bil)$', caseSensitive: false),
          '',
        )
        .trim();
  }
  final start = name.split(' ').first;
  if (start.isNotEmpty && start == start.toLowerCase()) {
    name = name[0].toUpperCase() + name.substring(1);
  }
  return Message(
    sen: sen,
    name: name,
    budget: name.isEmpty && read.budget != billsBudget ? null : read.budget,
    suggest: name.isEmpty ? null : read.suggest,
    wallet: wallet,
    yesterday: yesterday,
    talk:
        sen == null &&
        (read.budget == null &&
                read.suggest == null &&
                !_bought.hasMatch(text.trim()) ||
            _question.hasMatch(text.trim())),
  );
}

/// The chat's side of the talk: it saves what it understands, and keeps the
/// rest until its question is answered.
extension Chat on Controller {
  String get _key => shared ? 'waitingFamily' : 'waiting';

  /// Oldest first. Kept with the settings, so closing the app loses nothing.
  List<Waiting> get waiting => [
    for (final w in _saved)
      // Moved or removed somewhere else, so there is nothing left to ask.
      if (!w.fixes || fixing(w) != null) w,
  ];

  /// Whether the talk went on after [w], so that its question is further up.
  bool passed(Waiting w) =>
      notes.any((n) => w.isBefore(n.day, n.at)) || _spentSince(w);

  bool _spentSince(Waiting w) =>
      book.entries.any((e) => w.isBefore(e.day, e.at));

  /// Whether what was just made can still be meant for [w].
  bool fills(Waiting w) => !_spentSince(w);

  /// The spend that [w] asks the right category of.
  Entry? fixing(Waiting w) => book.entries
      .where(
        (e) =>
            e.id == w.facts[Fact.fix] &&
            e.budget == w.facts[Fact.from] &&
            canChange(e),
      )
      .firstOrNull;

  /// My spends, the last one sent first.
  List<Entry> get mySpends {
    final mine = [
      for (final e in book.entries.reversed)
        if (e.kind == Kind.spend && canChange(e)) e,
    ];
    final place = {for (final (i, e) in mine.indexed) e.id: i};
    return mine..sort((a, b) {
      final at = b.at.compareTo(a.at);
      return at != 0 ? at : place[a.id]!.compareTo(place[b.id]!);
    });
  }

  /// The last spend, while its category is still the app's guess.
  String? get guessed {
    final last = mySpends.firstOrNull;
    if (last == null) return null;
    // One question at a time, but one further up is not in the way.
    if (waiting.any((w) => !w.isBefore(last.day, last.at))) return null;
    final id = last.id;
    return asked.contains(id) || settings['fixed'] == id ? null : id;
  }

  /// Asks which category [entry] belongs to. [said] is what the person wrote.
  void askToFix(Entry entry, {String said = '', String? tried}) => _wait([
    for (final w in waiting)
      if (!w.fixes) w,
    Waiting(
      said,
      today,
      at: stamp,
      tried: tried,
      facts: {Fact.fix: entry.id, Fact.from: ?entry.budget},
    ),
  ]);

  /// Moves [entry] to another category. What was asked about it is settled.
  Undo recategorise(Entry entry, String budget) {
    late final Undo undo;
    // So that "undo" takes back this, and not the spend.
    logChange(() {
      undo = spend(
        sen: entry.sen,
        name: entry.label,
        budget: budget,
        wallet: (shared ? walletSide(entry)?.wallet : entry.wallet) ?? '',
        edit: entry,
      );
    });
    _wait([
      for (final w in waiting)
        if (!w.fixes) w,
    ]);
    return undo;
  }

  /// Whether the same words go to the category of [entry] from now on.
  bool remembers(Entry entry) =>
      read('${entry.label} 1').budget == entry.budget;

  List<Waiting> get _saved => [
    if (settings[_key] case final saved? when saved.isNotEmpty)
      for (final w in _list(saved))
        if (w case {
          'text': final String text,
          'day': final String day,
        } when isDay(day))
          Waiting(
            cleanText(text),
            day,
            at: switch (w['at']) {
              final int at => at,
              _ => null,
            },
            tried: switch (w['tried']) {
              final String tried => cleanText(tried),
              _ => null,
            },
            facts: {
              if (w['facts'] case final Map<String, Object?> facts)
                for (final MapEntry(:key, :value) in facts.entries)
                  key: '$value',
            },
          ),
  ];

  /// Nothing when it is damaged. Else the chat could never open again.
  static List<Object?> _list(String saved) {
    try {
      return jsonDecode(saved) as List;
    } catch (_) {
      return const [];
    }
  }

  void _wait(List<Waiting> all) => set(
    _key,
    all.isEmpty
        ? ''
        : jsonEncode([
            for (final w in all)
              {
                'text': w.text,
                'day': w.day,
                'at': ?w.at,
                'tried': ?w.tried,
                if (w.facts.isNotEmpty) 'facts': w.facts,
              },
          ]),
  );

  /// Spends whose category was asked for, so the talk still reads the same.
  Set<String> get asked => (settings['asked'] ?? '').split(',').toSet();

  Message read(String text) =>
      readMessage(text, book, wallets, private: shared);

  Message readWaiting(Waiting w) => read(w.text);

  /// Reads money in, a loan or a move. In the family space it first asks to
  /// keep it apart, because the family must never see it.
  MoneyMessage? readOwn(String text, {Map<String, String> facts = const {}}) {
    final money = readMoney(
      text,
      personal,
      spends: [...personal.entries, if (shared) ...book.entries],
      facts: facts,
    );
    return money != null && shared && facts[Fact.own] == null
        ? MoneyMessage(money.kind, ask: Ask.own)
        : money;
  }

  MoneyMessage? readWaitingOwn(Waiting w) =>
      w.fixes ? null : readOwn(w.text, facts: w.facts);

  /// What [text] answers to the question about [w]. Null when it is no answer.
  Map<String, String>? _answerIn(String text, Waiting w, MoneyMessage money) {
    final said = text.trim().replaceAll(RegExp(r'[.!]+$'), '');
    bool any(String words) =>
        RegExp('\\b(?:$words)\\b', caseSensitive: false).hasMatch(said);
    const spent = 'spend|spent|paid|pay|out|expense|belanja|bayar|keluar';
    final own = readOwn(text);
    switch (money.ask!) {
      case Ask.own:
        return any('yes|ya|yup|yeah|ok|okay|sure|boleh')
            ? const {Fact.own: '1'}
            : null;
      case Ask.amount || Ask.tooMuch:
        final sen = readAmount(said);
        return sen == null ? null : {Fact.sen: '$sen'};
      case _ when read(text).sen != null:
        return null;
      case Ask.inOrOut:
        return any('in|income|received|got|masuk|terima|dapat')
            ? const {Fact.kind: Fact.income}
            : any(spent)
            ? const {Fact.kind: Fact.spend}
            : null;
      case Ask.direction:
        return any('lent|lend|pinjamkan')
            ? const {Fact.kind: Fact.lend}
            : any('borrow|borrowed|pinjam|owe')
            ? const {Fact.kind: Fact.borrow}
            : null;
      case Ask.debt when any(spent):
        return const {Fact.kind: Fact.spend};
      case Ask.person || Ask.debt when own == null:
        final person = readPerson(said);
        return person == null ? null : {Fact.person: person};
      case Ask.person || Ask.debt:
        return null;
      case Ask.from || Ask.to || Ask.into:
        final name = _answerOnly(said);
        final wallet = namedWallet(name, wallets);
        if (wallet == null) return null;
        return {money.ask == Ask.to ? Fact.to : Fact.wallet: wallet.id};
    }
  }

  /// [text] with amounts in digits, and with the name of the person that "she"
  /// is, when the last record was a loan.
  String meant(String text) {
    final open = waiting.lastOrNull;
    final said = withDigits(
      recast(text),
      waited: open != null && !open.fixes || waitsForMoney,
    );
    // A few other things may have been written down since.
    final last = personal.entries.reversed.take(4).where(isLoan).firstOrNull;
    if (last == null) return said;
    final debt = personal.debts.where((d) => d.id == last.debt).firstOrNull;
    if (debt == null || personal.owed(debt) <= 0) return said;
    return aboutThem(
      said,
      person: debt.person,
      toMe: debt.owedToMe,
      owed: personal.owed(debt),
    );
  }

  /// Hears a message. Returns how to undo what it saved on another day, where
  /// the reply is out of sight. [onFixed] hears of a spend that it moved to
  /// another category.
  Undo? say(String text, {void Function(String id, Undo undo)? onFixed}) {
    if (_spendList(text) case final list?) return _hearList(list);
    if (hear(text)) return null;
    text = meant(text);
    // "The 18.60 was petrol" names what was paid.
    if (RegExp(
          r'^(?:the |yang )?((?:rm ?)?\d[\d,.]*) (?:was|is|tu|itu)(?: for| untuk)? (\D+)$',
          caseSensitive: false,
        ).firstMatch(text.trim())
        case final m?) {
      final at = waiting.lastIndexWhere(
        (w) =>
            !w.fixes &&
            readWaitingOwn(w) == null &&
            readWaiting(w).missing == Missing.name &&
            readWaiting(w).sen == parseSen(m[1]!),
      );
      if (at >= 0) {
        final day = waiting[at].day;
        dropWaiting(at);
        return _hear('${m[2]} ${m[1]}', day);
      }
    }
    var all = waiting;
    var last = all.lastOrNull;
    final read = this.read(text);
    void fix(Entry entry, String budget) {
      final undo = recategorise(entry, budget);
      onFixed?.call(entry.id, undo);
    }

    // "Which category?" has its own answers, and "not fun" is one of them.
    final asks =
        last != null &&
        !last.fixes &&
        readWaitingOwn(last) == null &&
        readWaiting(last).missing == Missing.budget &&
        !passed(last);
    if (read.sen == null && !asks) {
      final wrong = readCorrection(text, mySpends, book.budgets, wallets);
      if (wrong != null) {
        // What came before was no spend, and is not what this is about.
        if (last != null && !last.fixes && readWaiting(last).talk) {
          dropWaiting(all.length - 1);
        }
        if (wrong.budget case final budget?) {
          fix(wrong.spend, budget);
        } else {
          askToFix(wrong.spend, said: text.trim(), tried: wrong.tried);
        }
        return null;
      }
    }
    if (last != null && last.fixes) {
      final entry = fixing(last)!;
      if (_cancel.hasMatch(text.trim())) {
        dropWaiting(all.length - 1);
        return null;
      }
      if (read.sen == null && readOwn(text) == null) {
        final budget = parseBudget(text, book.budgets, book.entries);
        if (budget == entry.budget) {
          dropWaiting(all.length - 1);
          return null;
        }
        if (budget != null) {
          fix(entry, budget);
          return null;
        }
        if (!passed(last)) {
          _sentWith(
            last,
            () => askToFix(entry, said: last!.text, tried: text.trim()),
          );
          return null;
        }
      }
      // A new message. The spend stays where it is.
      dropWaiting(all.length - 1);
      all = waiting;
      last = all.lastOrNull;
    }
    if (last != null && passed(last)) {
      if (_hearLate(text, read, last)) return null;
    } else if (last != null) {
      void swap(Waiting to) => _wait([...all.take(all.length - 1), to]);
      // "It was yesterday"
      final money0 = readWaitingOwn(last);
      if (dayOnly(text) case final day? when money0?.ask != Ask.amount) {
        swap(Waiting(last.text, day, at: last.at, facts: last.facts));
        return null;
      }
      if (_completed(last, text, read) case final whole?) {
        dropWaiting(all.length - 1);
        return _sentWith(
          last,
          () => _hear(whole, last!.day, facts: last.facts),
        );
      }
      if (_cancel.hasMatch(text.trim())) {
        dropWaiting(all.length - 1);
        return null;
      }
      final money = readWaitingOwn(last);
      if (money != null) {
        if (_answerIn(text, last, money) case final facts?) {
          return answerOwn(all.length - 1, facts);
        }
        final wallet =
            money.ask == Ask.from ||
            money.ask == Ask.to ||
            money.ask == Ask.into;
        if (wallet && read.sen == null && readOwn(text) == null) {
          swap(
            Waiting(
              last.text,
              last.day,
              at: last.at,
              tried: text.trim(),
              facts: last.facts,
            ),
          );
          return null;
        }
      }
      switch (money == null ? readWaiting(last).missing : null) {
        case _ when readOwn(text)?.sen != null:
        case Missing.amount:
          // Anything but an amount is a new message, and that one was no spend.
          dropWaiting(all.length - 1);
          // "Flowers" may be a spend after all. A whole sentence is not.
          final spend =
              !readWaiting(last).talk ||
              !_question.hasMatch(last.text) &&
                  last.text.split(RegExp(r'\s+')).length <= 2;
          if (spend && read.sen != null && read.name.isEmpty) {
            return _sentWith(
              last,
              () => _hear('${last!.text} $text', last.day),
            );
          }
        case Missing.name || Missing.bill when read.sen == null:
          dropWaiting(all.length - 1);
          return _sentWith(last, () => _hear('$text ${last!.text}', last.day));
        case Missing.budget when read.sen == null:
          final budget = parseBudget(text, book.budgets, book.entries);
          if (budget != null) return answer(all.length - 1, budget);
          swap(
            Waiting(
              last.text,
              last.day,
              at: last.at,
              tried: text.trim(),
              facts: last.facts,
            ),
          );
          return null;
        case _:
      }
    }

    final yesterday = dayKey(DateTime(now.year, now.month, now.day - 1));
    final dated = withoutDay(text, now);
    if (dated != null) text = dated.text;
    final sent = dated?.day ?? (read.yesterday ? yesterday : today);
    text = _spelledOut(text);
    final undos = [for (final part in _parts(text)) ?_hear(part, sent)];
    if (undos.isEmpty) return null;
    return () {
      for (final undo in undos.reversed) {
        undo();
      }
    };
  }

  /// The spends in a list, a line each. Null when [text] is anything else.
  List<String>? _spendList(String text) {
    final lines = listLines(text);
    if (lines == null) return null;
    // "My budgets" above "Food 500"
    final budgets =
        !RegExp(r'\d').hasMatch(lines.first) && _budgets.hasMatch(lines.first);
    lines.removeWhere(isTotal);
    final day = budgets || !isHeading(lines.first)
        ? null
        : headingDay(lines.first);
    lines.removeWhere((l) => isHeading(l) && dayOnly(l) == null);
    if (day != null && (lines.isEmpty || dayOnly(lines.first) == null)) {
      lines.insert(0, day);
    }
    if (budgets && lines.isNotEmpty) {
      lines.removeWhere((l) => !RegExp(r'\d').hasMatch(l));
      return [for (final l in lines) 'budget $l'];
    }
    return lines
                .where((l) => dayOnly(l) == null && (_priced(l) || _noSpend(l)))
                .length <
            2
        ? null
        : lines;
  }

  static final _budgets = RegExp(
    r'\b(?:budgets?|bajet|limits?)\b',
    caseSensitive: false,
  );
  static final _asks = RegExp(
    r'^(?:save|simpan|new|set|undo|delete|padam|buang)\b',
    caseSensitive: false,
  );

  /// A line of a list that is a request, or whose number is no money.
  bool _noSpend(String line) =>
      _budgets.hasMatch(line) ||
      _asks.hasMatch(line) ||
      readNumber(line) != null;

  /// Has a name and an amount.
  bool _priced(String part) {
    if (readOwn(part.trim()) case final own?) {
      return own.sen != null || own.ask == Ask.own;
    }
    final m = read(part);
    return m.sen != null && m.name.isNotEmpty;
  }

  Undo? _hearList(List<String> lines) {
    final last = waiting.lastOrNull;
    // What came before was no spend.
    if (last != null &&
        !last.fixes &&
        readWaitingOwn(last) == null &&
        readWaiting(last).missing == Missing.amount) {
      dropWaiting(waiting.length - 1);
    }
    var day = today;
    final undos = <Undo>[];
    for (final typed in lines) {
      final line = recast(typed);
      if (dayOnly(line) == null && _noSpend(line)) {
        hear(line);
        continue;
      }
      // "Yesterday" above the others is about all of them.
      if (dayOnly(line) case final all?) {
        day = all;
        continue;
      }
      final dated = withoutDay(line, now);
      final sent =
          dated?.day ??
          (read(line).yesterday
              ? dayKey(DateTime(now.year, now.month, now.day - 1))
              : day);
      final text = _spelledOut(withDigits(dated?.text ?? line));
      for (final part in _parts(text)) {
        if (_hear(part, sent) case final undo?) undos.add(undo);
      }
    }
    if (undos.isEmpty) return null;
    return () {
      for (final undo in undos.reversed) {
        undo();
      }
    };
  }

  /// The spends in one line. "Lunch 18, petrol 50" is two, "fish and chips 12"
  /// is one, and "fish and chips 12, petrol 50" is two again.
  List<String> _parts(String text) {
    final cuts = RegExp(
      r',\s+|;|&|\+|\n|(?<=\d)\s*/\s*(?=[a-z])|\s*\|\s*|\s(?:and|then|dan|lepas tu)\s',
      caseSensitive: false,
    ).allMatches(text);
    final parts = <String>[];
    var from = 0, open = 0;
    for (final (start, end) in [
      for (final c in cuts) (c.start, c.end),
      (text.length, text.length),
    ]) {
      // Without an amount it belongs to the next one.
      if (_priced(text.substring(open, start))) {
        parts.add(text.substring(from, start));
        from = end;
      }
      open = end;
    }
    if (parts.length > 2) parts.removeWhere((p) => isTotal(p.trim()));
    final all = parts.length > 1 && from >= text.length
        ? parts
        : _inARow(text) ?? [text];
    return [for (final part in all) _noJoin(part.trim())];
  }

  /// "Dengan teh ais 2" is just the tea.
  String _noJoin(String part) => part.replaceFirst(
    RegExp(
      r'^(?:dengan|dgn|campur|plus|also|juga|and|dan|lepas tu|pastu|then)\s+(?=\D+\d)',
      caseSensitive: false,
    ),
    '',
  );

  /// Says sums in full: "Toll 1.50 + 2.30" as "Toll 1.50, Toll 2.30",
  /// "Coffee 5 twice" as two coffees, and "Roti 2 + kopi 3 = 5" without its
  /// total.
  String _spelledOut(String text) {
    const money = r'(?:rm\s*)?\d[\d,]*(?:\.\d{1,2})?';
    RegExp re(String p) => RegExp(p, caseSensitive: false);
    var said = text.trim();
    if (re('^(.+?)\\s*=\\s*($money)\$').firstMatch(said) case final m?) {
      final parts = [
        for (final n in re('(?<![\\w.,])$money(?![\\w.,])').allMatches(m[1]!))
          parseSen(n[0]!) ?? 0,
      ];
      if (parts.length > 1 &&
          parts.fold(0, (sum, sen) => sum + sen) == parseSen(m[2]!)) {
        said = m[1]!;
      }
    }
    if (re('^(\\D+?)\\s+($money)((?:\\s*\\+\\s*$money)+)\$').firstMatch(said)
        case final m?) {
      final all = [m[2]!, ...m[3]!.split('+').skip(1).map((s) => s.trim())];
      return [for (final sen in all) '${m[1]} $sen'].join(', ');
    }
    if (re(
          '^(.*\\D\\s$money)\\s+(?:(twice|two times|dua kali)|x ?([2-5])|([2-5]) ?(?:x|times|kali))'
          r'(?:\s+(?:today|hari ni|hari ini|tadi))?$',
        ).firstMatch(said)
        case final m?) {
      final times = int.parse(m[3] ?? m[4] ?? '2');
      return List.filled(times, m[1]!).join(', ');
    }
    return said;
  }

  static final _ron = RegExp(r'\bron\b', caseSensitive: false);

  /// "Lunch 18 petrol 50" as two spends. Null when it is one, such as
  /// "2 coffees 15", or when it isn't sure that each part is a spend.
  List<String>? _inARow(String text) {
    // "6 ringgit" is an amount for sure.
    text = text.replaceAllMapped(_moneyWord, (m) => 'RM${m[1]} ').trim();
    text = text.replaceAll(RegExp(r'\s+'), ' ');
    final parts = [
      for (final m in RegExp(
        r'(\p{L}[^\d]*?)\s+((?:rm\s*)?\d[\d,]*(?:\.\d{1,2})?)(?=\s+\p{L}|\s*$)',
        caseSensitive: false,
        unicode: true,
      ).allMatches(text.trim()))
        m[0]!,
    ];
    if (parts.length < 2 || parts.join(' ') != text.trim()) return null;
    // With "RM" at each amount there is no doubt.
    final marked = parts.every(
      (p) => RegExp(r'\brm\s*\d', caseSensitive: false).hasMatch(p),
    );
    // Three or more are a list, also with small amounts and a name it doesn't
    // know.
    final known = parts.where((p) => read(_noJoin(p)).known).length;
    if (parts.length > 2 &&
        known * 3 >= parts.length * 2 &&
        parts.every((p) => readOwn(p) == null && !_ron.hasMatch(p))) {
      return parts;
    }
    return parts.every((part) {
          final m = read(_noJoin(part));
          // A small number may be how many, and petrol has "RON 95".
          return (m.known || marked && m.name.isNotEmpty) &&
              ((m.sen ?? 0) >= 500 ||
                  part == parts.last ||
                  RegExp(r'\.|\brm', caseSensitive: false).hasMatch(part)) &&
              !_ron.hasMatch(part) &&
              readOwn(part) == null;
        })
        ? parts
        : null;
  }

  /// [w] with what [text] says about it, while its question is open: "no, 20"
  /// puts its amount right, "cash" says how it was paid, and "from tutoring"
  /// what the money was for. Null when it is none of these.
  String? _completed(Waiting w, String text, Message read) {
    RegExp re(String p) => RegExp(p, caseSensitive: false);
    const money = r'(?:rm\s*)?\d[\d,]*(?:\.\d{1,2})?k?';
    final said = text.trim().replaceAll(RegExp(r'[.!]+$'), '');
    if (re(
          '^(?:(?:no|actually|sorry|eh|oops|wait|salah|silap|sebenarnya|i mean|make (?:it|that)|'
          'change (?:it |that )?to|it was|(?:it )?should be|tukar(?: jadi| ke)?|sepatutnya|bukan)[,\\s]+)+'
          '($money)\$',
        ).firstMatch(said)
        case final m?) {
      final old = re('(?<![\\w.,])$money(?![\\w.,])').allMatches(w.text);
      return old.length == 1
          ? w.text.replaceRange(old.single.start, old.single.end, m[1]!)
          : null;
    }
    // "Add another 3" to laundry for 9 makes 12.
    if (re(
          '^(?:(?:and|then|plus|add|tambah|campur)\\s+)+(?:(?:another|lagi|more)\\s+)*($money)(?:\\s+(?:more|lagi))?\$',
        ).firstMatch(said)
        case final m?) {
      final old = re('(?<![\\w.,])$money(?![\\w.,])').allMatches(w.text);
      final a = old.length == 1 ? parseSen(old.single[0]!) : null;
      final b = parseSen(m[1]!);
      return a == null || b == null
          ? null
          : w.text.replaceRange(
              old.single.start,
              old.single.end,
              'RM${amount(a + b)}',
            );
    }
    if (read.sen != null) return null;
    final asks = readWaitingOwn(w);
    // "Move 80", then "to cash"
    if (asks?.kind == Kind.move && asks?.ask == Ask.from) {
      final to = re(r'^(?:to|into|ke|masuk(?: ke)?)\s+(.+)$').firstMatch(said);
      if (to != null && namedWallet(to[1]!, wallets) != null) {
        return '${w.text} to ${to[1]}';
      }
    }
    // "Cash" while it asks something else about the money
    if (asks != null &&
        const {Ask.debt, Ask.person, Ask.inOrOut}.contains(asks.ask) &&
        namedWallet(_answerOnly(said), wallets) != null) {
      return '${w.text} from ${namedWallet(_answerOnly(said), wallets)!.name}';
    }
    // "Move 80", then "bank to cash"
    if (asks?.kind == Kind.move &&
        asks?.wallet == null &&
        re(
          '^(?:(?:from|dari)\\s+)?(.+?)\\s+(?:to|into|ke)\\s+(.+)\$',
        ).hasMatch(said)) {
      final whole =
          '${w.text} from ${said.replaceFirst(re(r'^(?:from|dari)\s+'), '')}';
      if (readOwn(whole)?.wallet != null) return whole;
    }
    if (asks == null && readWaiting(w).missing == Missing.budget) {
      final wallet = namedWallet(_answerOnly(said), wallets);
      return wallet != null && parseBudget(said, book.budgets) == null
          ? '${w.text} ${wallet.name}'
          : null;
    }
    if (asks?.kind == Kind.income &&
        asks?.ask == Ask.into &&
        re(r'^(?:from|for|dari|daripada|untuk)\s+\S').hasMatch(said) &&
        namedWallet(_answerOnly(said), wallets) == null) {
      return '${w.text} $said';
    }
    return null;
  }

  /// The day in "it was yesterday", and nothing else than a day.
  String? dayOnly(String text) {
    final said = text
        .trim()
        .replaceAll(RegExp(r'[.!]+$'), '')
        .replaceFirst(
          RegExp(
            r"^(?:(?:it|that|this|was|is|it's|actually|sebenarnya|from|on|for|tu|masuk|beli|bought|paid|untuk|utk)\s+)+",
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(
          RegExp(
            r'(?:\s+(?:tu|ya|la|masuk|actually|sebenarnya|punya|beli))+$',
            caseSensitive: false,
          ),
          '',
        );
    if (RegExp(r'^\W*\d+\W*$').hasMatch(said)) return null;
    return readDay(said, now);
  }

  /// "Tadi guna cash ya" is just "cash".
  String _answerOnly(String said) => said
      .replaceFirst(
        RegExp(
          r'^(?:(?:tadi|it was|i|paid|bayar|guna|pakai|use|used|using|with|by|from|to|into|in|dari|ke|dalam|masuk|dengan|my|the)\s+)+',
          caseSensitive: false,
        ),
        '',
      )
      .replaceFirst(
        RegExp(
          r'(?:\s+(?:ya|la|lah|je|pls|please|tadi|only|account|acc))+$',
          caseSensitive: false,
        ),
        '',
      );

  /// Hears a typed answer to [w], whose question is further up by now. That
  /// message stays where it was sent, so the answer gets a reply of its own.
  /// False when [text] is a message of its own.
  bool _hearLate(String text, Message read, Waiting w) {
    final index = waiting.length - 1;
    final money = readWaitingOwn(w);
    void Function()? act;
    if (money != null) {
      final facts = _answerIn(text, w, money);
      if (facts != null) act = () => answerOwn(index, facts);
    } else {
      final asked = readWaiting(w);
      switch (asked.missing) {
        case Missing.amount:
          final spend =
              !asked.talk ||
              !_question.hasMatch(w.text) &&
                  w.text.split(RegExp(r'\s+')).length <= 2;
          if (spend &&
              read.sen != null &&
              read.name.isEmpty &&
              readOwn(text)?.sen == null) {
            act = () {
              dropWaiting(index);
              _sentWith(w, () => _hear('${w.text} $text', w.day));
            };
          } else {
            // Anything but an amount is a new message, and that was no spend.
            dropWaiting(index);
          }
        case Missing.name || Missing.bill when read.sen == null:
          act = () {
            dropWaiting(index);
            _sentWith(w, () => _hear('$text ${w.text}', w.day));
          };
        case Missing.budget when read.sen == null:
          final budget = parseBudget(text, book.budgets, book.entries);
          if (budget != null) act = () => answer(index, budget);
        case _:
      }
    }
    if (act == null) return false;
    if (!answerLate(text.trim(), act)) {
      // There is more to ask, and that has to be in sight.
      final all = waiting;
      final next = all.removeLast();
      _wait([
        ...all,
        Waiting(
          next.text,
          next.day,
          at: stamp,
          tried: next.tried,
          facts: next.facts,
        ),
      ]);
    }
    return true;
  }

  /// Does [act] for a message that waited for an answer, so that what it saves
  /// has the time it was sent and stays in its place in the talk.
  T _sentWith<T>(Waiting w, T Function() act) {
    final at = w.at;
    if (at == null || at > now.millisecondsSinceEpoch) return act();
    T save() {
      sentAt = at;
      try {
        return act();
      } finally {
        sentAt = null;
      }
    }

    if (!passed(w)) return save();
    // By its time it is an old record, but "undo" is about what came last.
    late T done;
    logChange(() => done = save());
    return done;
  }

  Undo? _hear(String text, String day, {Map<String, String> facts = const {}}) {
    final own = readOwn(text, facts: facts);
    if (own != null && own.ask == null) return _keep(own, text, day);
    final read = this.read(text);
    if (own != null || read.missing != null) {
      _wait([...waiting, Waiting(text, day, at: stamp, facts: facts)]);
      return null;
    }
    return _add(read, read.name, read.budget!, day);
  }

  /// Saves money in, a loan or a move, always in the person's own records.
  Undo? _keep(MoneyMessage m, String text, String day) {
    final sen = m.sen!;
    final own = personal.ownWallets;
    // Loans and money in are the person's own money, unless they said a wallet.
    final wallet =
        (personal.wallet(m.wallet) ??
                own.where((w) => w.id == settings['wallet']).firstOrNull ??
                own.first)
            .id;
    final label = text.trim();
    final undo = switch (m.kind) {
      Kind.move => move(sen, from: wallet, to: m.to!, label: label, day: day),
      Kind.lend || Kind.borrow => addDebt(
        person: m.person!,
        sen: sen,
        owedToMe: m.kind == Kind.lend,
        wallet: wallet,
        label: label,
        day: day,
      ),
      Kind.paidBack || Kind.payBack => payPerson(
        m.person!,
        sen,
        wallet,
        toMe: m.kind == Kind.paidBack,
        label: label,
        day: day,
      ),
      _ => income(
        sen,
        wallet,
        label: m.label.isEmpty ? moneyIn : m.label,
        day: day,
      ),
    };
    // Its reply is out of sight on another day, and in the family space.
    return day == today && !shared ? null : undo;
  }

  /// Adds [facts] to the waiting message at [index], and saves it once nothing
  /// is missing.
  Undo? answerOwn(int index, Map<String, String> facts) {
    final all = waiting;
    final w = all.removeAt(index);
    final before = readWaitingOwn(w);
    if (facts[Fact.kind] == Fact.spend) {
      _wait(all);
      // "Paid back PTPTN 200" goes on as "PTPTN 200".
      final text = before?.ask == Ask.debt
          ? [
              before!.person!,
              if (before.sen case final sen?) 'RM${amount(sen)}',
            ].join(' ')
          : w.text;
      return _sentWith(w, () => _hear(text, w.day, facts: facts));
    }
    final now = {...w.facts, ...facts};
    // "Ali paid me back" without a loan can be plain money in.
    if (facts[Fact.kind] == Fact.income && before?.person != null) {
      now[Fact.person] = before!.person!;
    }
    final own = readOwn(w.text, facts: now);
    if (own == null || own.ask != null) {
      _wait(all..insert(index, Waiting(w.text, w.day, at: w.at, facts: now)));
      return null;
    }
    _wait(all);
    return _sentWith(w, () => _keep(own, w.text, w.day));
  }

  Undo? _add(
    Message read,
    String name,
    String budget,
    String day, {
    String? id,
  }) {
    final wallet =
        personal.wallet(read.wallet ?? settings['wallet']) ?? wallets.first;
    final undo = spend(
      sen: read.sen!,
      name: name,
      budget: budget,
      wallet: wallet.id,
      day: day,
      id: id,
    );
    if (read.wallet != null) set('wallet', wallet.id);
    return day == today ? null : undo;
  }

  /// Saves the waiting message at [index] under [budget]. [made] when the person
  /// just made it for this one, so the message may seem to need no answer now.
  Undo? answer(int index, String budget, {String? bill, bool made = false}) {
    final all = waiting;
    final w = all.removeAt(index);
    final read = readWaiting(w);
    if (read.sen == null) return null;
    if (budget == billsBudget && read.name.isEmpty && bill == null) {
      // Bills go by name, so that is the next question.
      _wait(all..insert(index, Waiting('bill ${w.text}', w.day, at: w.at)));
      return null;
    }
    _wait(all);
    final id = newId();
    if (read.missing == Missing.budget || made && read.name.isNotEmpty) {
      final ids = [...asked.where((a) => a.isNotEmpty), id];
      set('asked', ids.skip(ids.length > 100 ? ids.length - 100 : 0).join(','));
    }
    final name =
        bill ?? (read.name.isEmpty ? book.budget(budget)!.name : read.name);
    return _sentWith(w, () => _add(read, name, budget, w.day, id: id));
  }

  /// Makes the usual category [kind] and saves the waiting message at [index]
  /// under it.
  Undo? answerUsual(int index, String kind) {
    late Undo? undo;
    logChange(() {
      final id = addBudget(tr(starterBudgets[kind]!)).id;
      undo = answer(index, id, made: true);
      settleWaiting();
    });
    return undo;
  }

  /// Saves what was asked about and fits a category that was made since.
  void settleWaiting() {
    for (var i = waiting.length - 1; i >= 0; i--) {
      final w = waiting[i];
      if (w.fixes || readWaitingOwn(w) != null) continue;
      if (readWaiting(w) case Message(missing: null, :final budget?)) {
        answer(i, budget);
      }
    }
  }

  /// Moves the last message that waits to [day].
  void moveWaiting(String day) {
    final all = waiting;
    final last = all.last;
    _wait([
      ...all.take(all.length - 1),
      Waiting(
        last.text,
        day,
        at: last.at,
        tried: last.tried,
        facts: last.facts,
      ),
    ]);
  }

  /// Forgets a waiting message without saving it.
  Undo dropWaiting(int index) {
    final before = waiting;
    _wait([...before]..removeAt(index));
    return () => _wait(before);
  }
}
