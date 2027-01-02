import 'dart:convert';

import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/ideas.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/order_parser.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

void main() {
  late Controller c;
  var now = DateTime(2026);
  setUp(() async {
    // A Wednesday.
    now = DateTime(2026, 12, 23, 14);
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    c = Controller(
      Store(NativeDatabase.memory()),
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    await c.load();
    c.setUpUsual([(name: 'Bank', sen: 100000), (name: 'Cash', sen: 5000)]);
    c.saveBudgets({'eating': 60000, 'transport': 20000});
  });
  tearDown(() => language = Language.en);

  void say(String text) {
    now = now.add(const Duration(seconds: 2));
    c.say(text);
  }

  /// The records as "Lunch 18".
  List<String> records() => [
    for (final e in c.book.entries) '${c.nameOf(e)} ${e.sen / 100}',
  ];
  String said() => c.notes.last.reply;
  Budget? category(String name) =>
      c.book.budgets.where((b) => b.name == name).firstOrNull;
  void tap(String label) {
    now = now.add(const Duration(seconds: 2));
    final note = c.notes.last;
    final choice = [
      if (c.asksFor(note)) ...c.choices(note),
      ...c.tries(note),
    ].firstWhere((x) => x.label == label);
    c.choose(note, choice.label, choice.facts);
  }

  group('takes back the last spend', () {
    for (final text in [
      ...['undo', 'Undo', 'Undo the spending', 'undo that', 'Undo that please'],
      ...['undo last', 'please undo it', 'cancel that', 'Cancel the last one'],
      ...[
        'delete that',
        'remove it',
        'Remove the last spending',
        'delete last',
      ],
      ...['delete my last expense', 'can you delete that?', 'scrap that'],
      ...['take it back', 'take that back', 'oops, undo that', 'undo pls'],
      ...['oh no, remove that', 'never mind', 'Nevermind', 'forget it'],
      ...['that was a mistake', 'I want to undo the last transaction'],
      ...["I didn't buy that", 'undo what I just added', "don't add that"],
      ...['padam', 'padam tu', 'buang yang tadi', 'batalkan', 'batal'],
      ...['tak jadi', 'tak jadi beli', 'tolong padam yang tadi', 'hapuskan tu'],
      ...['buang spending tadi la', 'tarik balik', 'udno', 'undoo'],
      ...['undo that spending', 'Undo last spending!', 'I want to undo'],
    ]) {
      test('“$text”', () {
        say('Petrol 50');
        say('Lunch 18');
        say(text);
        expect(records(), ['Petrol 50.0']);
        expect(said(), contains('“Lunch”, RM 18'));
        expect(said(), contains('Eating out has RM 600 left'));
        expect(c.waiting, isEmpty);
        expect(c.personal.balance(c.wallets.first.id), 95000);
      });
    }
  });

  group('no request, so it is read as before', () {
    for (final text in [
      ...['Lunch 18', 'lunch rm18', 'Undies 20', 'Udon 12', 'Set lunch 18'],
      ...['Budget meal 12', 'Budget hotel 150', 'New shoes 200', 'Pet food 30'],
      ...['New wallet 50', 'Leather wallet 80', 'New wallet leather 50'],
      ...['Cancellation fee 50', 'Buang sampah 20', 'Jar 12', 'Cookie jar 15'],
      ...['Goal post 90', 'Wall removal 300', 'Remove wallpaper 300'],
      ...[
        'Movie tickets 40',
        'Change tyre 200',
        'Tukar tayar 200',
        'Hi tea 60',
      ],
      ...[
        'Salary 5000',
        'Lent Ali 50',
        'Withdrew 200 from Bank',
        'Ali owes me 50',
      ],
      ...['Ice cream for the kids 12', 'Coffee was 12', 'Bill 90', 'Rent 900'],
      ...[
        'Good food 30',
        'Thanksgiving dinner 80',
        'Fine 100',
        'Nice shirt 40',
      ],
      ...[
        'Help desk 20',
        'Paid back Mei 30',
        'Hello Kitty bag 60',
        '18',
        'Lunch',
      ],
      ...[
        'Best Buy 30',
        'Category 5 cable 20',
        'Morning coffee 6',
        'Budget 2000',
      ],
      ...['Show ticket 80', 'Any time fitness 90', 'Tabung masjid 10'],
      ...['Total petrol 50', 'Check up 80', 'Lagi satu kopi 5', 'Left shoe 20'],
      ...['How to train your dragon 20', 'Flowers', 'Wifi', 'Add lunch 18'],
      ...['Paid Bank 50', 'topup 30', 'Reset 20', 'Same day delivery 12'],
      ...['presents', 'groceries', 'wrong category', 'should be fun'],
      ...['not groceries', 'change to fun', 'move it to Eating out'],
      ...['Save 20', 'Put petrol 50', 'Tambah angin 2', 'Buat gigi 300'],
    ].where((t) => t != 'Save 20' && t != 'Budget 2000')) {
      test('“$text”', () {
        say('Petrol 50');
        expect(
          readOrder(
            text,
            c.book,
            c.personal,
            records: c.mySpends,
            nameOf: c.nameOf,
            now: now,
          )?.what,
          isNull,
        );
      });
    }
  });

  test('says what it is adding, not that it is adding it', () {
    say('Add lunch 18');
    say('Tambah nasi lemak 8');
    expect(records(), ['Lunch 18.0', 'Nasi lemak 8.0']);
  });

  test('undo, bring it back, and undo further', () {
    say('Petrol 50');
    say('Lunch 18');
    say('undo');
    expect(c.canTakeBack(c.notes.last), isTrue);
    expect(c.takeBackLabel(c.notes.last), 'Bring it back');
    c.takeBack(c.notes.last);
    expect(records(), ['Petrol 50.0', 'Lunch 18.0']);
    expect(c.canTakeBack(c.notes.first), isFalse);

    say('undo');
    expect(records(), ['Petrol 50.0']);
    // It could mean two things now.
    say('undo');
    expect(c.choices(c.notes.last).map((x) => x.label), [
      'Bring it back',
      'Remove Petrol 50 too',
    ]);
    tap('Remove Petrol 50 too');
    expect(records(), isEmpty);
    say('bring it back');
    expect(records(), ['Petrol 50.0']);
    say('undo');
    say('undo');
    expect(records(), ['Petrol 50.0']);
  });

  test('with nothing written down, there is nothing to undo', () {
    say('undo');
    expect(said(), contains('nothing to undo'));
    say('delete lunch');
    expect(said(), contains('nothing to undo'));
  });

  test('undo covers a whole message', () {
    say('Lunch 18, petrol 50');
    say('undo');
    expect(records(), isEmpty);
    expect(said(), contains('“Lunch”, RM 18 and “Petrol”, RM 50'));
    say('bring it back');
    expect(records(), ['Lunch 18.0', 'Petrol 50.0']);
  });

  test('undo of money in, a loan and a move', () {
    for (final (text, name) in [
      ('Salary 5000 Bank', 'Salary'),
      ('Lent Ali 50', 'Lent Ali'),
      ('Withdrew 200 from Bank', 'Took out cash'),
    ]) {
      say(text);
      expect(records(), hasLength(1));
      say('undo');
      expect(records(), isEmpty);
      expect(c.personal.debts, isEmpty);
      expect(said(), contains(name));
    }
    say('bring it back');
    expect(records(), ['Took out cash 200.0']);
  });

  test('a spend from another day is only removed after asking', () {
    say('Lunch 18');
    now = DateTime(2026, 12, 25, 9);
    say('undo');
    expect(records(), hasLength(1));
    expect(said(), contains('23 December'));
    tap('Keep it');
    expect(records(), hasLength(1));
    say('undo');
    say('yes');
    expect(records(), isEmpty);
  });

  test('undo drops a message that still has a question', () {
    say('Petrol 50');
    say('Flowers 40');
    expect(c.waiting, hasLength(1));
    say('undo that');
    expect(c.waiting, isEmpty);
    expect(records(), ['Petrol 50.0']);
    expect(said(), contains('“Flowers 40”'));
  });

  test('undo takes back a moved category, not the spend', () {
    say('Ayam 50');
    say('should be eating out');
    expect(c.book.entries.single.budget, 'eating');
    say('undo');
    expect(c.book.entries.single.budget, 'groceries');
    expect(records(), ['Ayam 50.0']);
  });

  test('deletes by name', () {
    say('Lunch 18');
    say('Petrol 50');
    say('Nasi lemak 8');
    say('delete lunch');
    expect(records(), ['Petrol 50.0', 'Nasi lemak 8.0']);
    say('undo');
    expect(records(), contains('Lunch 18.0'));
    say('undo the petrol spending');
    expect(records(), ['Lunch 18.0', 'Nasi lemak 8.0']);
    say('padam nasi lemak 8');
    expect(records(), ['Lunch 18.0']);
    say('delete the dinner');
    expect(said(), contains('can’t find “The dinner”'));
    tap('Lunch 18');
    expect(records(), isEmpty);
  });

  test('asks which one when two fit', () {
    say('Coffee 5');
    say('Coffee 7');
    say('delete coffee');
    expect(said(), 'Which one do you mean?');
    tap('Coffee 5');
    expect(records(), ['Coffee 7.0']);
    say('Coffee 9');
    say('delete coffee 7');
    expect(records(), ['Coffee 9.0']);
  });

  group('changes the last one', () {
    for (final (text, record) in [
      ('change it to 20', 'Lunch 20.0'),
      ('make it 20', 'Lunch 20.0'),
      ('it should be 20', 'Lunch 20.0'),
      ('should be RM20', 'Lunch 20.0'),
      ('actually 20', 'Lunch 20.0'),
      ('sorry, 20', 'Lunch 20.0'),
      ('it was 20 not 18', 'Lunch 20.0'),
      ('20 not 18', 'Lunch 20.0'),
      ('not 18, 20', 'Lunch 20.0'),
      ('Lunch should be 20', 'Lunch 20.0'),
      ('actually lunch was 20', 'Lunch 20.0'),
      ('change lunch to 20', 'Lunch 20.0'),
      ('change the price to 20.50', 'Lunch 20.5'),
      ('tukar jadi 20', 'Lunch 20.0'),
      ('sepatutnya 20', 'Lunch 20.0'),
      ('ubah harga ke 20', 'Lunch 20.0'),
      ('rename it to Dinner', 'Dinner 18.0'),
      ('call it Dinner', 'Dinner 18.0'),
      ('rename lunch to Dinner', 'Dinner 18.0'),
      ('tukar nama jadi Dinner', 'Dinner 18.0'),
    ]) {
      test('“$text”', () {
        say('Petrol 50');
        say('Lunch 18');
        say(text);
        expect(records(), ['Petrol 50.0', record]);
        say('undo');
        expect(records(), ['Petrol 50.0', 'Lunch 18.0']);
      });
    }

    for (final (text, day) in [
      ('that was yesterday', '2026-12-22'),
      ('yesterday', '2026-12-22'),
      ('semalam', '2026-12-22'),
      ('it was on Monday', '2026-12-21'),
      ('change the date to 20 dec', '2026-12-20'),
      ('move it to yesterday', '2026-12-22'),
      ('lunch was yesterday', '2026-12-22'),
      ('2 days ago', '2026-12-21'),
      ('tukar tarikh ke 20hb', '2026-12-20'),
    ]) {
      test('“$text”', () {
        say('Lunch 18');
        say(text);
        expect(c.book.entries.single.day, day);
        say('undo');
        expect(c.book.entries.single.day, '2026-12-23');
      });
    }

    for (final text in [
      ...['use cash', 'it was from cash', 'paid with cash', 'cash'],
      ...['I paid with cash not bank', 'change the wallet to cash'],
      ...['guna tunai', 'tukar dompet ke tunai'],
    ]) {
      test('“$text”', () {
        say('Lunch 18');
        say(text);
        expect(c.book.entries.single.wallet, c.wallets.last.id);
      });
    }

    test('asks what is missing', () {
      say('Lunch 18');
      say('wrong amount');
      say('21');
      expect(records(), ['Lunch 21.0']);
      say('wrong date');
      tap('Yesterday');
      expect(c.book.entries.single.day, '2026-12-22');
    });
  });

  group('makes a category', () {
    for (final (text, name, sen) in [
      ('new category Pets', 'Pets', 0),
      ('Create a new category called pets', 'Pets', 0),
      ('create category for pets', 'Pets', 0),
      ('add a category: Pets', 'Pets', 0),
      ('add pets category', 'Pets', 0),
      ('add pets as a new category', 'Pets', 0),
      ('can you make a new category “Pets”?', 'Pets', 0),
      ('new category Pets 200', 'Pets', 20000),
      ('create category pets with RM200 a month', 'Pets', 20000),
      ('create a budget for pets 200', 'Pets', 20000),
      ('tambah kategori Kucing', 'Kucing', 0),
      ('buat kategori baru untuk kucing', 'Kucing', 0),
      ('tambah kategori kucing 200', 'Kucing', 20000),
    ]) {
      test('“$text”', () {
        say(text);
        expect(category(name)?.monthly, sen);
        say('undo');
        expect(category(name), isNull);
      });
    }

    test('and asks for the name and the amount', () {
      say('Create a new category');
      expect(said(), contains('call the new category'));
      say('pets');
      expect(category('Pets'), isNotNull);
      expect(said(), contains('How much'));
      say('200');
      expect(category('Pets')!.monthly, 20000);
      say('Pet food 30');
      expect(c.book.entries.single.budget, category('Pets')!.id);
      say('new category');
      say('Gifts');
      tap('Not now');
      expect(category('Gifts')!.monthly, 0);
      // What was spent there keeps its name, and "undo" brings it back.
      say('delete category pets');
      expect(category('Pets'), isNull);
      expect(said(), contains('stays in your history'));
      expect(c.book.budget(c.book.entries.single.budget)!.name, 'Pets');
      say('undo');
      expect(category('Pets')!.monthly, 20000);
      say('delete the gifts category');
      expect(category('Gifts'), isNull);
    });

    test('another message leaves the question', () {
      say('new category');
      say('Lunch 18');
      expect(records(), ['Lunch 18.0']);
      expect(c.openNote, isNull);
      say('new category');
      say('undo');
      expect(records(), ['Lunch 18.0']);
      say('new category');
      say('cancel');
      say('Petrol 20');
      expect(records(), ['Lunch 18.0', 'Petrol 20.0']);
      expect(c.book.budgets, hasLength(6));
    });

    test('not twice', () {
      say('new category food');
      say('undo');
      say('new category fun');
      expect(said(), contains('already have Fun'));
      expect(c.book.budgets, hasLength(6));
    });

    test('for the spend that waits for one', () {
      say('Flowers 40');
      say('new category Garden');
      expect(c.waiting, isEmpty);
      expect(c.book.entries.single.budget, category('Garden')!.id);
      say('Ayam 50');
      say('wrong category');
      say('create a new category');
      say('Party');
      expect(c.waiting, isEmpty);
      expect(c.book.entries.last.budget, category('Party')!.id);
    });

    test('renames one', () {
      say('rename fun to Hobbies');
      expect(category('Hobbies')!.id, 'fun');
      say('delete category health');
      expect(category('Health'), isNull);
    });
  });

  test('budgets', () {
    for (final (text, id, sen) in [
      ('food budget 500', 'eating', 50000),
      ('set eating out budget to 550', 'eating', 55000),
      ('set budget for groceries to rm400', 'groceries', 40000),
      ('increase food budget by 50', 'eating', 60000),
      ('add 100 to transport budget', 'transport', 30000),
      ('reduce transport budget by 50', 'transport', 25000),
      ('change transport budget to 1k', 'transport', 100000),
      ('bajet makan 650', 'eating', 65000),
      ('tetapkan bajet untuk barang dapur 300', 'groceries', 30000),
      ('limit fun to 100', 'fun', 10000),
    ]) {
      say(text);
      expect(c.book.budget(id)!.monthly, sen, reason: text);
    }
    expect(c.book.entries, isEmpty);
    say('set a budget');
    tap('Health');
    say('80');
    expect(c.book.budget('health')!.monthly, 8000);
    say('undo');
    expect(c.book.budget('health')!.monthly, 0);
    say('set hotel budget to 300');
    tap('+ Add “Hotel”');
    expect(category('Hotel')!.monthly, 30000);
  });

  test('questions', () {
    say('Lunch 18');
    say('Grab 12');
    say('dinner 30 yesterday');
    say('Lent Ali 50');
    void ask(String text, String answer) {
      final before = records();
      say(text);
      expect(said(), contains(answer), reason: text);
      expect(c.waiting, isEmpty, reason: text);
      expect(records(), before, reason: text);
    }

    ask('how much is left?', 'You have RM 740 left, with 8 days to go');
    ask('balance', 'You have RM 740 left');
    ask('my budget', 'You have RM 740 left');
    ask('how am i doing?', 'You have RM 740 left');
    ask('where did my money go?', 'This month: RM 60 spent');
    ask("what's my balance in cash", 'Cash has RM 50');
    ask('siapa hutang saya', 'Ali owes you');
    ask('aku hutang siapa', 'You don’t owe');
    ask('show lunch', 'spent on “lunch”');
    ask('show history', 'big number');
    ask('how much left for food?', 'Eating out has RM 552 left of RM 600');
    ask('berapa baki makan', 'Eating out has RM 552 left');
    ask('baki', 'RM 740');
    ask('how much do I have left for transport', 'Transport has RM 188');
    ask('what did I spend today?', 'Today: RM 30 spent.\nLunch 18\nGrab 12');
    ask('how much did I spend yesterday', 'Yesterday: RM 30 spent');
    ask('how much did I spend on food?', 'RM 48 spent on Eating out');
    ask('how much did I spend on grab this week', 'RM 12 spent on “grab”');
    ask('berapa dah belanja bulan ni', 'This month: RM 60 spent');
    ask('how much did I spend last month', 'November: nothing spent');
    ask('how much is in cash?', 'Cash has RM 50');
    ask('wallet balance', 'RM 940 in all your wallets');
    ask('who owes me?', 'Ali owes you RM 50');
    ask('how much does Ali owe me?', 'Ali owes you RM 50');
    ask('who do I owe?', 'You don’t owe anyone');
    ask('what bills are left?', 'No bills left');
    ask('can I afford shoes 200?', 'Which category');
    ask('can I spend 200 on petrol?', 'Transport over by RM 12');
    ask('boleh beli lunch 20 tak?', 'Eating out would still have RM 532');
    ask('what can you do?', 'Undo');
    ask('how do I add salary?', 'Salary 5000');
    ask('hello', 'Hey!');
    ask('thanks!', 'Anytime');
    ask('delete everything', 'one thing at a time');
    ask('delete my wallet', 'Wallets');
    ask('change language', 'Settings');
  });

  test('wallet amounts stay hidden', () {
    c.set('hide', '1');
    say('how much is in cash?');
    expect(said(), contains('hidden'));
  });

  test('savings and wallets', () {
    say('new savings goal Japan 5000');
    expect(c.book.jars.single.target, 500000);
    say('save 50 for Japan');
    say('put 100 into japan');
    expect(c.book.saved(c.book.jars.single), 15000);
    say('how much have I saved?');
    expect(said(), contains('Japan: RM 150 of RM 5,000'));
    say('take 30 from japan');
    expect(c.book.saved(c.book.jars.single), 12000);
    say('undo');
    expect(c.book.saved(c.book.jars.single), 15000);
    say('save 50 for bali');
    tap('Yes, make it');
    say('800');
    expect(c.book.jars, hasLength(2));
    say('add a wallet called TNG');
    say('40');
    expect(c.wallets.last.name, 'TNG');
    expect(c.personal.balance(c.wallets.last.id), 4000);
    expect(c.book.entries.where((e) => e.kind == Kind.spend), isEmpty);
  });

  test('new wallets and jars, the Malay way round', () {
    say('Dompet baru TNG');
    say('40');
    expect(c.wallets.last.name, 'TNG');
    say('Tabung baru Cuti 2000');
    expect(c.book.jars.single.target, 200000);
    // Bought, not made.
    say('Dompet baru kulit 50');
    expect(c.wallets.last.name, 'TNG');
  });

  test('says more than one thing at once', () {
    say('Coffee 5');
    say('Petrol 50');
    say('Lunch 18');
    say('delete lunch and petrol');
    expect(records(), ['Coffee 5.0']);
    say('bring them back');
    expect(records(), hasLength(3));
    say('delete the last two spendings');
    expect(records(), ['Coffee 5.0']);
  });

  test('puts right what it was', () {
    say('Lunch 18');
    say('actually it was dinner');
    expect(records(), ['Dinner 18.0']);
    say('it was brunch, not dinner');
    expect(records(), ['Brunch 18.0']);
    say('change brunch to fun');
    expect(c.book.entries.single.budget, 'fun');
    say('edit it');
    tap('The amount');
    say('25');
    expect(records(), ['Brunch 25.0']);
    say('i made a mistake');
    tap('The category');
    tap('Eating out');
    expect(c.book.entries.single.budget, 'eating');
    say('edit brunch');
    tap('Remove it');
    expect(records(), isEmpty);
  });

  test('offers a category that was not asked for in so many words', () {
    say('create gifts');
    expect(category('Gifts'), isNull);
    tap('Yes, make it');
    expect(category('Gifts'), isNotNull);
    say('250');
    expect(category('Gifts')!.monthly, 25000);
  });

  test('again', () {
    say('Coffee 5');
    say('same again');
    expect(records(), ['Coffee 5.0', 'Coffee 5.0']);
    say('undo');
    expect(records(), ['Coffee 5.0']);
  });

  test('a talk survives closing the app, and a backup', () {
    say('Lunch 18');
    say('undo');
    final back = decodeBackup(encodeBackup(c.personal.items, c.now));
    expect(back.whereType<Setting>().any((s) => s.id == 'notes'), isTrue);
    final note = Note.read(c.notes.last.toJson())!;
    expect(note.reply, said());
    expect(note.change!.parts, isNotEmpty);
  });

  test('nothing is taken back once it was changed by hand', () {
    say('Lunch 18');
    say('change it to 20');
    final e = c.book.entries.single;
    c.spend(
      sen: 2500,
      name: 'Lunch',
      budget: 'eating',
      wallet: e.wallet,
      edit: e,
    );
    expect(c.canTakeBack(c.notes.last), isFalse);
  });

  test('in Malay', () {
    language = Language.ms;
    say('Nasi lemak 8');
    say('padam yang tadi');
    expect(records(), isEmpty);
    expect(said(), contains('dah buang'));
    say('kategori baru');
    say('Kucing');
    expect(category('Kucing'), isNotNull);
    say('takpe');
    expect(category('Kucing')!.monthly, 0);
    say('berapa baki makan luar?');
    expect(said(), contains('ada lagi RM 600'));
    say('hari ni spend apa?');
    expect(said(), contains('takde spending'));
    say('Boleh buat apa?');
    expect(said(), contains('Macam-macam'));
  });

  group('stands up to anything', () {
    test('damaged answers never keep the chat from opening', () {
      say('Lunch 18');
      Object? note({Object? change, String? what, String? want}) => {
        'id': 'n',
        'day': '2026-12-23',
        'at': now.millisecondsSinceEpoch + 1000,
        'said': 'Hi',
        'reply': 'Hey',
        'do': ?what,
        'want': ?want,
        'change': ?change,
      };
      for (final saved in [
        '{',
        '{}',
        '[1, null, "x"]',
        '[{"id": "n", "day": "soon", "at": 1, "reply": "Hey"}]',
        '[{"id": "n", "day": "2026-12-23", "at": 1, "reply": "Hey", "me": 1}]',
        for (final change in <Object?>[
          1,
          {'own': 1},
          {
            'own entry x': [1, null],
          },
          {
            'own entry x': [<String, Object?>{}, null],
          },
          {
            'own nothing x': [<String, Object?>{}, null],
          },
          {
            'own setting ready': [
              {'value': ''},
              null,
            ],
          },
        ])
          jsonEncode([note(change: change, what: 'remove')]),
        for (final what in ['', for (final d in Do.values) d.name])
          for (final want in Want.values)
            jsonEncode([note(what: what, want: want.name)]),
      ]) {
        c.set('notes', saved);
        for (final n in c.notes) {
          if (c.asksFor(n)) c.choices(n);
          c.tries(n);
          expect(c.canTakeBack(n), isFalse, reason: saved);
        }
        expect(records(), ['Lunch 18.0']);
      }
      c.set('notes', '{');
      say('Undo');
      expect(records(), isEmpty);
    });

    test('names are cut to what a field takes, never through an emoji', () {
      final long = '${'a' * 59}😊😊😊';
      say('New category $long');
      say('100');
      expect(c.book.budgets.last.name, 'A${'a' * 58}😊');
      say('New category');
      say(long);
      expect(c.notes.last.reply, isNot(contains('😊😊')));
    });

    test('amounts too big to be real change nothing', () {
      say('Lunch 18');
      for (final text in [
        'Change it to 99999999999999',
        'Food budget 99999999999999',
        'New goal Moon 99999999999999',
        'New wallet Vault 99999999999999',
      ]) {
        say(text);
      }
      expect(records(), ['Lunch 18.0']);
      expect(c.book.budgets.firstWhere((b) => b.id == 'eating').monthly, 60000);
    });
  });

  test('one “undo” takes back a split spend', () {
    say('Dinner 90');
    c.splitSpend(c.book.entries.last, 'Ali', 4000);
    expect(c.book.owedTotal(toMe: true), 4000);
    say('Undo');
    expect(records(), ['Dinner 90.0']);
    expect(c.book.debts, isEmpty);
    say('Bring it back');
    expect(c.book.owedTotal(toMe: true), 4000);
    expect(c.book.spent('eating', c.month), 5000);
  });
}
