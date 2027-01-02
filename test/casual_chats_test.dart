import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Whole little chats, and what is in the records after them.
/// Each line under a name: messages with | between them, then the records.
const _chats = {
  'putting a record right in other words': {
    'bagel 12\nbus 3.40|correct bus fare to 2.40': [
      'Bagel 12 eating 23',
      'Bus 2.4 transport 23',
    ],
    'bread 4 eggs 9 chicken 18|eggs were actually 8': [
      'Bread 4 groceries 23',
      'Chicken 18 groceries 23',
      'Eggs 8 groceries 23',
    ],
    'minyak 48|tol pagi 6|ubah minyak jadi 50': [
      'Minyak 50 transport 23',
      'Tol pagi 6 transport 23',
    ],
    'gas bill 64|fix gas bill to 46': ['Gas 46 bills 23'],
    'sewa rumah 780|alah silap|sewa 800 sebenarnya': [
      'Sewa rumah 800 bills 23',
    ],
    'kopi rm10|eh coffee tu rm8 je': ['Kopi 8 eating 23'],
    'bought coffee for 16|make the coffee 13': ['Coffee 13 eating 23'],
    'rm9 dinner|dinner tu change to 11': ['Dinner 11 eating 23'],
    'bil elektrik 88|parking 5|yang pertama tu 98': [
      'Elektrik 98 bills 23',
      'Parking 5 transport 23',
    ],
  },
  'which is no correction': {
    'lunch 18|lunch 12': ['Lunch 12 eating 23', 'Lunch 18 eating 23'],
    'petrol 40|fix tyre 50': [
      'Fix tyre 50 transport 23',
      'Petrol 40 transport 23',
    ],
    'coffee 6|coffee 10 instead of tea': [
      'Coffee 6 eating 23',
      'Coffee instead of tea 10 eating 23',
    ],
    'grab 14|grab semalam 12': ['Grab 12 transport 22', 'Grab 14 transport 23'],
    'food 20|change food to 500': ['Food 20 eating 23'],
  },
  'the day and the category put right': {
    'grab to office 13|grab tu yesterday': ['Grab to office 13 transport 22'],
    'RM6 pau, rm8 train|train semalam actually': [
      'Pau 6 eating 23',
      'Train 8 transport 22',
    ],
    'cinema 21|popcorn 10|both yesterday please': [
      'Cinema 21 fun 22',
      'Popcorn 10 eating 22',
    ],
    'pasta 33|pasta tu bukan hari ni|semalam lah': ['Pasta 33 eating 22'],
    'groceries 71|sorry that was fuel': ['Fuel 71 transport 23'],
    'paid 18.60|the 18.60 was petrol': ['Petrol 18.6 transport 23'],
    'had brunch|forget the brunch|12': [],
  },
  'days in a list': {
    '22 Dec 2026\ncab 14\nramen 31': [
      'Cab 14 transport 22',
      'Ramen 31 eating 22',
    ],
    'makan 21 semalam\nmakan 15 hari ni': [
      'Makan 15 eating 23',
      'Makan 21 eating 22',
    ],
    'yday rm4 toll\nhari ni rm5 toll': [
      'Toll 4 transport 22',
      'Toll 5 transport 23',
    ],
    'belanja semalam\nkopi 3\nroti 4': ['Kopi 3 eating 22', 'Roti 4 eating 22'],
    'tadi beli\nbawang 4\ncili 6': [
      'Bawang 4 groceries 23',
      'Cili 6 groceries 23',
    ],
    'breakfast 14 | parking 3 | dinner 38': [
      'Breakfast 14 eating 23',
      'Dinner 38 eating 23',
      'Parking 3 transport 23',
    ],
    'tol 7 hari ini': ['Tol 7 transport 23'],
  },
  'only the last of a list': {
    'mee 6 teh 3 bas 2|batal yang terakhir': [
      'Mee 6 eating 23',
      'Teh 3 eating 23',
    ],
    'mee 6|teh 3|delete the last one': ['Mee 6 eating 23'],
    'mee 6 teh 3|undo': [],
  },
  'plans and wishes are not spent': {
    'the menu says lunch is 16, worth it?': [],
    'lunch set 25, mahal tak?': [],
    'paid 16 for lunch, worth it?': ['Lunch worth 16 eating 23'],
    'my train leaves 0745': [],
    'grab car no JQD 8320': [],
    'bus tiba 1430': [],
    'grab to KL 20': ['Grab to KL 20 transport 23'],
    'train 6.80': ['Train 6.8 transport 23'],
    'planning nak isi petrol rm80 esok': [],
    'kopi rm999 in my dreams': [],
    'teringin makan bufet 150 sorang': [],
    'could spend 90 on lunch next week': [],
    'kalau ada rm700 nak makan sushi': [],
    'i wish i could afford that 330 dinner': [],
    'survey harga tayar rm230': [],
    'pizza rm59 masih dalam cart': [],
    'saw a book for 30 but left it there': [],
    'what is 2 plus 2|food': [],
    // These were.
    'saw movie 18': ['Saw movie 18 fun 23'],
    'plan b burger 12': ['Plan b burger 12 eating 23'],
    'hotel next week 300': ['Hotel next week 300 fun 23'],
    'wish list book 30': ['Wish list book 30 fun 23'],
  },
  'money that came in, and loans': {
    'I made 77 selling cakes|cash': ['Cakes 77 - 23'],
    'hasil jualan kuih 188|cash': ['Kuih 188 - 23'],
    'new category|salary 3000|cash': ['Salary 3000 - 23'],
    'aku berhutang dgn Zana 24': ['Borrowed from Zana 24 - 23'],
    'can you log that Leong owes me 92': ['Lent Leong 92 - 23'],
    'advance dekat Amir rm160 dia bayar nanti': ['Lent Amir 160 - 23'],
    'lent Ken 90|train 7.50|he returned 30 today': [
      'Ken paid me back 30 - 23',
      'Lent Ken 90 - 23',
      'Train 7.5 transport 23',
    ],
    'cash withdrawal 40': ['Took out cash 40 - 23'],
  },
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
    c.setUpUsual([(name: 'Maybank', sen: 100000), (name: 'Cash', sen: 5000)]);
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

  test('questions that end with the question', () {
    chat('lunch 12|tol 7 semalam|internet bill 30|borrowed 15 from Mo');
    final before = records();
    for (final MapEntry(key: text, value: answer) in const {
      'dah habis berapa utk makan': 'RM 12 spent on Eating out',
      'semalam habis berapa': 'RM 7 spent',
      'today punya total?': 'RM 42 spent',
      "what's the day's total": 'RM 42 spent',
      'sum of my bills': 'RM 30 spent on Bills',
      'bil berapa semua': 'RM 30 spent on Bills',
      'how much can i still spend on eating out': 'left',
      'kalau beli kasut 200 boleh ke': 'Which category',
      'who do i need to repay': 'You owe Mo RM 15',
      'any outstanding loans?': 'You owe Mo RM 15',
      'baki hutang Mo': 'You owe Mo RM 15',
    }.entries) {
      chat(text);
      expect(records(), before, reason: text);
      expect(c.notes.last.reply, contains(answer), reason: text);
    }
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
