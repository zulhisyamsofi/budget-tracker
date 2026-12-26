import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whole little chats, and what is in the records after them.
/// Each line under a name: messages with | between them, then the records.
const _chats = {
  'amounts in words': {
    'lunch ten ringgit': ['Lunch 10 eating 23'],
    'lunch 6 ringgit': ['Lunch 6 eating 23'],
    'sewa seribu dua ratus': ['Sewa 1200 bills 23'],
    'makan|dua belas': ['Makan 12 eating 23'],
    'sewa 1k': ['Sewa 1000 bills 23'],
  },
  'the day in the message': {
    'Lunch 18 on 3 December': ['Lunch 18 eating 3'],
    'dinner 80 last friday': ['Dinner 80 eating 18'],
    'lunch 12 2 days ago': ['Lunch 12 eating 21'],
    'kfc 22 ahad': ['Kfc 22 eating 20'],
    'petrol 50 pagi tadi': ['Petrol 50 transport 23'],
  },
  'several in one message': {
    'mee 6 ringgit campur air 2 ringgit|eating out': [
      'Air 2 eating 23',
      'Mee 6 eating 23',
    ],
    'parking 4 / petrol 60': [
      'Parking 4 transport 23',
      'Petrol 60 transport 23',
    ],
    'nasi goreng rm7 dgn teh ais rm2.50': [
      'Nasi goreng 7 eating 23',
      'Teh ais 2.5 eating 23',
    ],
  },
  'a list, also when a field dropped its line breaks': {
    'Nasi Ayam 20\nTeh o ais 5\nBurnt Cheesecake 13': [
      'Burnt Cheesecake 13 eating 23',
      'Nasi Ayam 20 eating 23',
      'Teh o ais 5 eating 23',
    ],
    'Nasi Ayam 20, Teh o ais 5, Burnt Cheesecake 13': [
      'Burnt Cheesecake 13 eating 23',
      'Nasi Ayam 20 eating 23',
      'Teh o ais 5 eating 23',
    ],
    'Nasi Ayam 20 Teh o ais 5 Burnt Cheesecake 13': [
      'Burnt Cheesecake 13 eating 23',
      'Nasi Ayam 20 eating 23',
      'Teh o ais 5 eating 23',
    ],
    'Nasi Ayam 20Teh o ais 5Burnt Cheesecake 13': [
      'Burnt Cheesecake 13 eating 23',
      'Nasi Ayam 20 eating 23',
      'Teh o ais 5 eating 23',
    ],
    '1. Nasi Ayam RM20\r\n2. Teh o ais RM5\r\n3. Burnt Cheesecake RM13\r\nTotal 38':
        [
          'Burnt Cheesecake 13 eating 23',
          'Nasi Ayam 20 eating 23',
          'Teh o ais 5 eating 23',
        ],
    'Yesterday\nNasi 20\nPetrol 50': [
      'Nasi 20 eating 22',
      'Petrol 50 transport 22',
    ],
    'Nasi 20\nTeh o ais\nPetrol 50': [
      'Nasi 20 eating 23',
      'Petrol 50 transport 23',
    ],
    'fish and chips 12, petrol 50': [
      'Fish and chips 12 eating 23',
      'Petrol 50 transport 23',
    ],
    'Dinner at 8\nLunch 12': ['Lunch 12 eating 23'],
    'My budgets:\nFood 500\nFun 100': <String>[],
    'Nasi 20\nTeh 5|undo': <String>[],
    // These are one.
    'lunch 7Eleven 12': ['Lunch 7Eleven 12 eating 23'],
    'makan 3 orang 45': ['Makan 3 orang 45 eating 23'],
    'susu, roti, telur 24': ['Susu roti telur 24 eating 23'],
  },
  'a correction of one of them': {
    'lunch 12, kopi 3|second one was 4': [
      'Kopi 4 eating 23',
      'Lunch 12 eating 23',
    ],
    'lunch 12, kopi 3|undo both': <String>[],
    'lunch 12|last one yesterday': ['Lunch 12 eating 22'],
    'lunch 12|lunch 12 was not a spend': <String>[],
    'lunch 12|eh salah, kawan bayar': <String>[],
    'lunch 12|that was dinner': ['Dinner 12 eating 23'],
  },
  'loans': {
    'owe john a tenner': ['Borrowed from John 10 - 23'],
    'lent Siti 60|she settled': [
      'Lent Siti 60 - 23',
      'Siti paid me back 60 - 23',
    ],
    'lent Ali 50|ali bayar 20': [
      'Lent Ali 50 - 23',
      'Ali paid me back 20 - 23',
    ],
    'lent Ali 30|he paid half': [
      'Lent Ali 30 - 23',
      'Ali paid me back 15 - 23',
    ],
    'aku hutang Mei 40|bayar balik 20': [
      'Borrowed from Mei 40 - 23',
      'Paid Mei back 20 - 23',
    ],
  },
  'moves between wallets': {
    'move 80|from bank to cash': ['Took out cash 80 - 23'],
    'withdraw 50 from atm': ['Took out cash 50 - 23'],
  },
  // Each has a word that small talk also has.
  'spends that look like talk': {
    'birthday cake 70': ['Birthday cake 70 eating 23'],
    'tukar tayar 200': ['Tukar tayar 200 transport 23'],
    'sad movie 18': ['Sad movie 18 fun 23'],
    'belanja kawan lunch 30': ['Kawan lunch 30 eating 23'],
    'kawan lunch 30': ['Kawan lunch 30 eating 23'],
    'joke book 20': ['Joke book 20 fun 23'],
    'help lunch 12': ['Help lunch 12 eating 23'],
    'fuyoh cafe 20': ['Fuyoh cafe 20 eating 23'],
  },
  'nothing to save': {
    'level 7 parking': <String>[],
    'bas no 12': <String>[],
    'dinner for 4': <String>[],
    'limit lunch to 10 a day': <String>[],
    'save 10 a day': <String>[],
    'kawan belanja lunch 12': <String>[],
    'lunch 12 was not a spend': <String>[],
    'flowers 20|not a spend': <String>[],
    'pukul 7 dinner dgn client': <String>[],
    'makan 12 malam': <String>[],
    'ali treated me lunch 12': <String>[],
    'table for two': <String>[],
    'marry me': <String>[],
    'can you be my friend': <String>[],
    'rindu mak': <String>[],
    'macam mana nak kurangkan belanja': <String>[],
  },
};

void main() {
  late Controller c;
  var now = DateTime(2026);

  Future<void> start() async {
    // A Wednesday.
    now = DateTime(2026, 12, 23, 14);
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    c = Controller(
      Store(NativeDatabase.memory()),
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    await c.load();
    c.setUp([(name: 'Maybank', sen: 100000), (name: 'Cash', sen: 5000)]);
    c.saveBudgets({'eating': 60000, 'transport': 20000, 'groceries': 40000});
  }

  void chat(String texts) {
    for (final text in texts.split('|')) {
      now = now.add(const Duration(seconds: 5));
      c.say(text);
    }
  }

  List<String> records() => [
    for (final e in c.book.entries)
      '${c.nameOf(e)} ${'${e.sen / 100}'.replaceFirst(RegExp(r'\.0$'), '')} '
          '${e.budget ?? '-'} ${int.parse(e.day.split('-').last)}',
  ]..sort();

  setUp(start);

  _chats.forEach((name, chats) {
    test(name, () async {
      for (final MapEntry(key: texts, value: expected) in chats.entries) {
        await start();
        chat(texts);
        expect(records(), [...expected]..sort(), reason: texts);
      }
    });
  });

  test('a budget that is asked for step by step is no spend', () {
    chat('new budget|makan 450');
    expect(records(), isEmpty);
    expect(c.book.budget('eating')!.monthly, 45000);
  });

  test('a goal is no spend, and gets a jar', () {
    chat('simpan 100 untuk umrah');
    expect(records(), isEmpty);
    expect(c.notes.last.reply, contains('Umrah'));
  });

  test('what is left, for a day', () {
    chat('how much left|per day?');
    expect(c.notes.last.reply, contains('RM 133 a day'));
  });
}
