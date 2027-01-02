import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/ideas.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Set SHOTS to a folder to save a picture of each screen.
final shots = Platform.environment['SHOTS'];

/// Questions in the chat that lead to other parts of the app.
void main() {
  final key = GlobalKey();
  late Controller data;
  var day = DateTime(2026, 12, 1, 14);

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    Future<ByteData> read(String path) async =>
        ByteData.sublistView(await File(path).readAsBytes());
    phoneEmojis = false;
    final onest = FontLoader('Onest');
    for (final w in [400, 500, 600, 700, 800]) {
      onest.addFont(read('assets/fonts/Onest-$w.ttf'));
    }
    await onest.load();
    await (FontLoader('Emoji')..addFont(read('assets/fonts/Emoji.ttf'))).load();
    final icons = File(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
      'material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(read(icons.path))).load();
    }
  });
  setUp(() => day = DateTime(2026, 12, 1, 14));
  tearDown(() => language = Language.en);

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double text = 1,
    bool still = true,
    void Function(Controller)? before,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() async {
      data = Controller(Store(NativeDatabase.memory()), clock: () => day);
      await data.load();
      before?.call(data);
      await data.saved;
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data),
      ),
    );
    await tester.pumpAndSettle();
  }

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

  Future<void> tap(WidgetTester tester, Object what) async {
    final found = what is Finder ? what : find.text(tr('$what'));
    if (found.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        found,
        100,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.ensureVisible(found.last);
    await tester.pumpAndSettle();
    await tester.tap(found.last);
    await tester.pumpAndSettle();
  }

  Future<void> say(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pumpAndSettle();
    await tap(tester, find.bySemanticsLabel(tr('Send')));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  Finder says(String text) => find.textContaining(text);

  void ready(Controller c, {int sen = 100000}) {
    c
      ..setUpUsual([(name: 'Maybank', sen: sen), (name: 'Cash', sen: 0)])
      ..set('noBackup', '1')
      ..saveBudgets(const {
        'groceries': 90000,
        'eating': 50000,
        'transport': 40000,
        'bills': 153000,
        'fun': 35000,
        'health': 50000,
      });
  }

  const owes = 'someone else too';
  const saving = 'a little of it aside';
  const family = 'someone at home';

  for (final (size, text, lang) in const [
    (Size(390, 844), 1.0, 'en'),
    (Size(390, 844), 1.0, 'ms'),
    (Size(320, 568), 1.6, 'ms'),
  ]) {
    final name = '$lang-${size.width.round()}';
    testWidgets('every question fits, $name', (tester) async {
      await open(
        tester,
        size: size,
        text: text,
        before: (c) {
          ready(c, sen: 0);
          c.set('language', lang);
        },
      );
      final asked = <Idea>{};
      for (final said in [
        'Petrol 40',
        'Lunch 12',
        'Movie 18',
        'Dinner 120',
        'Groceries 85',
        'Petrol 40',
        'Lunch 11',
        'Salary 5000',
        'Lunch 9',
        'Lunch 8',
      ]) {
        day = day.add(const Duration(days: 1));
        await say(tester, said);
        if (data.waiting.isNotEmpty) await tap(tester, find.text('Maybank'));
        final idea = data.ideaFor(data.book.entries.last);
        if (idea != null) {
          asked.add(idea);
          await tester.drag(
            find.byKey(const ValueKey('talk')),
            const Offset(0, -900),
          );
          await tester.pumpAndSettle();
          await shot(tester, 'idea-$name-${idea.name}');
        }
      }
      expect(asked, Idea.values.toSet());
    });
  }

  testWidgets('one a day, once each, and gone with the next message', (
    tester,
  ) async {
    await open(tester, before: ready);
    await say(tester, 'Petrol 10');
    await say(tester, 'Groceries 20');
    expect(says(family), findsNothing, reason: 'not on top of the welcome');
    await say(tester, 'Groceries 30');
    expect(says(family), findsOneWidget);
    await say(tester, 'Dinner 90');
    expect(says(family), findsNothing);
    expect(says(owes), findsNothing, reason: 'one a day');
    day = day.add(const Duration(days: 1));
    await say(tester, 'Dinner 90');
    expect(says(owes), findsOneWidget);
    await tap(tester, 'No, all mine');
    expect(says(owes), findsNothing);
    day = day.add(const Duration(days: 1));
    await say(tester, 'Dinner 90');
    expect(says(owes), findsNothing, reason: 'it was turned down');
    await say(tester, 'Groceries 30');
    expect(says(family), findsNothing, reason: 'asked once');
  });

  testWidgets('a split spend leaves the wallet once', (tester) async {
    await open(tester, before: ready);
    await say(tester, 'Petrol 10');
    await say(tester, 'Lunch 10');
    await say(tester, 'Dinner 90');
    await tap(tester, 'Yes, they owe me');
    final fields = find.descendant(
      of: find.byType(SheetFrame),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), 'Ali');
    await tester.enterText(fields.at(1), '90');
    await tester.pumpAndSettle();
    expect(says('less than the RM 90'), findsOneWidget);
    await tester.enterText(fields.at(1), '40');
    await tester.pumpAndSettle();
    await shot(tester, 'split');
    await tap(tester, 'Save');
    expect(data.book.allWallets, 100000 - 11000);
    expect(data.book.owedTotal(toMe: true), 4000);
    expect(data.book.spent('eating', data.month), 6000);
    expect(says(owes), findsNothing);
    await shot(tester, 'split-done');
    await tap(tester, 'Undo');
    expect(data.book.debts, isEmpty);
    expect(data.book.spent('eating', data.month), 10000);
    expect(data.book.allWallets, 100000 - 11000);
  });

  testWidgets('yes opens the page', (tester) async {
    await open(tester, before: ready);
    await say(tester, 'Petrol 10');
    await say(tester, 'Lunch 10');
    await say(tester, 'Salary 5000');
    if (data.waiting.isNotEmpty) await tap(tester, find.text('Maybank'));
    expect(says(saving), findsOneWidget);
    await tap(tester, 'Show me savings');
    expect(find.text('What are you saving for?'), findsOneWidget);
    await tap(tester, 'Chat');
    expect(says(saving), findsOneWidget);
    await tap(tester, 'Not now');
    day = day.add(const Duration(days: 1));
    await say(tester, 'Groceries 10');
    await tap(tester, 'Show me how');
    expect(find.text('Start a family'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    expect(says(family), findsOneWidget);
  });
}
