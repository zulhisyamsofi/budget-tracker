import 'dart:io';

import 'package:budget_tracker/data/bug_report.dart';
import 'package:budget_tracker/data/book.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/legal.dart';
import 'package:budget_tracker/data/malay.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/money_parser.dart';
import 'package:budget_tracker/data/money_replies.dart';
import 'package:budget_tracker/data/spend_parser.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/history.dart';
import 'package:budget_tracker/ui/emoji_picker.dart';
import 'package:budget_tracker/ui/palette.dart';
import 'package:budget_tracker/ui/reactions.dart';
import 'package:budget_tracker/ui/settings.dart';
import 'package:budget_tracker/ui/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// The texts in the code: what follows `tr(`, and all of the chat's replies.
Set<String> textsInCode() {
  const text =
      r"""(?:'(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*")(?:\s*(?:'(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*"))*""";
  final said = RegExp('\\btr\\(\\s*($text)');
  // tr(hour < 12 ? 'AM' : 'PM')
  final either = RegExp('\\btr\\([^\'"()]*\\?\\s*($text)\\s*:\\s*($text)');
  final reply = RegExp(r"'([^'\\\n]*[a-z]{2} [^'\\\n]*)'");
  String plain(String literals) =>
      RegExp("""'((?:[^'\\\\]|\\\\.)*)'|"((?:[^"\\\\]|\\\\.)*)" """.trim())
          .allMatches(literals)
          .map((m) => m[1] ?? m[2]!)
          .join()
          .replaceAll(r'\n', '\n')
          .replaceAll(r"\'", "'");
  final all = <String>{};
  for (final file in Directory('lib').listSync(recursive: true)) {
    if (file is! File || !file.path.endsWith('.dart')) continue;
    if (file.path.endsWith('malay.dart')) continue;
    final code = file.readAsStringSync().replaceAll(
      RegExp(r'^\s*//.*$', multiLine: true),
      '',
    );
    all.addAll(said.allMatches(code).map((m) => plain(m[1]!)));
    for (final m in either.allMatches(code)) {
      all.addAll([plain(m[1]!), plain(m[2]!)]);
    }
    if (file.path.endsWith('/replies.dart')) {
      all.addAll(
        reply
            .allMatches(code)
            .map((m) => plain(m[0]!))
            .where((t) => !t.contains(r'$')),
      );
    }
  }
  return all;
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDown(() => language = Language.en);

  final named = {
    ...months,
    ...weekdays,
    ...starterBudgets.values,
    cashName,
    ...modes.values,
    ...reactionChoices.values,
    for (final (_, name) in emojiGroups) name,
    for (final look in looks.values) look.name,
    copyright,
    ...bugKinds,
    for (final note in [...disclaimer, ...privacy, ...rights]) ...[
      note.title,
      note.text,
    ],
  };

  test('every text is there in Malay, and nothing that is not used', () {
    final all = {...textsInCode(), ...named};
    expect(all.length, greaterThan(400));
    expect(all.difference(malay.keys.toSet()), isEmpty);
    expect(malay.keys.toSet().difference(all), isEmpty);
  });

  test('the same names are filled in', () {
    Set<String> names(String s) => {
      for (final m in RegExp(r'\{(\w+)\}').allMatches(s)) m[1]!,
    };
    for (final MapEntry(:key, :value) in malay.entries) {
      expect(names(value), names(key), reason: key);
      expect(value.trim(), value, reason: key);
    }
  });

  test('a name with braces is left alone', () {
    expect(
      tr('{money} for {label}', {'money': 'RM 1', 'label': '{money}'}),
      'RM 1 for {money}',
    );
  });

  Future<Controller> open() async {
    final data = Controller(
      Store(NativeDatabase.memory()),
      clock: () => DateTime(2026, 7, 15, 12),
    );
    await data.load();
    return data;
  }

  Future<Controller> ready() async {
    final data = await open();
    data.setUpUsual([
      (name: 'Maybank', sen: 500000),
      (name: cashName, sen: 20000),
    ]);
    return data;
  }

  test(
    'the usual names follow the language, and are saved in English',
    () async {
      final data = await ready();
      final groceries = data.book.budget('groceries')!;
      language = Language.ms;
      expect(groceries.name, 'Barang dapur');
      expect(data.wallets.last.name, 'Tunai');
      // Saved again without a new name.
      data.saveBudget(groceries, name: 'Barang dapur', sen: 50000);
      data.saveBudgets({'eating': 30000});
      data.saveWallet('Tunai', edit: data.wallets.last);
      language = Language.en;
      expect(data.book.budget('groceries')!.toJson(), {
        'name': 'Groceries',
        'monthly': 50000,
      });
      expect(data.book.budget('eating')!.name, 'Eating out');
      expect(data.wallets.last.name, 'Cash');
      // A name of one's own stays in every language.
      data.saveBudget(data.book.budget('fun')!, name: 'Main-main', sen: 0);
      language = Language.ms;
      expect(data.book.budget('fun')!.name, 'Main-main');
    },
  );

  test('everyone who has the app already keeps English', () async {
    final data = await ready();
    expect(data.speaks, Language.en);
    data.set('language', 'ms');
    expect(data.speaks, Language.ms);
    data.set('language', 'xx');
    expect(data.speaks, Language.en);
  });

  test('a backup without a language keeps the one on screen', () async {
    final old = await ready();
    final items = [
      for (final i in old.personal.items)
        if (i.id != 'language') i,
    ];
    final data = await open();
    data.set('language', 'ms');
    await data.replaceAll(items);
    expect(data.speaks, Language.ms);
  });

  for (final l in Language.values) {
    test('messages in Malay are read, with the app in ${l.title}', () async {
      final data = await ready();
      language = l;
      final book = data.book;
      void reads(
        String text,
        int sen,
        String name,
        String? budget, {
        String? wallet,
        bool yesterday = false,
      }) {
        final m = readMessage(text, book, data.wallets);
        expect(
          (m.sen, m.name, m.budget, m.yesterday),
          (sen, name, budget, yesterday),
          reason: text,
        );
        expect(
          m.wallet,
          wallet == null
              ? null
              : data.wallets.firstWhere((w) => w.savedName == wallet).id,
          reason: text,
        );
      }

      reads('Nasi lemak 8', 800, 'Nasi lemak', 'eating');
      reads(
        'aku belanja RM18 untuk nasi lemak semalam',
        1800,
        'Nasi lemak',
        'eating',
        yesterday: true,
      );
      reads(
        'beli barang dapur 120 pakai tunai',
        12000,
        'Barang dapur',
        'groceries',
        wallet: 'Cash',
      );
      reads('lunch 18 cash', 1800, 'Lunch', 'eating', wallet: 'Cash');
      reads(
        'minyak kereta 50 ringgit tadi',
        5000,
        'Minyak kereta',
        'transport',
      );
      reads('bayar bil elektrik 120', 12000, 'Elektrik', billsBudget);
      reads('bil air 30', 3000, 'Air', billsBudget);
      reads('Groceries 40', 4000, 'Groceries', 'groceries');
      reads('kopi malam tadi 6', 600, 'Kopi', 'eating', yesterday: true);
      reads('baju 60', 6000, 'Baju', null);

      expect(parseBudget('barang dapur', book.budgets), 'groceries');
      expect(parseBudget('hiburan', book.budgets), 'fun');
      expect(parseBudget('Health', book.budgets), 'health');
      expect(parseBudget('makan', book.budgets), 'eating');
      // The family must not see it, whatever it is called.
      expect(
        takeWallet('roti tunai 5', data.wallets, private: true).text,
        'roti 5',
      );
    });
  }

  test('the talk is in Malay', () async {
    final data = await ready();
    language = Language.ms;
    data.say('baju 60');
    data.say('hiburan');
    expect(data.waiting, isEmpty);
    expect(data.book.entries.single.budget, 'fun');
    data.say('kasut 90');
    data.say('batal');
    expect(data.waiting, isEmpty);
    expect(data.book.entries, hasLength(1));
    expect(dayName('2026-05-03', DateTime(2026, 7, 15)), '3 Mei');
    expect(Book.monthOf(data.now), '2026-07');
  });

  test('money in, loans and moves are read and answered in Malay', () async {
    final data = await ready();
    language = Language.ms;
    final [bank, cash] = data.wallets;
    data.say('Gaji 5000 maybank');
    data.say('Pinjamkan Ali 50 tunai');
    data.say('keluarkan duit 200 dari maybank');
    final [salary, loan, move] = data.personal.entries.toList();
    String reply(Entry e) => moneyReply(data.personal, e, hidden: false);
    expect((salary.kind, salary.wallet), (Kind.income, bank.id));
    expect(reply(salary), contains('Maybank sekarang ada RM 10,000'));
    expect((loan.kind, loan.wallet), (Kind.lend, cash.id));
    expect(reply(loan), contains('Ali hutang RM 50'));
    expect((move.kind, move.wallet, move.to), (Kind.move, bank.id, cash.id));
    expect(reply(move), contains('Tunai sekarang ada'));
    // The words for cash mean the same wallet in every language.
    for (final l in Language.values) {
      language = l;
      expect(namedWallet('tunai', data.wallets), data.wallets.last);
      expect(namedWallet('cash', data.wallets), data.wallets.last);
    }
    // Money in with no words of its own is saved in English.
    language = Language.ms;
    data.say('duit masuk 30 tunai');
    expect(data.personal.entries.last.label, moneyIn);
    // And so is a new cash wallet.
    data.saveWallet('Tunai', opening: 0);
    expect(data.wallets.last.savedName, cashName);
  });
}
