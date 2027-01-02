import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/old_app.dart';
import 'package:budget_tracker/data/old_import.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/table_file.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/backup_files.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Set SHOTS to a folder to save pictures.
final shots = Platform.environment['SHOTS'];

final today = DateTime(2026, 12, 25, 12);

Uint8List bytes(String text) => utf8.encode(text);

const spendeeHead =
    'Date,Wallet,Type,Category name,Amount,Currency,Note,Labels,Author\n';

/// Made up, in the columns that open-source readers of the real file use.
const spendee =
    '$spendeeHead'
    '2026-12-24T19:10:00+08:00,Maybank,Expense,Food & Drink,-38.50,MYR,"Dinner, with Aina",#date,Sam\n'
    '2026-12-20T09:00:00+08:00,Maybank,Outgoing Transfer,Transfer,-200.00,MYR,,,Sam\n'
    '2026-12-20T09:00:00+08:00,Cash,Incoming Transfer,Transfer,200.00,MYR,,,Sam\n'
    '2026-12-12T13:00:00+08:00,Cash,Expense,Pets,-45.90,MYR,Cat food,,Sam\n'
    '2026-12-02T08:15:00+08:00,Cash,Expense,Transport,-12,MYR,,,Sam\n'
    '2026-11-28T08:00:00+08:00,Maybank,Income,Salary,5200.00,MYR,,,Sam\n';

const managerHead = [
  'Date',
  'Account',
  'Category',
  'Subcategory',
  'Note',
  'MYR',
  'Income/Expense',
  'Description',
  'Amount',
  'Currency',
  'Account',
];

/// The smallest Excel file that is still one. Numbers stay numbers.
Uint8List excel(List<List<Object>> rows) {
  final said = <String>[];
  String cell(int r, int c, Object v) {
    final place = '${String.fromCharCode(65 + c)}${r + 1}';
    if (v is num) return '<c r="$place"><v>$v</v></c>';
    if ('$v'.isEmpty) return '';
    said.add('$v');
    return '<c r="$place" t="s"><v>${said.length - 1}</v></c>';
  }

  String safe(String s) => const HtmlEscape(HtmlEscapeMode.element).convert(s);
  final sheet = [
    for (final (r, row) in rows.indexed)
      '<row r="${r + 1}">${[for (final (c, v) in row.indexed) cell(r, c, v)].join()}</row>',
  ].join();
  final zip = Archive();
  void add(String name, String text) =>
      zip.add(ArchiveFile.bytes(name, utf8.encode(text)));
  add('xl/workbook.xml', '<workbook/>');
  add(
    'xl/sharedStrings.xml',
    '<sst>${[for (final s in said) '<si><t>${safe(s)}</t></si>'].join()}</sst>',
  );
  add(
    'xl/worksheets/sheet1.xml',
    '<worksheet><sheetData>$sheet</sheetData></worksheet>',
  );
  return ZipEncoder().encodeBytes(zip);
}

double serial(DateTime d) =>
    DateTime.utc(
      d.year,
      d.month,
      d.day,
      d.hour,
      d.minute,
    ).difference(DateTime.utc(1899, 12, 30)).inMinutes /
    1440;

Uint8List manager() => excel([
  managerHead,
  for (final (at, account, category, sub, note, sen, type) in [
    (
      DateTime(2026, 12, 23, 20, 5),
      'Bank',
      '🍜 Food',
      'Dinner',
      '',
      25.5,
      'Exp.',
    ),
    (DateTime(2026, 12, 21, 9), 'Bank', 'Cash', '', '', 100, 'Transfer-Out'),
    (DateTime(2026, 12, 21, 9), 'Cash', 'Bank', '', '', 100, 'Transfer-In'),
    (
      DateTime(2026, 12, 3, 8),
      'Cash',
      '👨‍👩‍👧 Social Life',
      '',
      'Bowling',
      40,
      'Exp.',
    ),
    (DateTime(2026, 12, 1, 8), 'Bank', 'Salary', '', '', 4100, 'Income'),
  ])
    [serial(at), account, category, sub, note, sen, type, '', sen, 'MYR', sen],
]);

class TableFiles extends BackupFiles {
  TableFiles(this.files);
  List<Uint8List>? files;
  @override
  Future<List<Uint8List>?> readTables() async => files;
}

OldRecords read(Uint8List file, {bool? dayFirst}) =>
    readOldApp(readTables(file), now: today, dayFirst: dayFirst)!;

void main() {
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    phoneEmojis = false;
    Future<ByteData> read(String path) async =>
        ByteData.sublistView(await File(path).readAsBytes());
    final onest = FontLoader('Onest');
    for (final w in [400, 500, 600, 700, 800]) {
      onest.addFont(read('assets/fonts/Onest-$w.ttf'));
    }
    await onest.load();
    await (FontLoader('Emoji')..addFont(read('assets/fonts/Emoji.ttf'))).load();
    final icons = File(
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(read(icons.path))).load();
    }
  });
  tearDown(() => language = Language.en);

  Future<Controller> open({bool ready = true}) async {
    final data = Controller(Store(NativeDatabase.memory()), clock: () => today);
    addTearDown(data.dispose);
    await data.load();
    if (ready) {
      data.setUpUsual([
        (name: 'Maybank', sen: 100000),
        (name: cashName, sen: 5000),
      ]);
    }
    return data;
  }

  group('files', () {
    test('a CSV with quotes, line breaks and any separator', () {
      expect(readTables(bytes('a,b\r\n"x, ""y""\nz", 2 \r\n\r\n')), [
        [
          ['a', 'b'],
          ['x, "y"\nz', '2'],
        ],
      ]);
      expect(readTables(bytes('\uFEFFa;b\n1,5;2')).single.last, ['1,5', '2']);
      final wide = [0xFF, 0xFE];
      for (final c in 'a\tb\n1\té'.codeUnits) {
        wide.addAll([c & 255, c >> 8]);
      }
      expect(readTables(Uint8List.fromList(wide)).single.last, ['1', 'é']);
    });

    test('Excel, with empty cells and a zip around it', () {
      final file = excel([
        ['a', '', 'c & d'],
        [1.5, 'x'],
      ]);
      const rows = [
        ['a', '', 'c & d'],
        ['1.5', 'x'],
      ];
      expect(readTables(file), [rows]);
      final zip = Archive()
        ..add(ArchiveFile.bytes('one.xlsx', file))
        ..add(ArchiveFile.bytes('two.csv', bytes('q,r')))
        ..add(ArchiveFile.bytes('read me.txt', bytes('no')));
      expect(readTables(ZipEncoder().encodeBytes(zip)), [
        rows,
        [
          ['q', 'r'],
        ],
      ]);
    });

    test('a web page that calls itself Excel', () {
      expect(
        readTables(
          bytes(
            '<html><table border=1><tr><th>Date</th><th>A&amp;B</th></tr>'
            '<tr><td>1</td><td></td></tr></table></html>',
          ),
        ).single,
        [
          ['Date', 'A&B'],
          ['1', ''],
        ],
      );
    });

    test('says what is wrong with a file it cannot read', () {
      Matcher wrong(bool Function(NotATable) so) =>
          throwsA(isA<NotATable>().having(so, 'why', true));
      expect(
        () => readTables(bytes('SQLite format 3\u0000')),
        wrong((e) => e.backup),
      );
      expect(
        () => readTables(Uint8List.fromList([0xD0, 0xCF, 0x11, 0xE0, 1])),
        wrong((e) => e.oldExcel),
      );
      expect(
        () => readTables(Uint8List.fromList([0x50, 0x4B, 3, 4, 9])),
        wrong((e) => !e.oldExcel),
      );
      expect(readOldApp(readTables(bytes('hello')), now: today), isNull);
      expect(readOldApp(readTables(bytes('')), now: today), isNull);
    });
  });

  test('amounts', () {
    expect(
      {
        for (final t in [
          '12',
          '-1,234.50',
          'RM 12.5',
          '12,50',
          '1.234,56',
          '1,250',
          '0.005',
          '(8.10)',
          '−3',
          '1.0000000000001',
          '1,234,567.80',
          '1 234,50',
          '.5',
        ])
          t: readCents(t),
      },
      {
        '12': 1200,
        '-1,234.50': -123450,
        'RM 12.5': 1250,
        '12,50': 1250,
        '1.234,56': 123456,
        '1,250': 125000,
        '0.005': 1,
        '(8.10)': -810,
        '−3': -300,
        '1.0000000000001': 100,
        '1,234,567.80': 123456780,
        '1 234,50': 123450,
        '.5': 50,
      },
    );
    for (final t in [
      ...['', 'abc', '-', '1/2'],
      // Not to be guessed at.
      ...['-1,2,3', '1,23,4', '1234,567', '1.2.3', '1,234.56.7', '1 2 3'],
      ...['1.234,567.80', '0,125', '1,2345'],
    ]) {
      expect(readCents(t), isNull, reason: t);
    }
  });

  test('dates', () {
    DateTime? at(String t, {bool dayFirst = true}) =>
        readMoment(t, dayFirst: dayFirst);
    expect(at('2026-03-01T23:30:00+08:00'), DateTime(2026, 3, 1, 23, 30));
    expect(at('2026-03-01'), DateTime(2026, 3, 1));
    expect(
      at('2026-03-01T23:30:00.000Z'),
      DateTime.utc(2026, 3, 1, 23, 30).toLocal(),
    );
    expect(at('03/04/2026 1:05 PM'), DateTime(2026, 4, 3, 13, 5));
    expect(at('03/04/26', dayFirst: false), DateTime(2026, 3, 4));
    expect(
      at('${serial(DateTime(2026, 3, 1, 20, 5))}'),
      DateTime(2026, 3, 1, 20, 5),
    );
    expect(at('31/02/2026'), isNull);
    expect(at('2024-02-29T12:00:00Z'), isNotNull);
    expect(at('2025-12-31T12:00:00+00:00'), isNotNull);
    for (final day in [
      '2025-02-29',
      '2025-04-31',
      '2025-00-10',
      '2025-01-00',
    ]) {
      for (final time in [
        '',
        'T12:00:00Z',
        'T12:00:00+00:00',
        'T12:00:00+08:00',
      ]) {
        expect(at('$day$time'), isNull, reason: '$day$time');
      }
    }
    expect(at('2025-01-10T25:00:00Z'), isNull);
    expect(at('2025-01-10 10:75'), isNull);
    expect(at('soon'), isNull);
  });

  test('rows with a wrong amount or date are left out and counted', () {
    final file = spendee.trimRight().split('\n');
    final row = file[1];
    String wrong(Pattern what, String into) {
      final to = row.replaceFirst(what, into);
      expect(to, isNot(row));
      return to;
    }

    final fine = read(bytes(spendee)).records.length;
    final old = read(
      bytes(
        [
          ...file,
          wrong(RegExp(r'\d{4}-\d\d-\d\d'), '2025-02-29'),
          wrong(RegExp(r'"?-\d+(\.\d+)?"?'), '"-1,2,3"'),
        ].join('\n'),
      ),
    );
    expect((old.records.length, old.unread), (fine, 2));
  });

  test('Spendee', () {
    final old = read(bytes(spendee));
    expect(old.app, OldApp.spendee);
    expect((old.unread, old.halves, old.later), (0, 0, 0));
    expect(
      [
        for (final r in old.records)
          (r.kind, r.cents, r.wallet, r.to, r.category, r.name),
      ],
      [
        (OldKind.income, 520000, 'Maybank', '', 'Salary', 'Salary'),
        (OldKind.spend, 1200, 'Cash', '', 'Transport', 'Transport'),
        (OldKind.spend, 4590, 'Cash', '', 'Pets', 'Cat food'),
        (OldKind.move, 20000, 'Maybank', 'Cash', '', ''),
        (
          OldKind.spend,
          3850,
          'Maybank',
          '',
          'Food & Drink',
          'Dinner, with Aina',
        ),
      ],
    );
  });

  test('Spendee, a file for each wallet', () {
    final rows = spendee.split('\n').skip(1);
    final files = [
      for (final w in ['Maybank', 'Cash'])
        bytes(spendeeHead + rows.where((r) => r.contains(',$w,')).join('\n')),
    ];
    final both = readOldApp([
      for (final f in files) ...readTables(f),
    ], now: today)!;
    expect(both.records.where((r) => r.kind == OldKind.move), hasLength(1));
    expect(read(files.first).halves, 1);
  });

  test('Money Manager', () {
    final old = read(manager());
    expect(old.app, OldApp.moneyManager);
    expect(old.unread, 0);
    expect(
      [
        for (final r in old.records)
          (r.kind, r.cents, dayKey(r.when), r.wallet, r.to, r.category, r.name),
      ],
      [
        (OldKind.income, 410000, '2026-12-01', 'Bank', '', 'Salary', 'Salary'),
        (
          OldKind.spend,
          4000,
          '2026-12-03',
          'Cash',
          '',
          'Social Life',
          'Bowling',
        ),
        // Written on both wallets, and still one move.
        (OldKind.move, 10000, '2026-12-21', 'Bank', 'Cash', '', ''),
        (OldKind.spend, 2550, '2026-12-23', 'Bank', '', 'Food', 'Dinner'),
      ],
    );
  });

  test('two equal moves on one day are two', () {
    Uint8List moves(List<String> types) => excel([
      managerHead,
      for (final t in types)
        [
          '21/12/2026',
          t == 'Transfer-Out' ? 'Bank' : 'Cash',
          t == 'Transfer-Out' ? 'Cash' : 'Bank',
          '',
          '',
          50,
          t,
        ],
    ]);
    int count(List<String> types) => read(moves(types)).records.length;
    expect(count(['Transfer-Out', 'Transfer-Out']), 2);
    expect(
      count(['Transfer-Out', 'Transfer-In', 'Transfer-Out', 'Transfer-In']),
      2,
    );
    expect(count(['Transfer-In']), 1);
  });

  test('counts what it leaves out, and asks when dates are unclear', () {
    final old = read(
      bytes(
        '$spendeeHead'
        '03/04/2026,Cash,Expense,Food,-1,MYR,a,,\n'
        '05/01/2027,Cash,Expense,Food,-1,MYR,later,,\n'
        'x,Cash,Expense,Food,-1,MYR,no date,,\n'
        '03/04/2026,Cash,Mystery,Food,-1,MYR,no kind,,\n'
        '03/04/2026,Cash,Expense,Food,,MYR,no amount,,\n',
      ),
    );
    expect((old.records.length, old.unread, old.later), (1, 3, 1));
    expect(old.unsureDates, true);
    expect(old.records.single.when, DateTime(2026, 4, 3));
    final other = read(
      bytes('${spendeeHead}03/04/2026,Cash,Expense,Food,-1,MYR,,,'),
      dayFirst: false,
    );
    expect(other.records.single.when, DateTime(2026, 3, 4));
    // One date that can only be read one way settles all.
    final told = read(
      bytes(
        '${spendeeHead}03/04/2026,Cash,Expense,Food,-1,MYR,,,\n'
        '03/14/2026,Cash,Expense,Food,-1,MYR,,,',
      ),
    );
    expect(told.unsureDates, false);
    expect(told.records.first.when, DateTime(2026, 3, 4));
  });

  test('someone new gets it all, and the balances of today', () async {
    final data = await open(ready: false);
    final import = OldImport(read(bytes(spendee)), data);
    expect(import.into, {
      'transport': 'transport',
      'pets': null,
      'food & drink': 'eating',
    });
    import.now['maybank'] = 300000;
    final undo = data.addOld(import.items());
    await data.saved;
    expect(data.ready, true);
    final book = data.personal;
    int has(String name) =>
        book.balance(book.wallets.singleWhere((w) => w.name == name).id);
    expect(has('Maybank'), 300000);
    // Left empty: 200 in, 45.90 and 12 out.
    expect(has('Cash'), 14210);
    // Only what the file has.
    expect(book.budgets.map((b) => b.name), [
      'Transport',
      'Pets',
      'Eating out',
    ]);
    expect(book.spent('eating', '2026-12'), 3850);
    // It can be saved and read back.
    expect(
      decodeBackup(encodeBackup(book.items, today)),
      hasLength(book.items.length),
    );
    undo();
    expect(data.ready, false);
    expect(data.personal.entries, isEmpty);
  });

  test('a wallet left empty never starts below zero', () async {
    final data = await open(ready: false);
    data.addOld(
      OldImport(
        read(bytes('${spendeeHead}2026-12-02,Trip,Expense,Food,-10,MYR,,,')),
        data,
      ).items(),
    );
    expect(data.personal.allWallets, 0);
  });

  test('someone who is here keeps their balances, and Undo', () async {
    final data = await open();
    data.spend(
      sen: 1000,
      name: 'Lunch',
      budget: 'eating',
      wallet: data.wallets.first.id,
    );
    String state() => jsonEncode([
      for (final i in data.personal.items) [i.table, i.id, i.toJson()],
    ]);
    final before = state();
    final undo = data.addOld(OldImport(read(bytes(spendee)), data).items());
    expect(data.wallets, hasLength(2));
    expect(data.personal.balance(data.wallets.first.id), 99000);
    expect(data.personal.balance(data.wallets.last.id), 5000);
    undo();
    expect(state(), before);
  });

  test('past days are right, and earlier fixes stay', () async {
    final data = await open();
    final bank = data.wallets.first;
    data.saveWallet(bank.name, opening: 120000, edit: bank, fix: true);
    final fixed = data.wallets.first;
    expect(fixed.fixes, {data.today: 20000});
    data.addOld(OldImport(read(bytes(spendee)), data).items());
    final now = data.wallets.first;
    expect(now.since, fixed.since);
    expect(now.fixes, fixed.fixes);
    int? on(String day) => data.personal.balanceOn(now, day);
    // Before today's fix of 200: 1,000 with the dinner, 1,038.50 without it.
    expect(on('2026-12-25'), 120000);
    expect(on('2026-12-24'), 100000);
    expect(on('2026-12-23'), 103850);
    expect(on('2026-12-19'), 123850);
    expect(on('2026-11-27'), isNull);
  });

  test('past days of a new wallet', () async {
    final data = await open(ready: false);
    final import = OldImport(read(bytes(spendee)), data);
    import.now['maybank'] = 300000;
    data.addOld(import.items());
    final bank = data.wallets.firstWhere((w) => w.name == 'Maybank');
    int? on(String day) => data.personal.balanceOn(bank, day);
    expect(on('2026-12-25'), 300000);
    expect(on('2026-12-23'), 303850);
    expect(on('2026-12-01'), 323850);
    expect(on('2026-11-27'), isNull);
  });

  test(
    'the same file twice, and one that overlaps, add nothing twice',
    () async {
      final data = await open(ready: false);
      // Two that are the same in every way are two spends.
      final twice =
          '$spendee'
          '2026-12-02T08:15:00+08:00,Cash,Expense,Transport,-12,MYR,,,Sam\n';
      data.addOld(OldImport(read(bytes(twice)), data).items());
      expect(data.personal.entries, hasLength(6));
      final again = OldImport(read(bytes(twice)), data);
      expect((again.fresh, again.again), (0, 6));
      expect(again.items(), isEmpty);
      final more = OldImport(
        read(
          bytes(
            '$twice'
            '2026-12-25T08:00:00+08:00,Cash,Expense,Pets,-5,MYR,New,,Sam\n',
          ),
        ),
        data,
      );
      expect(more.fresh, 1);
      final cash = data.wallets.firstWhere((w) => w.name == 'Cash');
      final had = data.personal.balance(cash.id);
      data.addOld(more.items());
      expect(data.personal.entries.last.label, 'New');
      expect(
        data.personal.budgets.where((b) => b.name == 'Pets'),
        hasLength(1),
      );
      expect(data.personal.balance(cash.id), had);
    },
  );

  test('another currency needs a rate', () async {
    final data = await open(ready: false);
    final import = OldImport(
      read(
        bytes(
          '${spendeeHead}2026-12-02,Trip,Expense,Travel,-10,SGD,,,\n'
          '2026-12-02,Trip,Expense,Travel,-10,MYR,,,',
        ),
      ),
      data,
    );
    expect(import.ready, false);
    import.rates['SGD'] = 3.215;
    expect(import.ready, true);
    data.addOld(import.items());
    expect([for (final e in data.personal.entries) e.sen], [3215, 1000]);
  });

  test('old weeks are no win, and last month had no budget', () async {
    final data = await open(ready: false);
    data.addOld(
      OldImport(
        read(
          bytes(
            spendeeHead +
                [
                  for (var i = 0; i < 200; i++)
                    '${dayKey(DateTime(2026, 12, 24 - i))},Cash,Expense,Food,-1,MYR,,,',
                ].join('\n'),
          ),
        ),
        data,
      ).items(),
    );
    data.saveBudgets({'eating': 50000});
    expect(data.personal.weekWin(today), isNull);
    expect(data.settings['plan 2026-11'], '{}');
  });

  test('ten thousand records', () async {
    final data = await open(ready: false);
    final rows = <List<Object>>[managerHead];
    for (var i = 0; i < 10000; i++) {
      rows.add([
        serial(DateTime(2026, 12, 24, 20).subtract(Duration(hours: i * 7))),
        i.isEven ? 'Bank' : 'Cash',
        ['Food', 'Transport', 'Pets', 'Gifts'][i % 4],
        '',
        'Thing ${i % 300}',
        1 + i % 90,
        'Exp.',
      ]);
    }
    final file = excel(rows);
    final clock = Stopwatch()..start();
    final old = read(file);
    final reading = clock.elapsedMilliseconds;
    data.addOld(OldImport(old, data).items());
    await data.saved;
    final saving = clock.elapsedMilliseconds - reading;
    clock.reset();
    data.spend(
      sen: 100,
      name: 'One more',
      budget: 'eating',
      wallet: data.wallets.first.id,
    );
    final adding = clock.elapsedMilliseconds;
    // ignore: avoid_print
    print('10,000: read $reading ms, save $saving ms, next spend $adding ms');
    expect(data.personal.entries, hasLength(10001));
    expect(reading + saving, lessThan(20000));
  });

  final key = GlobalKey();
  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  for (final (l, size, text) in const [
    (Language.en, Size(390, 844), 1.0),
    (Language.ms, Size(390, 844), 1.0),
    (Language.ms, Size(360, 640), 1.6),
  ]) {
    testWidgets('from the first screen, ${l.name} ${size.width} $text', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final data = (await tester.runAsync(() => open(ready: false)))!;
      data
        ..set('mode', 'light')
        ..set('language', l.name);
      final files = TableFiles([bytes('hello')]);
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: BudgetApp(data: data, files: files),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String said) async {
        final there = find.text(said).last;
        await tester.ensureVisible(there);
        await tester.pumpAndSettle();
        await tester.tap(there);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
      }

      await tap(tr('Get started'));

      final tag = '${l.name}-${size.width.round()}';
      await shot(tester, '$tag-0-start');
      await tap(tr('Coming from another app? (Beta)'));
      await shot(tester, '$tag-1-apps');
      await tap('Spendee');
      await tap(tr('Choose the files'));
      expect(
        find.text(
          tr(
            'This is not an export from Spendee or Money Manager. Please check the steps above.',
          ),
        ),
        findsOneWidget,
      );
      await shot(tester, '$tag-2-wrong');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap('Spendee');
      await shot(tester, '$tag-3-guide');
      files.files = [bytes(long)];
      await tap(tr('Choose the files'));
      await shot(tester, '$tag-4-check');
      await tap(tr('{count} categories', {'count': 6}));
      await shot(tester, '$tag-5-categories');
      await tap('Shopping');
      await shot(tester, '$tag-6-place');
      await tap(tr('Fun'));
      await tap(tr('Done'));
      // Going back to the file would forget what was just chosen.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(tr('Discard your changes?')), findsOneWidget);
      await tap(tr('Keep editing'));
      await tap(tr('Next'));
      await tester.enterText(find.byType(TextField).first, '3250');
      await tester.pumpAndSettle();
      await shot(tester, '$tag-7-wallets');
      await tester.ensureVisible(find.byTooltip(tr('Close')));
      await tester.tap(find.byTooltip(tr('Close')));
      await tester.pumpAndSettle();
      expect(find.text(tr('Discard your changes?')), findsOneWidget);
      await tap(tr('Keep editing'));
      expect(find.text('3250'), findsOneWidget);
      await tap(tr('Add {count} records', {'count': 72}));
      expect(data.personal.entries, hasLength(72));
      expect(data.personal.budgets.map((b) => b.savedName), contains('Pets'));
      expect(
        data.personal.budgets.map((b) => b.savedName),
        isNot(contains('Shopping')),
      );
      await shot(tester, '$tag-8-chat');
      await tap(tr('Undo'));
      expect(data.ready, false);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}

/// A few months of someone's life, made up.
final long = () {
  const spends = [
    ('Food & Drink', 'Lunch', 14.5),
    ('Groceries', 'Lotus', 86.2),
    ('Transport', 'Petrol', 50.0),
    ('Pets', 'Cat food', 45.9),
    ('Shopping', 'Shirt', 79.0),
    ('Bills & Fees', 'Internet', 139.0),
  ];
  return spendeeHead +
      [
        for (var i = 0; i < 66; i++)
          () {
            final (category, note, much) = spends[i % spends.length];
            final day = dayKey(DateTime(2026, 12, 24 - i * 4 ~/ 3));
            return '${day}T1${i % 9}:00:00+08:00,${i % 3 == 0 ? 'Cash' : 'Maybank'},'
                'Expense,$category,-${much + i % 7},MYR,$note,,Sam';
          }(),
        for (final m in [10, 11, 12])
          '2026-$m-01T09:00:00+08:00,Maybank,Income,Salary,5200,MYR,,,Sam',
        for (final m in [10, 11, 12]) ...[
          '2026-$m-02T09:00:00+08:00,Maybank,Outgoing Transfer,,-300,MYR,,,Sam',
          '2026-$m-02T09:00:00+08:00,Cash,Incoming Transfer,,300,MYR,,,Sam',
        ],
        '2026-12-03T09:00:00+08:00,Maybank,Outgoing Transfer,,-150,MYR,,,Sam',
      ].join('\n');
}();
