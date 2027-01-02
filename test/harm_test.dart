import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/recap.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/table_file.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// What someone might type, paste, or put in a file to do harm.
void main() {
  late Store store;
  late Controller c;
  final now = DateTime(2026, 12, 23, 14);
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() async {
    store = Store(NativeDatabase.memory());
    c = Controller(store, clock: () => now);
    await c.load();
    c.setUpUsual([(name: 'Bank', sen: 100000)]);
  });
  tearDown(() async {
    await c.saved;
    await store.close();
  });

  Future<Controller> opened() async {
    await c.saved;
    final again = Controller(store, clock: () => now);
    await again.load();
    return again;
  }

  String backup(List<Map<String, Object?>> more) => jsonEncode({
    'app': 'budget-tracker',
    'version': 3,
    'items': [
      {
        'table': 'wallet',
        'id': 'w',
        'data': {'name': 'Bank', 'opening': 0},
      },
      {
        'table': 'budget',
        'id': 'fun',
        'data': {'name': 'Fun', 'monthly': 0},
      },
      {
        'table': 'setting',
        'id': 'ready',
        'data': {'value': '1'},
      },
      ...more,
    ],
  });
  Map<String, Object?> setting(String id, String value) => {
    'table': 'setting',
    'id': id,
    'data': {'value': value},
  };
  Map<String, Object?> spend(String label, {String day = '2026-11-20'}) => {
    'table': 'entry',
    'id': 'e',
    'data': {
      'kind': 'spend',
      'sen': 100,
      'day': day,
      'at': 1,
      'wallet': 'w',
      'label': label,
      'budget': 'fun',
    },
  };

  for (final text in [
    "x'); DROP TABLE items; --",
    '" OR 1=1 --',
    '<script>alert(1)</script>',
    '<img src=x onerror=alert(1)>',
    r'${name} {count} %s \u0000 .*(a+)+$',
  ]) {
    test('is only words everywhere: $text', () async {
      final wallet = c.wallets.first.id;
      final budget = c.addBudget(text).id;
      c
        ..saveWallet(text, opening: 500)
        ..saveJar(text, 100)
        ..addDebt(person: text, sen: 100, owedToMe: true, wallet: wallet)
        ..set(text, text)
        ..spend(sen: 100, name: text, budget: budget, wallet: wallet)
        ..say('$text 18');
      final again = await opened();
      expect(again.personal.budgets.last.name, text);
      expect(again.wallets.last.name, text);
      expect(again.personal.jars.single.name, text);
      expect(again.personal.debts.single.person, text);
      expect(again.settings[text], text);
      expect(again.personal.entries.any((e) => e.label == text), isTrue);
      expect(again.wallets.first.name, 'Bank');
      expect(decodeBackup(encodeBackup(again.personal.items, now)), isNotEmpty);
    });
  }

  test('text loses what can break or disguise it, and nothing else', () {
    String name(String text) =>
        (itemFromJson('bill', 'b', {'name': text}) as Bill).name;
    expect(name('a\ud800b\udc00c'), 'abc');
    expect(name('a\u0000b\u001b[31m\u0085'), 'ab[31m ');
    expect(name('Ali\u202Egpj\u2066\u200B\uFEFF'), 'Aligpj');
    expect(name('two\nlines\there'), 'two lines here');
    expect(name('x' * 100000).length, 1000);
    // An emoji is never cut in half.
    expect(name('x${'😀' * 1000}').runes.last, 0x1F600);
    for (final fine in [
      'Café 👨‍👩‍👧 ❤️ 🇲🇾',
      'நாசி 炒饭 نص',
      "Mak's <3 & co",
    ]) {
      expect(name(fine), fine);
    }
  });

  test('typed text is clean at once, not only after opening again', () {
    c.say('Lunch \u202Egnp 9');
    expect(c.personal.entries.single.label, 'Lunch gnp');
  });

  test('what is asked for in the chat passes the same guards', () async {
    var time = now;
    await c.saved;
    final asked = Controller(
      store,
      clock: () => time = time.add(const Duration(seconds: 2)),
    );
    await asked.load();
    asked
      ..say('New category Pe\u202Ets\u200B 100')
      ..say('New wallet Va\u202Eult')
      ..say('50')
      ..say('New goal Tr\u202Eip 2000')
      ..say('Lunch 18')
      ..say('Rename it to Di\u202Enner')
      ..say('Undo')
      ..say('Bring it back');
    expect(asked.personal.budgets.last.name, 'Pets');
    expect(asked.wallets.last.name, 'Vault');
    expect(asked.personal.jars.single.name, 'Trip');
    for (final n in asked.notes) {
      expect('${n.said}${n.reply}', isNot(contains('\u202E')));
    }
    for (final text in [
      "New category x'); DROP TABLE items; --",
      'New category <script>alert(1)</script>',
    ]) {
      asked.say(text);
    }
    await asked.saved;
    final again = await opened();
    expect(again.personal.budgets.last.name, contains('<script>'));
    expect(again.personal.entries.single.label, 'Dinner');
    expect(again.notes.length, asked.notes.length);
    asked.say('What can you do?');
    expect(asked.notes.last.reply, contains('\n'));
    await asked.saved;
  });

  test('a backup with impossible dates is refused', () {
    for (final day in ['0001-01-01', '9999-12-31']) {
      expect(
        () => decodeBackup(backup([spend('x', day: day)])),
        throwsFormatException,
      );
    }
    expect(decodeBackup(backup([spend('x')])), hasLength(4));
  });

  testWidgets('a backup with broken contents never locks the app', (
    tester,
  ) async {
    await tester.runAsync(
      () => c.replaceAll(
        decodeBackup(
          backup([
            spend('half \ud800 emoji'),
            for (final broken in [
              'waiting',
              'notes',
              'plan 2026-11',
              'later',
              'billsLater',
            ])
              setting(broken, '{"a":[1'),
            for (final odd in [
              'asked',
              'emojis',
              'colour',
              'mode',
              'language',
              'tour',
              'ideas',
              'ideaDay',
              'tips',
            ])
              setting(odd, '\ud800 ,, 💥'),
          ]),
        ),
      ),
    );
    await tester.pumpWidget(BudgetApp(data: c));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(c.waiting, isEmpty);
    expect(c.recap('2026-11'), isNotNull);
    await tester.runAsync(() async {
      c.set('waiting', '[{"text":"Sofa 900","day":"x","tried":5},3]');
      c.set(
        'notes',
        '[3,{"id":"n","day":"x","at":1,"reply":"Hi"},{"id":"m","day":'
            '"2026-12-23","at":99999999999999,"said":"\\ud800 \u202E","reply":'
            '"Hi","do":"undo","want":"part","change":{"own entry e":[{},1]}}]',
      );
      c.set('plan 2026-11', '{"fun":"lots","health":5}');
      c.set('tour', '\ud800');
      await c.saved;
    });
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(c.recap('2026-11'), isNotNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('the largest amounts still open again', () async {
    const most = 99999999999;
    final wallet = c.wallets.first;
    for (var i = 0; i < 30; i++) {
      c.income(most, wallet.id);
    }
    final balance = c.personal.balance(wallet.id);
    c.saveWallet(
      'Bank',
      edit: wallet,
      opening: wallet.opening - balance,
      fix: true,
    );
    final again = await opened();
    expect(again.personal.balance(wallet.id), 0);
  });

  group('a file made to use up the memory', () {
    Uint8List zip(Map<String, String> files) {
      final zip = Archive();
      for (final MapEntry(:key, :value) in files.entries) {
        zip.add(ArchiveFile.bytes(key, utf8.encode(value)));
      }
      return ZipEncoder().encodeBytes(zip);
    }

    Uint8List sheet(String rows) => zip({
      'xl/workbook.xml': '<workbook/>',
      'xl/worksheets/sheet1.xml':
          '<worksheet><sheetData>$rows</sheetData></worksheet>',
    });
    test('has no column far beyond the others', () {
      expect(
        () => readTables(sheet('<row><c r="AAAAAAAA1"><v>1</v></c></row>')),
        throwsA(isA<NotATable>()),
      );
    });
    test('unpacks to no more than it says', () {
      final bytes = zip({'a.csv': 'a,b\n${'0' * 5000000}'});
      // Both places in a zip that say how large the file is.
      final size = ByteData(4)..setUint32(0, 5000004, Endian.little);
      final mark = size.buffer.asUint8List();
      for (var i = 0; i + 4 <= bytes.length; i++) {
        if (List.generate(4, (n) => bytes[i + n] == mark[n]).every((x) => x)) {
          bytes.setRange(i, i + 4, [10, 0, 0, 0]);
        }
      }
      expect(() => readTables(bytes), throwsA(isA<NotATable>()));
    });
    test('is read in a moment, however odd', () {
      final watch = Stopwatch()..start();
      for (final odd in ['<' * 100000, '<td ' * 50000, 'a' * 200000]) {
        readTables(utf8.encode('<table><tr><td>$odd'));
      }
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });
}
