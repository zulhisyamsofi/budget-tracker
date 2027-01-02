import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/bills.dart';
import 'package:budget_tracker/data/book.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/recap.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/budget_sheets.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/home.dart';
import 'package:budget_tracker/ui/motion.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Starting without categories, and deleting them. With `SHOTS=/some/folder` it
/// saves pictures.
void main() {
  late Controller c;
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
  var clock = DateTime(2027, 1, 20, 14);
  setUp(() {
    clock = DateTime(2027, 1, 20, 14);
    c = Controller(Store(NativeDatabase.memory()), clock: () => clock);
  });

  String? inCategory(String label) => c.book
      .budget(c.book.entries.singleWhere((e) => e.label == label).budget)
      ?.name;
  Budget named(String name) =>
      c.book.budgets.singleWhere((b) => b.name == name);

  group('none at the start', () {
    setUp(() => c.setUp([(name: 'Maybank', sen: 100000)]));

    test('offers the one that fits, and makes it when it is picked', () {
      expect(c.book.budgets, isEmpty);
      c.say('Lunch 18');
      final read = c.readWaiting(c.waiting.single);
      expect((read.missing, read.suggest), (Missing.budget, 'eating'));
      c.answerUsual(0, 'eating');
      expect(c.waiting, isEmpty);
      expect(inCategory('Lunch'), 'Eating out');
      expect(c.guessed, isNull, reason: 'they picked it');
      // From now on it knows.
      c.say('Dinner 20');
      expect(inCategory('Dinner'), 'Eating out');
      expect(c.book.budgets, hasLength(1));
    });

    test('one undo takes back the spend and its new category', () {
      c.say('Lunch 18');
      c.answerUsual(0, 'eating');
      c.say('undo');
      expect(c.book.entries, isEmpty);
      expect(c.book.budgets, isEmpty);
    });

    test('a new category settles everything that waited for it', () {
      c.say('Lunch 18, petrol 50, dinner 20');
      expect(c.waiting, hasLength(3));
      c.answerUsual(0, 'eating');
      expect(c.waiting.single.text.toLowerCase(), contains('petrol'));
      expect(c.book.entries, hasLength(2));
      c.say('Lunch 18 petrol 50');
      expect(c.waiting, hasLength(2), reason: 'two spends, one unknown');
    });

    test('names of their own work like the usual ones', () {
      c.addBudget('Food');
      c.addBudget('Cat food');
      c.addBudget('Utilities');
      c.say('Lunch 18');
      expect(inCategory('Lunch'), 'Food');
      c.say('TNB 90');
      expect(inCategory('TNB'), 'Utilities');
    });

    test('making it in the chat answers too', () {
      c.say('Lunch 18');
      c.say('New category Food');
      expect(c.waiting, isEmpty);
      expect(inCategory('Lunch'), 'Food');
    });

    test('“Food budget 600” makes it', () {
      c.say('Food budget 600');
      expect(named('Food').monthly, 60000);
      c.say('Transport budget 300');
      expect(named('Transport').monthly, 30000);
      c.say('Fod budget 500');
      expect(c.book.budgets, hasLength(2), reason: 'a slip asks');
      c.say('undo');
    });
  });

  group('deleting', () {
    setUp(() {
      c
        ..setUpUsual([(name: 'Maybank', sen: 100000)])
        ..saveBudgets({'groceries': 90000, 'eating': 50000})
        ..say('Milk 100')
        ..say('Lunch 20');
    });

    test('keeps the records, their name, and what is left of the rest', () {
      expect(c.book.leftTotal(c.month), 128000);
      final undo = c.removeBudget(named('Groceries'));
      expect(c.book.budgets, hasLength(5));
      expect(inCategory('Milk'), 'Groceries');
      expect(c.book.leftTotal(c.month), 48000);
      final back = Book(decodeBackup(encodeBackup(c.personal.items, c.now)));
      expect(back.budgets, hasLength(5));
      expect(back.budget('groceries')!.gone, isTrue);
      // It is not picked again by itself.
      c.say('Milk 8');
      expect(c.readWaiting(c.waiting.single).suggest, 'groceries');
      c.dropWaiting(0);
      undo();
      expect(named('Groceries').monthly, 90000);
      expect(c.book.leftTotal(c.month), 128000);
    });

    test('the same name brings its records back', () {
      c.removeBudget(named('Groceries'));
      expect(c.addBudget('groceries', sen: 20000).id, 'groceries');
      expect(c.book.left(named('Groceries'), c.month), 10000);
      expect(c.book.goneBudgets, isEmpty);
    });

    test('an empty one leaves nothing behind', () {
      c.removeBudget(named('Health'));
      expect(c.book.budget('health'), isNull);
    });

    test('bills are not asked for without their category', () {
      c.say('Unifi 139');
      clock = DateTime(2027, 2, 20, 14);
      expect(c.billsToPay.map((b) => b.bill.name), ['Unifi']);
      c.removeBudget(named('Bills'));
      expect(c.billsToPay.map((b) => b.bill.name), isEmpty);
      c.say('Unifi 139');
      expect(c.waiting, hasLength(1));
    });

    test('last month’s recap still has it', () {
      clock = DateTime(2027, 2, 2, 14);
      c.keepPlan();
      c.removeBudget(named('Groceries'));
      final recap = c.recap('2027-01')!;
      expect(recap.most!.budget.name, 'Groceries');
      expect(recap.budgets, hasLength(2));
    });
  });

  final shots = Platform.environment['SHOTS'];
  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final page = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).first,
      );
      final image = await page.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> tap(WidgetTester tester, Object what) async {
    await tester.tap((what is Finder ? what : find.text('$what')).last);
    await tester.pumpAndSettle();
  }

  for (final mode in ['light', 'dark']) {
    testWidgets('holding a card shows its delete button, $mode', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await c.load();
        c
          ..setUpUsual([(name: 'Maybank', sen: 642000)])
          ..set('mode', mode)
          ..set('noBackup', '1')
          ..set('noWallets', '1')
          ..saveBudgets({
            'groceries': 90000,
            'eating': 50000,
            'transport': 30000,
          })
          ..addBudget('Pets')
          ..say('Milk 100')
          ..say('Lunch 20');
      });
      await tester.pumpWidget(RepaintBoundary(child: BudgetApp(data: c)));
      await tester.pumpAndSettle();
      await tap(tester, 'All categories');
      final sheet = find.byType(EveryBudgetSheet);
      Finder tile(String name) =>
          find.descendant(of: sheet, matching: find.text(name));
      Finder cross(String name) => find.bySemanticsLabel('Delete $name');
      bool wiggles(String name) => tester
          .widget<Wiggle>(
            find.ancestor(of: tile(name), matching: find.byType(Wiggle)),
          )
          .on;
      await shot(tester, 'all-$mode');
      expect(cross('Groceries'), findsNothing);

      // It never comes to rest while it is held, so no pumpAndSettle.
      Future<void> hold(String name) async {
        await tester.longPress(tile(name));
        await tester.pump(const Duration(milliseconds: 65));
      }

      await hold('Groceries');
      expect(wiggles('Groceries'), isTrue);
      expect(wiggles('Fun'), isFalse);
      expect(cross('Groceries'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      await shot(tester, 'held-$mode');
      // Another tap lets go, and opens nothing.
      await tap(tester, tile('Fun'));
      expect(cross('Groceries'), findsNothing);
      expect(find.byType(BudgetSheet), findsNothing);

      await hold('Groceries');
      await tap(tester, cross('Groceries'));
      expect(find.text('Delete Groceries?'), findsOneWidget);
      await shot(tester, 'asks-$mode');
      await tap(tester, 'Keep it');
      expect(tile('Groceries'), findsOneWidget);
      await hold('Groceries');
      await tap(tester, cross('Groceries'));
      await tap(tester, 'Delete');
      expect(tile('Groceries'), findsNothing);
      await shot(tester, 'deleted-$mode');
      await tap(tester, 'Undo');
      expect(tile('Groceries'), findsOneWidget);

      // Nothing in it, so nothing to ask.
      await hold('Pets');
      await tap(tester, cross('Pets'));
      expect(tile('Pets'), findsNothing);
      await tap(tester, tile('Eating out'));
      await shot(tester, 'edit-$mode');
      await tap(tester, 'Delete category');
      await tap(tester, 'Delete');
      expect(find.byType(BudgetSheet), findsNothing);
      expect(c.book.budgets.map((b) => b.name), isNot(contains('Eating out')));
      await tap(tester, find.byTooltip('Close'));
      // The old reply in the chat still reads the same.
      expect(
        find.textContaining('Eating out', findRichText: true),
        findsWidgets,
      );
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      await shot(tester, 'chat-$mode');
      expect(tester.takeException(), isNull);
    });
  }
}
