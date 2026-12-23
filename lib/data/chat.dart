import 'dart:convert';

import 'book.dart';
import 'controller.dart';
import 'models.dart';
import 'money.dart';
import 'spend_parser.dart';

/// What a message leaves out. The chat asks for these in this order.
enum Missing { amount, name, bill, budget }

/// A chat message as a spend, as far as it can be read.
class Message {
  const Message({
    this.sen,
    this.name = '',
    this.budget,
    this.wallet,
    this.yesterday = false,
    this.talk = false,
  });
  final int? sen;
  final String name;
  final String? budget, wallet;
  final bool yesterday;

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

/// A message that isn't saved as a spend yet, because something is missing.
class Waiting {
  const Waiting(this.text, this.day, {this.tried});
  final String text;

  /// The day it was about when it was written.
  final String day;

  /// The last answer that was not a category.
  final String? tried;
}

/// Said around a spend, but not part of its name.
const _chatter = {
  ...{'i', 'i’ve', "i've", 'ive', 'we', 'just', 'have', 'had', 'spent'},
  ...{'spend', 'paid', 'pay', 'bought', 'buy', 'got', 'used', 'for', 'on'},
  ...{'at', 'a', 'an', 'the', 'some', 'it', 'its', "it's", 'it’s', 'was'},
  ...{'is', 'about', 'around', 'to', 'beli', 'bayar', 'untuk', 'saya'},
};

final _otherDay = RegExp(
  r'\b(yesterday|semalam|last night)\b',
  caseSensitive: false,
);
final _sameDay = RegExp(
  r'\b(today|tonight|just now|hari ini|tadi)\b',
  caseSensitive: false,
);
final _moneyWord = RegExp(
  r'(?<![\w.,])(\d[\d,.]*)\s*(?:ringgit|rm|myr)\b(?!\s*\d)',
  caseSensitive: false,
);
final _question = RegExp(
  r'\?\s*$|^(what|how|why|when|where|who|which|can|could|do|does|did|is|are|'
  r'show|tell|help|apa|berapa|kenapa|bila|siapa|macam|boleh|tolong)\s',
  caseSensitive: false,
);
final _cancel = RegExp(
  r'^(cancel|never ?mind|forget it|skip|no|batal|tak jadi)[.!]*$',
  caseSensitive: false,
);

/// Banks and e-wallets that people name, also when their wallet in the app is
/// just called "Bank".
const _banks = [
  ...['maybank', 'mae', 'cimb', 'rhb', 'bsn', 'ambank', 'public bank'],
  ...['hong leong', 'bank islam', 'bank rakyat', 'affin', 'alliance bank'],
  ...['uob', 'ocbc', 'hsbc', 'gxbank', 'tng', "touch 'n go", 'touch n go'],
  ...['grabpay', 'boost', 'shopeepay'],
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
  const by = r'(?:(?:paid|using|with|from|by|via)\s+)+(?:my\s+)?';
  const money = r'(?:rm\s*)?[\d.,]*';
  String? without(String name, {bool anywhere = false}) {
    final n = RegExp.escape(name.trim());
    if (n.isEmpty) return null;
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
    if (without(w.name, anywhere: private) case final rest?) {
      text = rest;
      wallet ??= w.id;
      if (!private) return (text: text, wallet: wallet);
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
      .replaceAll(RegExp(r'[.!?,;]+(?=\s|$)'), '');
  final yesterday = _otherDay.hasMatch(rest);
  rest = rest.replaceAll(_otherDay, ' ').replaceAll(_sameDay, ' ').trim();

  ParsedSpend parse(String text) => parseSpend(
    text,
    bills: book.bills,
    budgets: book.budgets,
    history: book.entries,
  );
  String strip(String name) {
    final words = name.split(' ')..removeWhere((w) => w.isEmpty);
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
        .replaceAll(RegExp(r'^bills?\b|\bbills?$', caseSensitive: false), '')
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
    wallet: wallet,
    yesterday: yesterday,
    talk:
        sen == null && (read.budget == null || _question.hasMatch(text.trim())),
  );
}

/// The chat's side of the talk: it saves what it understands, and keeps the
/// rest until its question is answered.
extension Chat on Controller {
  String get _key => shared ? 'waitingFamily' : 'waiting';

  /// Oldest first. Kept with the settings, so closing the app loses nothing.
  List<Waiting> get waiting => [
    if (settings[_key] case final saved? when saved.isNotEmpty)
      for (final w in jsonDecode(saved) as List)
        if (w case {'text': final String text, 'day': final String day})
          Waiting(text, day, tried: w['tried'] as String?),
  ];

  void _wait(List<Waiting> all) => set(
    _key,
    all.isEmpty
        ? ''
        : jsonEncode([
            for (final w in all)
              {'text': w.text, 'day': w.day, 'tried': ?w.tried},
          ]),
  );

  /// Spends whose category was asked for, so the talk still reads the same.
  Set<String> get asked => (settings['asked'] ?? '').split(',').toSet();

  Message read(String text) =>
      readMessage(text, book, wallets, private: shared);

  Message readWaiting(Waiting w) => read(w.text);

  /// Hears a message. Returns how to undo what it saved on another day, where
  /// the reply is out of sight.
  Undo? say(String text) {
    final all = waiting;
    final last = all.lastOrNull;
    final read = this.read(text);
    if (last != null) {
      void swap(Waiting to) => _wait([...all.take(all.length - 1), to]);
      if (_cancel.hasMatch(text.trim())) {
        dropWaiting(all.length - 1);
        return null;
      }
      switch (readWaiting(last).missing) {
        case Missing.amount:
          // Anything but an amount is a new message, and that one was no spend.
          dropWaiting(all.length - 1);
          // "Flowers" may be a spend after all. A whole sentence is not.
          final spend =
              !readWaiting(last).talk ||
              !_question.hasMatch(last.text) &&
                  last.text.split(RegExp(r'\s+')).length <= 2;
          if (spend && read.sen != null && read.name.isEmpty) {
            return _hear('${last.text} $text', last.day);
          }
        case Missing.name || Missing.bill when read.sen == null:
          dropWaiting(all.length - 1);
          return _hear('$text ${last.text}', last.day);
        case Missing.budget when read.sen == null:
          final budget = parseBudget(text, book.budgets, book.entries);
          if (budget != null) return answer(all.length - 1, budget);
          swap(Waiting(last.text, last.day, tried: text.trim()));
          return null;
        case _:
      }
    }

    final yesterday = dayKey(DateTime(now.year, now.month, now.day - 1));
    final parts = text.split(
      RegExp(r',\s+|;|&|\+|\s(?:and|then|dan)\s', caseSensitive: false),
    );
    // "Lunch 18, petrol 50" is two spends. "Fish and chips 12" is one.
    final several =
        parts.length > 1 &&
        parts.every((part) {
          final m = this.read(part);
          return m.sen != null && m.name.isNotEmpty;
        });
    final undos = [
      for (final part in several ? parts : [text])
        ?_hear(part.trim(), read.yesterday ? yesterday : today),
    ];
    if (undos.isEmpty) return null;
    return () {
      for (final undo in undos.reversed) {
        undo();
      }
    };
  }

  Undo? _hear(String text, String day) {
    final read = this.read(text);
    if (read.missing != null) {
      _wait([...waiting, Waiting(text, day)]);
      return null;
    }
    return _add(read, read.name, read.budget!, day);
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

  /// Saves the waiting message at [index] under [budget].
  Undo? answer(int index, String budget, {String? bill}) {
    final all = waiting;
    final w = all.removeAt(index);
    final read = readWaiting(w);
    if (read.sen == null) return null;
    if (budget == billsBudget && read.name.isEmpty && bill == null) {
      // Bills go by name, so that is the next question.
      _wait([...all, Waiting('bill ${w.text}', w.day)]);
      return null;
    }
    _wait(all);
    final id = newId();
    if (read.missing == Missing.budget) {
      final ids = [...asked.where((a) => a.isNotEmpty), id];
      set('asked', ids.skip(ids.length > 100 ? ids.length - 100 : 0).join(','));
    }
    final name =
        bill ?? (read.name.isEmpty ? book.budget(budget)!.name : read.name);
    return _add(read, name, budget, w.day, id: id);
  }

  /// Forgets a waiting message without saving it.
  Undo dropWaiting(int index) {
    final before = waiting;
    _wait([...before]..removeAt(index));
    return () => _wait(before);
  }
}
