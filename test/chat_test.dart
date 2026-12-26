import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/replies.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Controller c;
  var now = DateTime(2026);
  setUp(() async {
    now = DateTime(2026, 12, 23, 14);
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    c = Controller(
      Store(NativeDatabase.memory()),
      clock: () => now = now.add(const Duration(seconds: 1)),
    );
    await c.load();
    c.setUp([(name: 'Bank', sen: 100000), (name: 'Cash', sen: 5000)]);
  });

  void check(String text, int? sen, String name, String? budget) {
    final got = readMessage(text, c.book, c.wallets);
    expect((got.sen, got.name, got.budget), (sen, name, budget), reason: text);
  }

  test('reads whole sentences', () {
    check('lunch 18', 1800, 'Lunch', 'eating');
    check('I spent RM18 on lunch.', 1800, 'Lunch', 'eating');
    check('i paid 18 ringgit for lunch today', 1800, 'Lunch', 'eating');
    check('Bought some groceries, 85.50', 8550, 'Groceries', 'groceries');
    check('15 for 2 coffees', 1500, '2 coffees', 'eating');
    check('2 coffees 15', 1500, '2 coffees', 'eating');
    check('minyak 50', 5000, 'Minyak', 'transport');
    check('Paid electricity 90', 9000, 'Electricity', 'bills');
    check('Gas bill 40', 4000, 'Gas', 'bills');
    check('iPhone case 40', 4000, 'iPhone case', null);
    check('Claude100 RM 200', 20000, 'Claude100', null);
    check('lunch 0', null, 'Lunch', 'eating');
    check('18', 1800, '', null);
    check('hello', null, 'Hello', null);
  });

  test('guesses only when the words agree', () {
    check('chicken rice 9', 900, 'Chicken rice', 'eating');
    check('nasi ayam 9', 900, 'Nasi ayam', 'eating');
    check('ayam 20', 2000, 'Ayam', 'groceries');
    check('grab 12', 1200, 'Grab', 'transport');
    check('fish and chips 12', 1200, 'Fish and chips', 'eating');
    check('rice cooker 90', 9000, 'Rice cooker', null);
    check('grab food 25', 2500, 'Grab food', 'eating');
    check('petrol and coffee 60', 6000, 'Petrol and coffee', null);
    check('dog food 60', 6000, 'Dog food', null);
    final pets = c.addBudget('Pets').id;
    check('pet food 60', 6000, 'Pet food', pets);
  });

  test('wallets and days', () {
    var m = readMessage('lunch 18 cash', c.book, c.wallets);
    expect((m.name, m.wallet), ('Lunch', c.wallets.last.id));
    m = readMessage('petrol from Bank 50 yesterday', c.book, c.wallets);
    expect(
      (m.name, m.wallet, m.yesterday),
      ('Petrol', c.wallets.first.id, true),
    );
    m = readMessage('bank fee 5', c.book, c.wallets);
    expect((m.name, m.wallet), ('Bank fee', null));
    m = readMessage('cash 20', c.book, c.wallets);
    expect((m.name, m.wallet), ('', c.wallets.last.id));
    c.say('Snack');
    c.say('5 cash');
    expect(c.book.entries.single.wallet, c.wallets.last.id);
    expect(c.book.entries.single.label, 'Snack');
    c.removeEntry(c.book.entries.single);

    final undo = c.say('dinner 30 yesterday');
    expect(c.book.entries.single.day, '2026-12-22');
    undo!();
    expect(c.book.entries, isEmpty);
  });

  test('the family never gets the wallet', () {
    c.saveWallet('Maybank Savings');
    final bank = c.wallets.firstWhere((w) => w.name == 'Maybank Savings').id;
    for (final (text, name, wallet) in [
      ('lunch 18 cash', 'Lunch', c.wallets[1].id),
      ('cash lunch 18', 'Lunch', c.wallets[1].id),
      ('Lunch 18 Maybank', 'Lunch', bank),
      ('lunch maybank savings 18', 'Lunch', bank),
      ('lunch 18 paid with my Maybank yesterday', 'Lunch', bank),
      ('Lunch 18 CIMB', 'Lunch', null),
      ('18 from maybank', '', bank),
    ]) {
      final m = readMessage(text, c.book, c.wallets, private: true);
      expect((m.sen, m.name, m.wallet), (1800, name, wallet), reason: text);
    }
  });

  test('two spends in one message', () {
    c.say('Lunch 18, petrol 50 and grab 12');
    expect(c.book.entries.map((e) => e.sen), [1800, 5000, 1200]);
    c.say('fish and chips 12');
    expect(c.book.entries.last.label, 'Fish and chips');
    expect(c.waiting, isEmpty);
  });

  test('asks one thing at a time', () {
    c.say('Lunch');
    expect(c.readWaiting(c.waiting.single).missing, Missing.amount);
    c.say('it was RM 18');
    expect(c.book.entries.single.sen, 1800);
    c.say('hello');
    c.say('Dinner 20');
    expect(c.book.entries, hasLength(2));
    expect(c.waiting, isEmpty);

    c.say('30');
    expect(c.readWaiting(c.waiting.single).missing, Missing.name);
    c.say('taxi');
    expect(c.book.entries.last.budget, 'transport');

    c.say('88');
    c.answer(0, 'bills');
    expect(c.readWaiting(c.waiting.single).missing, Missing.bill);
    c.say('Claude');
    expect(c.book.entries.last.label, 'Claude');
    expect(c.book.bills.single.name, 'Claude');
    c.say('claude 88');
    expect(c.book.entries.last.budget, 'bills');
    expect(c.waiting, isEmpty);
  });

  test('says how to write a spend when a message is not one', () {
    for (final text in [
      'my cat is sleeping',
      'see you at the office',
      'why is the sky blue?',
      'esok hujan ke',
    ]) {
      c.say(text);
      expect(c.readWaiting(c.waiting.single).talk, isTrue, reason: text);
    }
    // An amount does not turn a question into a spend.
    c.say('18');
    expect(c.waiting.single.text, '18');
    c.say('cancel');
    c.say('Lunch');
    expect(c.readWaiting(c.waiting.single).talk, isFalse);
    // A word it does not know may be a spend after all.
    c.say('Flowers');
    expect(c.readWaiting(c.waiting.single).talk, isTrue);
    c.say('18');
    expect(c.waiting.single.text, 'Flowers 18');
    expect(c.book.entries, isEmpty);
  });

  test('learns from a corrected category', () {
    void move(String budget) {
      final e = c.book.entries.last;
      c.spend(
        sen: e.sen,
        name: e.label,
        budget: budget,
        wallet: e.wallet,
        edit: e,
      );
    }

    c.say('Grab 12');
    expect(c.book.entries.last.budget, 'transport');
    move('eating');
    check('grab 20', 2000, 'Grab', 'eating');
    check('grab home 20', 2000, 'Grab home', 'eating');
    check('petrol 20', 2000, 'Petrol', 'transport');
    // The newest choice for the same words wins.
    c.say('Grab home 9');
    move('transport');
    check('grab home 20', 2000, 'Grab home', 'transport');
    check('grab 20', 2000, 'Grab', 'eating');
    // One word does not change what a phrase means.
    c.say('Chicken 20');
    move('fun');
    check('chicken 9', 900, 'Chicken', 'fun');
    check('chicken rice 9', 900, 'Chicken rice', 'eating');
  });

  test('a new spend does not answer the question', () {
    c.say('Flowers 40');
    c.say('Lunch 18');
    c.say('Rug 90');
    expect(c.book.entries.single.label, 'Lunch');
    expect(c.waiting.map((w) => w.text), ['Flowers 40', 'Rug 90']);
    c.say('put it under fun');
    expect(c.book.entries.last.label, 'Rug');
    c.say('food');
    // It keeps the place it was sent in.
    expect(c.book.entries.map((e) => e.label), ['Flowers', 'Lunch', 'Rug']);
    expect(c.book.entries.first.budget, 'eating');
    expect(
      c.asked,
      containsAll([c.book.entries.first.id, c.book.entries.last.id]),
    );
  });

  test('a question survives closing the app, and a backup', () {
    c.say('Flowers 40 yesterday');
    c.say('presents');
    final back = decodeBackup(encodeBackup(c.personal.items, c.now));
    expect(back.whereType<Setting>().any((s) => s.id == 'waiting'), isTrue);
    expect(c.waiting.single.tried, 'presents');
    expect(c.answer(0, 'fun'), isNotNull);
    expect(c.book.entries.single.day, '2026-12-22');
  });

  test('replies fit how the budget is doing', () {
    c.saveBudgets({'eating': 50000, 'bills': 30000});
    ({Mood mood, String text}) last() {
      final e = c.book.entries.last;
      return replyTo(c.book, c.book.budget(e.budget)!, e);
    }

    void check(String text, Mood mood, String money) {
      c.say(text);
      final got = last();
      expect(got.mood, mood, reason: text);
      expect(got.text, contains('RM $money'));
    }

    check('lunch 18', Mood.fine, '482');
    final first = last().text;
    check('lunch 18', Mood.fine, '464');
    expect(last().text.split('RM').first, isNot(first.split('RM').first));
    check('dinner 230', Mood.half, '234');
    check('dinner 34', Mood.fine, '200');
    check('dinner 100', Mood.low, '100');
    expect(last().text, contains('8 days to go'));
    c.say('dinner 100');
    expect(last().mood, Mood.empty);
    check('cake 20', Mood.over, '20');
    check('cake 5', Mood.over, '25');
    check('taxi 12', Mood.noPlan, '12');
    // Bills are meant to be used up.
    check('rent bill 290', Mood.fine, '10');
  });

  test('cooked dishes are meals, what goes in them is groceries', () {
    for (final meal in [
      ...['ayam gepuk', 'ayam penyet', 'ayam geprek', 'ayam masak merah'],
      ...['ikan bakar', 'daging rendang', 'udang goreng', 'ayam percik'],
      ...['butter chicken', 'fried chicken wings', 'chicken chop'],
      ...['chicken curry', 'salted egg chicken', 'tomyam', 'tom yam seafood'],
      ...['ikan asam pedas', 'pisang goreng', 'briyani', 'gigi coffee'],
    ]) {
      expect(
        readMessage('$meal 50', c.book, c.wallets).budget,
        'eating',
        reason: meal,
      );
    }
    for (final food in [
      ...['ayam', 'ikan', 'ayam kampung', 'daging lembu', 'minyak goreng'],
      ...['tepung goreng', 'curry powder', 'telur', 'sabun mandi'],
    ]) {
      expect(
        readMessage('$food 50', c.book, c.wallets).budget,
        'groceries',
        reason: food,
      );
    }
  });

  group('a wrong category', () {
    String? of(String label) =>
        c.book.entries.lastWhere((e) => e.label == label).budget;

    for (final (text, budget) in [
      ('wrong category', null),
      ('Wrong category!', null),
      ('thats the wrong category', null),
      ("that's wrong", null),
      ('salah kategori', null),
      ('salah la', null),
      ('kategori ni salah', null),
      ('tukar kategori', null),
      ('change category', null),
      ('how do I change the category?', null),
      ('not groceries', null),
      ("it's not groceries", null),
      ('bukan groceries', null),
      ('bukan barang dapur', null),
      ('wrong category for ayam', null),
      ('not groceries, eating out', 'eating'),
      ('not groceries but eating out', 'eating'),
      ('eating out, not groceries', 'eating'),
      ('should be eating out', 'eating'),
      ('it should be eating out not groceries', 'eating'),
      ('wrong category, should be eating out', 'eating'),
      ('ayam should be eating out', 'eating'),
      ('change to eating out', 'eating'),
      ('change category to eating out', 'eating'),
      ('move it to Eating out', 'eating'),
      ("it's eating out", 'eating'),
      ('patutnya makan luar', 'eating'),
      ('sepatutnya masuk makan luar', 'eating'),
      ('tukar ke makan luar', 'eating'),
      ('bukan groceries, makan luar', 'eating'),
    ]) {
      test('“$text”', () {
        c.say('Ayam 50');
        expect(of('Ayam'), 'groceries');
        String? fixed;
        c.say(text, onFixed: (id, _) => fixed = id);
        expect(c.book.entries, hasLength(1));
        if (budget == null) {
          expect(c.fixing(c.waiting.single)?.label, 'Ayam');
          expect(fixed, isNull);
          c.say('eating out', onFixed: (id, _) => fixed = id);
        }
        expect(fixed, c.book.entries.single.id);
        expect(of('Ayam'), 'eating');
        expect(c.waiting, isEmpty);
        expect(c.personal.allWallets, 100000);
      });
    }

    test('other messages are no correction', () {
      c.say('Ayam 50');
      for (final text in [
        'hello',
        'not bad',
        'not sure',
        'it should be fine',
        'Lunch',
        'add another category',
        'how much did I spend on food?',
        'nasi',
        'change to cash',
        'bukan apa',
      ]) {
        c.say(text);
        expect(c.waiting.where((w) => w.fixes), isEmpty, reason: text);
        expect(of('Ayam'), 'groceries', reason: text);
        while (c.waiting.isNotEmpty) {
          c.dropWaiting(0);
        }
      }
    });

    test('nothing to correct yet', () {
      c.say('wrong category');
      expect(c.readWaiting(c.waiting.single).talk, isTrue);
    });

    test('is the one that is named, or went there', () {
      c.say('Ayam 50');
      c.say('Petrol 60');
      c.say('not groceries, eating out');
      expect((of('Ayam'), of('Petrol')), ('eating', 'transport'));
      c.say('ayam should be fun');
      expect((of('Ayam'), of('Petrol')), ('fun', 'transport'));
      // Sent last, although it was yesterday.
      c.say('Movie 20 yesterday');
      c.say('wrong category');
      expect(c.fixing(c.waiting.single)!.label, 'Movie');
    });

    test('is remembered, and can be undone', () {
      c.say('Ayam 50');
      final id = c.book.entries.single.id;
      expect(c.guessed, id);
      Undo? undo;
      c.say('should be eating out', onFixed: (_, u) => undo = u);
      expect(c.remembers(c.book.entries.single), isTrue);
      expect(c.guessed, isNull);
      check('ayam 9', 900, 'Ayam', 'eating');
      undo!();
      expect(of('Ayam'), 'groceries');
      expect(c.guessed, id);
    });

    test('a bill that was none is forgotten', () {
      c.say('Internet cafe bill 9');
      expect(c.book.entries.single.budget, 'bills');
      expect(c.book.bills, hasLength(1));
      c.say('should be fun');
      expect(c.book.bills, isEmpty);
      expect(c.remembers(c.book.entries.single), isTrue);
    });

    test('its question gives way', () {
      c.say('Ayam 50');
      c.askToFix(c.book.entries.single);
      expect(c.guessed, isNull);
      c.say('pets');
      expect(c.waiting.single.tried, 'pets');
      c.say('Lunch 18');
      expect(c.waiting, isEmpty);
      expect((of('Ayam'), of('Lunch')), ('groceries', 'eating'));
      c.say('wrong category');
      c.say('cancel');
      expect(c.waiting, isEmpty);
      // Changed in the form instead.
      c.say('wrong category');
      c.recategorise(c.mySpends.first, 'fun');
      expect(c.waiting, isEmpty);
      c.say('wrong category');
      c.removeEntry(c.mySpends.first);
      expect(c.waiting, isEmpty);
    });
  });
}
