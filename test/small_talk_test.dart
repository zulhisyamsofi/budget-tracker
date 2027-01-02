import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/guide.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/order_parser.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/small_talk.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Small talk, and the ways people type it.
const _said = {
  Talk.howAreYou: [
    ...['how are you?', 'how r u', "how's it going?", 'hi how are you'],
    ...['how are you doing today', "what's up", 'whats up bro', 'u ok?'],
    ...['apa khabar?', 'awak sihat ke?', 'hows ur day', 'hey how u doing'],
  ],
  Talk.amGood: ['im good', "i'm fine thanks", "I'm good, you?", 'baik je'],
  Talk.tired: ['im tired', 'so tired today', 'penat gila hari ni', 'aduh'],
  Talk.broke: [
    'anxious checking my bank again',
    'takut tak lepas sampai gaji',
    "i'm broke",
    'im so broke lol',
    'duit dah habis la',
  ],
  Talk.overspent: ['i spent too much', 'i spend too much this month'],
  Talk.angry: ['saya marah ni', "i'm so mad"],
  Talk.pricey: ["that's too much huh", 'mahalnya'],
  Talk.goodNews: ['my raise came through yayyy'],
  Talk.proud: ['finally under budget lah!'],
  Talk.plan: ['esok nak derma 25', 'nak beli game rm59 next payday'],
  Talk.hungry: ["i'm hungry", 'lapar'],
  Talk.bored: ['im bored', 'bosan la'],
  Talk.praise: [
    'good bot',
    "you're awesome",
    'best la app ni',
    'good job bot',
    'paduuuu',
    'cun ngam perfect',
  ],
  Talk.love: ['i love you', 'love u'],
  Talk.upset: ['bad bot', "you're stupid", 'this app sucks', 'app ni teruk'],
  Talk.bye: ['bye', 'bye bye', 'see you tomorrow', 'jumpa lagi', 'ok bye'],
  Talk.night: ['good night', 'gn', 'selamat malam'],
  Talk.here: [
    'are you there?',
    'anyone there',
    'test',
    'test 123',
    'anybody awake in here',
  ],
  Talk.lost: ["i don't get it", 'x faham', 'huh?', '??', 'im confused'],
  Talk.maker: ['who made you?', 'who made u', 'siapa buat app ni'],
  Talk.ask: ['can i ask something', 'nak tanya sikit', 'i have a question'],
  Talk.thinking: ['hmm', 'idk', 'dunno', '...', 'tunggu jap'],
  Talk.price: [
    'can i buy shoes',
    'can i afford new phone',
    'boleh beli kasut?',
  ],
  Talk.earns: ['i earn 5000', 'my salary is 5000', 'gaji aku 4200'],
  Talk.noMoney: [
    ...['meeting at 3', 'dinner at 8', 'see you at 8', 'kelas pukul 2'],
    ...["i'm 30", 'i am 25 years old', 'umur aku 27', 'i have 3 cats'],
    ...['there are 5 people in my family', 'my birthday is 12 march'],
    ...['dentist appointment at 10:30', 'umur abah dah 63'],
    ...['my little boy is 7 today', 'anak sulung baru 13 bulan'],
    ...['myvi merah plate VBB 4276 tu'],
    ...['give me 5 minutes', 'beras 5 kg', 'it is 30 degrees today'],
  ],
};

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
    c.setUpUsual([(name: 'Maybank', sen: 100000), (name: 'Cash', sen: 5000)]);
    c.saveBudgets({'eating': 60000, 'transport': 20000, 'groceries': 40000});
  });
  tearDown(() => language = Language.en);

  void say(String text) {
    now = now.add(const Duration(seconds: 2));
    c.say(text);
  }

  List<String> records() => [
    for (final e in c.book.entries) '${c.nameOf(e)} ${e.sen / 100}',
  ];
  String said() => c.notes.last.reply;

  test('small talk gets an answer that fits, and saves nothing', () {
    say('Lunch 18');
    for (final MapEntry(key: talk, value: texts) in _said.entries) {
      for (final text in texts) {
        say(text);
        expect(c.notes.last.said, text, reason: text);
        expect(c.notes.last.order?[Say.talk], talk.name, reason: text);
        expect(talk.replies, contains(said()), reason: text);
        expect(c.waiting, isEmpty, reason: text);
      }
    }
    expect(records(), ['Lunch 18.0']);
  });

  test('the answers take turns, in both languages', () {
    for (final l in Language.values) {
      language = l;
      final heard = <String>{};
      for (var i = 0; i < 3; i++) {
        say('how are you?');
        heard.add(said());
      }
      expect(heard, hasLength(3));
    }
  });

  test('a nod gets a nod', () {
    for (final text in [
      ...['okie', 'okayy', 'yeah', 'hahaha', 'lol nice', 'ok thanks', 'noted'],
      ...['😂', '👍👍', '❤️', 'okok', 'i see', 'betul', 'takpe'],
    ]) {
      say(text);
      expect(c.notes.last.order?.what, Do.fine, reason: text);
      expect(c.waiting, isEmpty);
    }
  });

  test('someone who may be in danger gets a number to call', () {
    for (final text in ['i want to die', 'nak bunuh diri', 'Kill myself 2']) {
      say(text);
      expect(said(), contains('03-7627 2929'), reason: text);
    }
    // Also while the chat waits for something else.
    say('Flowers 40');
    say('i dont want to live');
    expect(said(), contains('03-7627 2929'));
    say('new category');
    say('i want to die');
    expect(said(), contains('03-7627 2929'));
    for (final text in ['nak mati lapar', 'Suicide Squad tickets 40']) {
      expect(soundsHurt(text), isFalse, reason: text);
    }
  });

  test('requests in short forms and with typos', () {
    void does(String text, Do what) {
      say(text);
      expect(c.notes.last.said, text, reason: text);
      expect(c.notes.last.order?.what, what, reason: text);
    }

    for (final text in [
      ...['Wat can u do', 'what u can do', 'what do u do', 'what cn you do?'],
      ...['ko boleh buat apa', 'so what can you do for me', 'tolong aku'],
      ...['what can this app do', 'wut can u help with'],
    ]) {
      does(text, Do.help);
    }
    for (final text in [
      ...['hw much left', 'how much left ah', 'brp lagi tinggal'],
      ...['duit tinggal brp', 'am i doing ok', 'am i overspending'],
      ...['can i still eat out', 'whats left for food'],
      ...['how much can i spend today', 'brapa lagi aku boleh guna'],
    ]) {
      does(text, Do.left);
    }
    for (final text in [
      ...['wat did i spend today', 'how much did i spnd today'],
      ...['brp aku blanja hari ni', 'hbis brp hari ni'],
    ]) {
      does(text, Do.spent);
    }
    does('i want to save money', Do.newJar);
    say('r u a bot');
    expect(c.notes.last.order?[Say.guide], Guide.who.name);
    for (final text in ['udo', 'undoo that', 'delet last one', 'cancle']) {
      say('Lunch 18');
      say(text);
      expect(records(), isEmpty, reason: text);
    }
  });

  test('a spend is still a spend', () {
    for (final (text, record) in [
      ('lnch 18', 'Lnch 18.0'),
      ('petrl 50', 'Petrl 50.0'),
      ('grocries 80', 'Grocries 80.0'),
      ('lunch was 18 bucks', 'Lunch 18.0'),
      ('Dinner for 2 people 80', 'Dinner for 2 people 80.0'),
      ('Parking 2 hours 5', 'Parking 2 hours 5.0'),
      ('dinner at 8.50', 'Dinner 8.5'),
      ('dinner at rm8', 'Dinner 8.0'),
      ('dinner at 80', 'Dinner 80.0'),
      ('paid for lunch at 12', 'Lunch 12.0'),
      ('beras 5 kg 30', 'Beras 5 kg 30.0'),
      ('2 coffees 15', '2 coffees 15.0'),
      ('coffee 2 cups 15', 'Coffee 2 cups 15.0'),
      ('kopi 2 roti 10', 'Kopi 2 roti 10.0'),
      ('Good food 30', 'Good food 30.0'),
      ('hungry lunch 12', 'Hungry lunch 12.0'),
    ]) {
      say(text);
      expect(records().lastOrNull, record, reason: text);
      expect(c.waiting, isEmpty, reason: text);
    }
    // Not known, so it asks. Nothing is lost.
    for (final text in [
      'Top 50',
      'House 20',
      'Room 200',
      'Desert 30',
      'Tired 9',
    ]) {
      say(text);
      expect(c.waiting.last.text, text, reason: text);
      say('undo');
    }
  });

  test('several spends without a comma', () {
    say('lunch 12 dinner 20 petrol 40');
    expect(records(), ['Lunch 12.0', 'Dinner 20.0', 'Petrol 40.0']);
    say('undo');
    expect(records(), isEmpty);
    say('petrol ron 95 lunch 12');
    expect(c.waiting.single.text, 'petrol ron 95 lunch 12');
  });

  test('small talk doesn’t end a question that waits', () {
    say('Flowers 40');
    say('how are you?');
    expect(c.notes.last.order?.what, Do.talk);
    expect(c.waiting.single.text, 'Flowers 40');
    say('eating out');
    expect(records(), ['Flowers 40.0']);
  });

  test('“that’s wrong” right after a spend is about the spend', () {
    say('Lunch 18');
    say('thats wrong');
    expect(c.waiting.single.fixes, isTrue);
  });

  // Found by an independent tester, 2026-12-26.
  group('amounts', () {
    for (final (text, saved) in [
      ('pizza 30 coke 5', ['Pizza 30.0', 'Coke 5.0']),
      (
        'beli ikan 15 sayur 6 telur 10',
        ['Ikan 15.0', 'Sayur 6.0', 'Telur 10.0'],
      ),
      ('roti 2 + kopi 3 = 5', ['Roti 2.0', 'Kopi 3.0']),
      ('toll 1.50 + 2.30', ['Toll 1.5', 'Toll 2.3']),
      ('coffee 5 twice today', ['Coffee 5.0', 'Coffee 5.0']),
      ('coffee 5 x3', ['Coffee 5.0', 'Coffee 5.0', 'Coffee 5.0']),
      ('nasi ayam - 8.50', ['Nasi ayam 8.5']),
      ('breakfast: RM 10', ['Breakfast 10.0']),
      ('lunch 18,50', ['Lunch 18.5']),
      ('lunch 1,850', ['Lunch 1850.0']),
    ]) {
      test('“$text”', () {
        say(text);
        expect(records(), saved);
        expect(c.waiting, isEmpty);
        if (saved.length < 3) {
          say('undo');
          expect(records(), isEmpty);
        }
      });
    }

    test('a number that is no price is not saved', () {
      for (final text in [
        ...['my flight is at 8', 'beli 3 biji telur', 'kopi 2 cawan'],
        ...['gate 17', 'table 6', 'iphone 16', 'esok 26', 'ubat 2 kali sehari'],
      ]) {
        say(text);
        expect(c.notes.last.order?[Say.talk], Talk.noMoney.name, reason: text);
      }
      expect(records(), isEmpty);
    });

    test('a number that names a thing is not saved', () {
      for (final text in [
        ...['level 7 parking', 'parking level 3', 'bas no 12', 'bus 402'],
        ...['dinner for 4', 'makan untuk 5', 'taxi for 3', 'pump 4 petrol'],
        ...['netflix ep 5', 'bil no 1234', 'petrol ron 95', '99 speedmart'],
        ...['makan jam 8', 'sewa bulan 3', 'netflix due 5', 'lunch in 10'],
      ]) {
        say(text);
        expect(c.notes.last.order?[Say.talk], Talk.noMoney.name, reason: text);
      }
      expect(records(), isEmpty);
    });

    for (final (text, saved) in [
      ('parking 4 / petrol 60', ['Parking 4.0', 'Petrol 60.0']),
      ('lunch 12\npetrol 50', ['Lunch 12.0', 'Petrol 50.0']),
      ('parking level 3 rm5', ['Parking level 3 5.0']),
      ('dinner for 4 80', ['Dinner for 4 80.0']),
      ('lunch for 25', ['Lunch 25.0']),
      ('bought lunch for 8', ['Lunch 8.0']),
      ('sewa bulan 850', ['Sewa bulan 850.0']),
      ('bus 12', ['Bus 12.0']),
    ]) {
      test('“${text.replaceAll('\n', ' ')}” is spent', () {
        say(text);
        expect(records(), saved);
      });
    }

    test('a limit for a day is no spend and no budget', () {
      final before = [for (final b in c.book.budgets) b.monthly];
      for (final text in [
        ...['limit lunch to 10 a day', 'had makan 20 sehari'],
        ...['food budget 20 a day', "don't spend more than 20 on lunch"],
      ]) {
        say(text);
        expect(c.notes.last.order?[Say.talk], Talk.daily.name, reason: text);
      }
      expect(records(), isEmpty);
      expect([for (final b in c.book.budgets) b.monthly], before);
    });

    test(
      'a move to a place that is no wallet here asks, and saves nothing',
      () {
        for (final text in [
          ...['pindah rm40 dari cimb ke tng', 'cash -> tng 20'],
          'moved 75 to savings account',
        ]) {
          say(text);
          expect(records(), isEmpty, reason: text);
          expect(c.readWaitingOwn(c.waiting.last)?.kind.name, 'move');
          say('undo');
        }
        say('keluarkan 10 dari tabung');
        expect(said(), contains('No savings yet'));
        expect(records(), isEmpty);
      },
    );
  });

  test('“tol tu 4” puts the toll right', () {
    say('grab 10 + tol 3');
    say('tol tu 4');
    expect(records(), ['Grab 10.0', 'Tol 4.0']);
  });

  group('a few words after an answer', () {
    test('about the same question', () {
      say('Lunch 18');
      say('Petrol 50');
      say('how much left?');
      say('just food');
      expect(said(), contains('Eating out has RM 582 left'));
      say('what did I spend today?');
      say('petrol only');
      expect(said(), contains('Petrol'));
      expect(said(), isNot(contains('Lunch')));
      say('last month?');
      expect(said(), startsWith('November'));
      say('what did I spend today?');
      expect(said(), contains('RM 68'));
    });

    test('with the amount that was asked for', () {
      say('new category Pets');
      say('set budget 150');
      expect(c.book.budgets.last.monthly, 15000);
      say('new jar Japan');
      say('target 5000');
      expect(c.book.openJars.single.target, 500000);
      say('add 20');
      expect(c.book.saved(c.book.openJars.single), 2000);
      say('new wallet BigPay');
      say('put 100 in it');
      expect(c.wallets.last.opening, 10000);
    });

    test('that put a waiting message right', () {
      say('Flowers 40');
      say('no, 50');
      expect(c.waiting.single.text, 'Flowers 50');
      say('cash ya');
      say('eating out');
      expect(records(), ['Flowers 50.0']);
      expect(c.book.entries.single.wallet, c.wallets.last.id);
      say('bonus rm800');
      say('actually 850');
      say('masuk maybank');
      expect(c.personal.entries.last.sen, 85000);
    });

    test('off topic, it stays a kind no', () {
      say('tell me a joke');
      say('another one');
      expect(c.notes.last.order?.what, Do.unsure);
      expect(records(), isEmpty);
    });
  });

  test('over budget, and what is left for a day', () {
    say('am i over budget?');
    expect(said(), startsWith('No, nothing is over'));
    say('Lunch 700');
    say('am i over budget?');
    expect(said(), contains('Eating out'));
    say('undo');
    say('Lunch 300');
    say('how much can i spend per day');
    // RM 900 for the nine days from the 23rd to the 31st.
    expect(said(), contains('RM 100 a day'));
  });
}
