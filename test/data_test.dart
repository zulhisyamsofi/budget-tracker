import 'dart:io';

import 'dart:convert';

import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/book.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/money.dart';
import 'package:budget_tracker/data/spend_parser.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/emoji_picker.dart';
import 'package:budget_tracker/ui/home.dart';
import 'package:budget_tracker/ui/reactions.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

void main() {
  late DateTime now;
  late Store store;
  late Controller c;
  setUp(() async {
    now = DateTime(2026, 12, 23, 14);
    store = Store(NativeDatabase.memory());
    c = Controller(store, clock: () => now);
    await c.load();
    c.setUpUsual([(name: 'Bank', sen: 100000), (name: 'Cash', sen: 5000)]);
  });
  tearDown(() async {
    await c.saved;
    await store.close();
  });
  String bank() => c.book.wallets[0].id;

  test('what the budgets still need leaves out money already spent', () {
    c.saveBudgets({'groceries': 50000, 'fun': 10000});
    c.spend(sen: 20000, name: 'Market', budget: 'groceries', wallet: bank());
    c.spend(sen: 15000, name: 'Concert', budget: 'fun', wallet: bank());
    // Fun is over by 50. That does not make groceries need less.
    expect(c.book.toSpend(c.month), 30000);
    expect(c.book.toSpend(c.month, amounts: {'fun': 18000}), 33000);
    expect(c.book.toSpend('2027-01'), 60000);
  });

  group('reading a message', () {
    final budgets = [
      for (final MapEntry(:key, :value) in starterBudgets.entries)
        Budget(key, name: value),
    ];
    const bills = [Bill('1', name: 'Claude'), Bill('2', name: 'Phone')];
    ParsedSpend read(String text) =>
        parseSpend(text, budgets: budgets, bills: bills);
    void check(String text, int? sen, String name, String? budget) {
      final got = read(text);
      expect(
        (got.sen, got.name, got.budget),
        (sen, name, budget),
        reason: text,
      );
    }

    test('a number joined to a name stays in the name', () {
      check('Claude100 200', 20000, 'Claude100', 'bills');
      check('200 Claude100', 20000, 'Claude100', 'bills');
      check('Claude100', null, 'Claude100', 'bills');
      check('Claude 100 200', 20000, 'Claude 100', 'bills');
    });
    test('usual messages', () {
      check('Lunch 18', 1800, 'Lunch', 'eating');
      check('18 lunch', 1800, 'lunch', 'eating');
      check('RM12.50 lunch', 1250, 'lunch', 'eating');
      check('lunch rm 9.5', 950, 'lunch', 'eating');
      check('Groceries 1,250.50', 125050, 'Groceries', 'groceries');
      check('Pay Claude bill 88', 8800, 'Claude', 'bills');
      check('claude 88', 8800, 'Claude', 'bills');
      check('Gas bill 40', 4000, 'Gas bill', 'bills');
      check('RM5 parking lot 12', 500, 'parking lot 12', 'transport');
      check('Sofa 900', 90000, 'Sofa', null);
      check('18', 1800, '', null);
      check('', null, '', null);
    });
    test('part of a word is not a match', () {
      check('iPhone 15 case 40', 4000, 'iPhone 15 case', null);
      check('Teapot 30', 3000, 'Teapot', null);
    });
    test('remembers which budget a name went to', () {
      c.spend(sen: 100, name: 'Teapot', budget: 'fun', wallet: bank());
      final got = parseSpend(
        'teapot 30',
        budgets: budgets,
        history: c.book.entries,
      );
      expect(got.budget, 'fun');
    });
  });

  test('money text', () {
    expect(rm(118700), 'RM 1,187');
    expect(rm(-1250), '−RM 12.50');
    expect(amount(123456705), '1,234,567.05');
    expect(parseSen('12.345'), null);
    expect(parseSen('1,2'), null);
    expect(parseSen('0.1'), 10);
    expect(parseSen('-5'), null);
  });

  test('a spend changes its wallet and budget, and undo puts it back', () {
    c.saveBudget(c.book.budget('eating')!, name: 'Eating out', sen: 50000);
    final undo = c.spend(
      sen: 1810,
      name: 'Lunch',
      budget: 'eating',
      wallet: bank(),
    );
    expect(c.book.balance(bank()), 98190);
    expect(c.book.leftTotal(c.month), 48190);
    undo();
    expect(c.book.balance(bank()), 100000);
    expect(c.book.leftTotal(c.month), 50000);
  });

  test('editing a spend moves the money, not adds to it', () {
    c.spend(sen: 1800, name: 'Lunch', budget: 'eating', wallet: bank());
    c.spend(
      sen: 2000,
      name: 'Dinner',
      budget: 'eating',
      wallet: c.book.wallets[1].id,
      edit: c.book.entries.single,
    );
    expect(c.book.balance(bank()), 100000);
    expect(c.book.balance(c.book.wallets[1].id), 3000);
    expect(c.book.entries.length, 1);
  });

  test('every spend comes off the total, below zero too', () {
    c.saveBudget(c.book.budget('fun')!, name: 'Fun', sen: 10000);
    c.spend(sen: 4000, name: 'Rent', budget: 'bills', wallet: bank());
    expect(c.book.leftTotal(c.month), 6000, reason: 'bills has no amount');
    c.spend(sen: 9000, name: 'Movie', budget: 'fun', wallet: bank());
    expect(c.book.leftTotal(c.month), -3000);
    expect(headline(c.book, c.now).sen, -3000);
    expect(headline(c.book, c.now).over, 'over budget with');
  });

  test('without any budget, the total is what was spent', () {
    c.spend(sen: 4000, name: 'Rent', budget: 'bills', wallet: bank());
    expect(headline(c.book, c.now).sen, 4000);
    expect(headline(c.book, c.now).over, 'spent in');
  });

  test('every emoji to react with can be sent and is listed once', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final groups = await loadEmojis();
    expect(groups, hasLength(8));
    final all = [for (final e in groups.expand((g) => g)) e.emoji];
    expect(all.toSet(), hasLength(all.length));
    expect(all, containsAll(reactionChoices.keys));
    expect(all.every((e) => e.length <= 16 && !e.contains(' ')), isTrue);
    expect(findEmojis(groups, 'birthday cake').first.emoji, '🎂');
    expect(findEmojis(groups, 'kucing').map((e) => e.emoji), contains('🐱'));
  });

  test('budgets start fresh each month', () {
    c.saveBudget(c.book.budget('fun')!, name: 'Fun', sen: 10000);
    c.spend(sen: 4000, name: 'Movie', budget: 'fun', wallet: bank());
    expect(c.book.leftTotal(c.month), 6000);
    now = DateTime(2027, 1, 1);
    expect(c.book.leftTotal(c.month), 10000);
    expect(daysLeft(now), 30);
  });

  test('bills are remembered once and tick off each month', () {
    void pay(String name) =>
        c.spend(sen: 8800, name: name, budget: 'bills', wallet: bank());
    pay('Claude');
    pay('claude');
    pay('Water');
    expect(c.book.bills.map((b) => b.name), ['Claude', 'Water']);
    expect(c.book.allBillsPaid(c.month), false, reason: 'no earlier month');
    now = DateTime(2027, 1, 5);
    pay('Claude');
    expect(c.book.allBillsPaid(c.month), false);
    pay('Water');
    expect(c.book.allBillsPaid(c.month), true);
    c.forgetBill(c.book.bills.first);
    expect(c.book.bills.length, 1);
    expect(c.book.spent('bills', c.month), 17600);
  });

  test('each spend keeps its own answer', () {
    c.saveBudgets({'eating': 50000});
    void eat(String name, int sen, {String? day, String budget = 'eating'}) =>
        c.spend(sen: sen, name: name, budget: budget, wallet: bank(), day: day);
    Entry named(String name) =>
        c.book.entries.firstWhere((e) => e.label == name);
    int after(String name) => c.book.spentAfter(named(name));
    eat('First', 1000);
    c = c..spend(sen: 700, name: 'Bus', budget: 'transport', wallet: bank());
    eat('Second', 2000);
    expect([after('First'), after('Bus'), after('Second')], [1000, 700, 3000]);
    // An earlier day, written later, takes its place in the count.
    final day = dayKey(DateTime(c.now.year, c.now.month, 1));
    eat('Early', 500, day: day);
    if (day != c.today) {
      expect(
        [after('Early'), after('First'), after('Second')],
        [500, 1500, 3500],
      );
    }
    // Changing or removing one corrects the ones after it.
    c.spend(
      sen: 1500,
      name: 'First',
      budget: 'eating',
      wallet: bank(),
      edit: named('First'),
    );
    expect(after('Second'), 4000);
    c.removeEntry(named('First'));
    expect(after('Second'), 2500);
    // Another month counts on its own.
    eat('Before', 900, day: '2020-01-05');
    expect([after('Before'), after('Second')], [900, 2500]);
  });

  test('only the last bill says that all are paid', () {
    void pay(String name, String day) => c.spend(
      sen: 100,
      name: name,
      budget: billsBudget,
      wallet: bank(),
      day: day,
    );
    pay('Rent', '2020-01-02');
    pay('Phone', '2020-01-03');
    pay('Rent', '2020-02-02');
    pay('Phone', '2020-02-03');
    pay('Phone', '2020-02-04');
    expect(c.book.entries.map(c.book.paidLastBill), [
      false,
      false,
      false,
      true,
      false,
    ]);
  });

  test('the budgets used most, in their usual order', () {
    final pets = c.addBudget('Pets').id;
    expect(c.book.mostUsed(7, c.now), hasLength(7));
    c.spend(sen: 100, name: 'Food', budget: pets, wallet: bank());
    final ids = c.book.mostUsed(6, c.now).map((b) => b.id);
    expect(ids, ['groceries', 'eating', 'transport', 'bills', 'fun', pets]);
    expect(
      c.book.mostUsed(6, c.now, also: 'health').map((b) => b.id),
      containsAll([pets, 'health']),
    );
  });

  test('own categories: add, spend, back up, remove', () {
    expect(c.budgetNameTaken(' groceries '), isTrue);
    expect(c.budgetNameTaken('Pets'), isFalse);
    final (:id, undo: _) = c.addBudget(' Pets ', sen: 20000);
    expect(c.book.budgets, hasLength(7));
    expect(c.book.budgets.last.name, 'Pets');
    expect(parseSpend('pets 20', budgets: c.book.budgets).budget, id);

    c.spend(sen: 3000, name: 'Cat food', budget: id, wallet: bank());
    expect(c.book.left(c.book.budget(id)!, c.month), 17000);
    // A record still points at it, and a backup needs both.
    c.removeBudget(c.book.budget(id)!);
    expect(c.book.budgets, hasLength(6));
    final back = Book(decodeBackup(encodeBackup(c.personal.items, c.now)));
    expect(back.budget(back.entries.single.budget)!.name, 'Pets');
    expect(back.budgets, hasLength(6));
    expect(c.addBudget('pets', sen: 20000).id, id, reason: 'it comes back');

    c.removeEntry(c.book.entries.single);
    final undo = c.removeBudget(c.book.budget(id)!);
    expect(c.book.budget(id), isNull);
    undo();
    expect(c.book.budget(id)!.monthly, 20000);
  });

  test('debts change wallets but never spending', () {
    c.addDebt(person: 'Farid', sen: 12000, owedToMe: true, wallet: bank());
    c.addDebt(person: 'Dan', sen: 4500, owedToMe: false, wallet: bank());
    expect(c.book.balance(bank()), 100000 - 12000 + 4500);
    final farid = c.book.openDebts.first;
    c.payDebt(farid, 7000, bank());
    expect(c.book.owed(farid), 5000);
    c.payDebt(farid, 5000, bank());
    expect(c.book.openDebts.single.person, 'Dan');
    expect(c.book.spends(c.month), isEmpty);
    c.payDebt(c.book.openDebts.single, 4500, bank());
    expect(c.book.balance(bank()), 100000);
    // Taking back the start of a debt takes its payments too.
    c.removeEntry(c.book.entries.first);
    expect(c.book.debts.length, 1);
    expect(c.book.balance(bank()), 100000);
  });

  test('the savings jar sets money aside', () {
    c.saveJar('Trip', 300000);
    final jar = c.book.openJars.single;
    c.pour(jar, 18000, bank());
    expect((c.book.saved(jar), c.book.balance(bank())), (18000, 82000));
    c.takeOut(jar, 3000, bank());
    expect((c.book.saved(jar), c.book.balance(bank())), (15000, 85000));
    c.takeOut(jar, 15000, bank());
    c.finishJar(jar);
    expect(c.book.openJars, isEmpty);
    // Taking back a record puts money in the finished jar, so it returns.
    c.removeEntry(c.book.entries.last);
    expect(c.book.openJars.single.name, 'Trip');
  });

  test('several jars keep their money apart', () {
    c.saveJar('Trip', 300000);
    c.saveJar('Phone', 200000);
    final [trip, phone] = c.book.openJars.toList();
    c.pour(trip, 18000, bank());
    c.pour(phone, 2000, bank());
    expect((c.book.saved(trip), c.book.saved(phone)), (18000, 2000));
    expect(c.book.balance(bank()), 80000);
    c.saveJar('Langkawi', 250000, edit: trip);
    expect(c.book.openJars.map((j) => j.name), ['Langkawi', 'Phone']);
    expect(c.book.saved(trip), 18000);
    c.takeOut(phone, 2000, bank());
    c.finishJar(phone);
    expect(c.book.openJars.single.name, 'Langkawi');
  });

  test('a backup from version 0.1.0 keeps its jar and money', () async {
    await c.replaceAll(
      decodeBackup('''{"app":"budget-tracker","version":1,
      "savedAt":"2026-12-23T14:00:00.000","items":[
      {"table":"wallet","id":"w","data":{"name":"Bank","opening":100000}},
      {"table":"jar","id":"old","data":{"name":"Bike","target":5000,"done":true}},
      {"table":"jar","id":"now","data":{"name":"Trip","target":300000,"done":false}},
      {"table":"entry","id":"e","data":{"kind":"save","sen":18000,
      "day":"2026-12-23","at":1,"wallet":"w","jar":"now"}},
      {"table":"setting","id":"ready","data":{"value":"1"}}]}'''),
    );
    final jar = c.book.openJars.single;
    expect((jar.name, c.book.saved(jar)), ('Trip', 18000));
    c.saveJar('Phone', 200000);
    expect(c.book.openJars.length, 2);
    expect(c.book.balance('w'), 82000);
  });

  test('a good week is celebrated, an overspent or empty one is not', () {
    expect(c.book.weekWin(now), null);
    c.saveBudget(c.book.budget('eating')!, name: 'Eating out', sen: 31000);
    void lunch(int day, int sen) => c.spend(
      sen: sen,
      name: 'Lunch',
      budget: 'eating',
      wallet: bank(),
      day: '2026-12-${day.toString().padLeft(2, '0')}',
    );
    lunch(16, 5000); // Week of 14 to 20 December; the plan is RM 70.
    final win = c.book.weekWin(now)!;
    expect(
      (dayKey(win.lastDay), win.under, win.streak),
      ('2026-12-20', 2000, 1),
    );
    lunch(9, 1000);
    expect(c.book.weekWin(now)!.streak, 2);
    lunch(18, 5000);
    expect(c.book.weekWin(now), null);
  });

  test('everything survives closing the app, in order', () async {
    c.spend(sen: 100, name: 'Kopi', budget: 'eating', wallet: bank());
    c.addDebt(person: 'Mei', sen: 500, owedToMe: true, wallet: bank());
    c.set('mode', 'dark');
    await c.saved;
    final again = Controller(store, clock: () => now);
    await again.load();
    expect(again.ready, true);
    expect(
      encodeBackup(again.book.items, now),
      encodeBackup(c.book.items, now),
    );
  });

  test('backup and restore', () async {
    c.spend(sen: 100, name: 'Claude', budget: 'bills', wallet: bank());
    final file = encodeBackup(c.book.items, now);
    await c.eraseAll();
    expect(c.ready, false);
    await c.replaceAll(decodeBackup(file));
    expect(c.book.balance(bank()), 99900);
    final again = Controller(store);
    await again.load();
    expect(encodeBackup(again.book.items, now), file);

    // Files saved by 0.1 and 0.2.
    final old = file.replaceFirst('"version": 3', '"version": 1');
    expect(encodeBackup(decodeBackup(old), now), file);

    expect(() => decodeBackup('hello'), throwsFormatException);
    expect(() => decodeBackup('{"app":"other"}'), throwsFormatException);
    expect(
      () => decodeBackup(file.replaceFirst('"version": 3', '"version": 9')),
      throwsFormatException,
    );
    expect(
      () => decodeBackup(file.replaceFirst('"sen": 100', '"sen": -100')),
      throwsFormatException,
    );
    final broken = file.replaceFirst(bank(), 'missing');
    expect(() => decodeBackup(broken), throwsFormatException);
  });

  test('an update keeps what version 0.1 saved', () async {
    final old = NativeDatabase.memory(
      setup: (db) => db
        ..execute(
          'CREATE TABLE items (kind TEXT NOT NULL, id TEXT NOT NULL, '
          'json TEXT NOT NULL, UNIQUE (kind, id))',
        )
        ..execute('INSERT INTO items VALUES (?, ?, ?)', [
          for (final item in c.book.items.take(1)) ...[
            item.table,
            item.id,
            jsonEncode(item.toJson()),
          ],
        ])
        ..execute('PRAGMA user_version = 1'),
    );
    final updated = Controller(Store(old), clock: () => now);
    await updated.load();
    expect(updated.wallets.single.id, c.wallets.first.id);
    expect(updated.family.inside, isFalse);
    updated.spend(
      sen: 100,
      name: 'Kopi',
      budget: 'eating',
      wallet: updated.wallets.single.id,
    );
    await updated.saved;
    expect(updated.problem, isNull);
  });

  // One that is not in the font shows as a box in the web app when offline.
  test('every emoji in the app is in its font', () {
    final emoji = RegExp(
      '[\u2600-\u27bf\u2b00-\u2bff\u{1f000}-\u{1faff}]',
      unicode: true,
    );
    final used = {
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File)
          for (final m in emoji.allMatches(file.readAsStringSync())) m[0],
    }..remove('✓');
    final inFont = {
      for (final m in emoji.allMatches(
        File('tool/emoji.txt').readAsStringSync(),
      ))
        m[0],
    };
    expect(inFont, used, reason: 'Run tool/emoji.py');
  });
}
