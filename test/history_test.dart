import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/history.dart';
import 'package:budget_tracker/data/recap.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/backup_files.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/money_text.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Set SHOTS to a folder to save pictures.
final shots = Platform.environment['SHOTS'];

/// And FILM to save every move, 25 a second.
final film = Platform.environment['FILM'];

void main() {
  late Controller data;
  late DateTime now;
  final key = GlobalKey();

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

  void spend(String day, String name, String budget, int sen, {int from = 0}) {
    // No two in the same moment.
    now = now.add(const Duration(seconds: 1));
    data.spend(
      sen: sen,
      name: name,
      budget: budget,
      wallet: data.wallets[from].id,
      day: day,
    );
  }

  /// A December with one budget over, seen from [at].
  Future<void> december(DateTime at) async {
    now = DateTime(2026, 12, 1, 9);
    data = Controller(Store(NativeDatabase.memory()), clock: () => now);
    addTearDown(data.dispose);
    await data.load();
    data
      ..setUp([(name: 'Bank', sen: 642000), (name: 'Cash', sen: 18000)])
      ..set('mode', 'light')
      ..saveBudgets(const {
        'groceries': 90000,
        'eating': 50000,
        'transport': 40000,
        'bills': 153000,
        'fun': 35000,
        'health': 20000,
      });
    spend('2026-12-01', 'Rent', 'bills', 110000);
    spend('2026-12-03', 'Claude', 'bills', 9000, from: 1);
    spend('2026-12-05', 'Electricity', 'bills', 9600);
    spend('2026-12-20', 'Internet', 'bills', 13900);
    spend('2026-12-12', 'Market', 'groceries', 64250);
    spend('2026-12-15', 'Petrol', 'transport', 31000);
    spend('2026-12-24', 'Cinema', 'fun', 38200);
    spend('2026-12-28', 'Pharmacy', 'health', 3850);
    spend('2026-12-30', 'Dinner', 'eating', 41200);
    now = at;
  }

  Future<void> open(
    WidgetTester tester,
    DateTime at, {
    bool still = true,
    Size size = const Size(390, 844),
    double text = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() => december(at));
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data, files: const BackupFiles()),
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

  /// January so far, with December behind it.
  Future<void> january(
    WidgetTester tester, {
    bool still = true,
    Size? size,
    double text = 1,
  }) async {
    await open(
      tester,
      DateTime(2027, 1, 9, 20),
      still: still,
      size: size ?? const Size(390, 844),
      text: text,
    );
    data.keepPlan();
    spend('2027-01-01', 'Rent', 'bills', 110000);
    spend('2027-01-03', 'Market', 'groceries', 14320);
    spend('2027-01-05', 'Parking', 'transport', 600);
    spend('2027-01-08', 'Lunch', 'eating', 1800);
    spend('2027-01-08', 'Parking', 'transport', 450);
    spend('2027-01-08', 'Coffee', 'eating', 1250);
    spend('2027-01-09', 'Petrol', 'transport', 8000);
    spend('2027-01-09', 'Dinner', 'eating', 4600);
    spend('2026-12-23', 'Parking', 'transport', 500);
    await tester.pumpAndSettle();
  }

  test('a search looks at names, categories and amounts', () async {
    await december(DateTime(2027, 1, 1));
    List<String> found(String text) => [
      for (final e in data.book.find(text)) e.label,
    ];
    expect(found('  '), isEmpty);
    expect(found('PETR'), ['Petrol']);
    expect(found('bills'), ['Internet', 'Electricity', 'Claude', 'Rent']);
    expect(found('bills rent'), ['Rent']);
    expect(found('412'), ['Dinner']);
    expect(found('1,100'), ['Rent']);
    expect(found('market fun'), isEmpty);
    expect(data.book.firstMonth, '2026-12');
  });

  testWidgets('the big number opens the history', (tester) async {
    await january(tester);
    await shot(tester, '1-chat');
    await tester.tap(find.byType(MoneyText));
    await tester.pumpAndSettle();
    expect(find.text('January'), findsOneWidget);
    expect(find.text('RM 1,410.20'), findsOneWidget);
    expect(find.text('spent\n8 times'), findsOneWidget);
    await shot(tester, '2-month');

    await tester.tap(find.byTooltip('Month after'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('January'), findsOneWidget, reason: 'nothing comes later');

    // A category narrows the month down.
    await tester.tap(find.text('Transport').first);
    await tester.pumpAndSettle();
    expect(find.text('RM 90.50'), findsOneWidget);
    expect(find.text('Lunch'), findsNothing);
    await shot(tester, '3-category');
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Month before'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('RM 3,215'), findsOneWidget);
    await shot(tester, '4-last-month');
    await tester.tap(find.byTooltip('Month before'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    await tester.tap(find.text('See how December went'));
    await tester.pumpAndSettle();
    expect(find.text('You spent in December'), findsOneWidget);
    await tester.tap(find.text('Start January'));
    await tester.pumpAndSettle();

    // Swiping does the same as the arrows.
    await tester.fling(find.text('Dinner'), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('January'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('talk')), findsOneWidget);
  });

  testWidgets('an old spend is found, changed and removed', (tester) async {
    await january(tester);
    await tester.tap(find.byType(MoneyText));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'parking');
    await tester.pumpAndSettle();
    expect(find.text('3 found, RM 15.50'), findsOneWidget);
    expect(find.text('23 December 2026'), findsOneWidget);
    await shot(tester, '5-search');

    await tester.tap(find.text('Parking').last);
    await tester.pumpAndSettle();
    expect(find.text('Change this'), findsOneWidget);
    await shot(tester, '6-change');
    await tester.ensureVisible(find.text('Remove it'));
    await tester.tap(find.text('Remove it'));
    await tester.pumpAndSettle();
    expect(find.text('2 found, RM 10.50'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('3 found, RM 15.50'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zebra');
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing found'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('January'), findsOneWidget);

    // The phone's own back button goes home, not out of the app.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('talk')), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('the grid and dark mode have it too', (tester) async {
    await january(tester);
    data
      ..set('layout', 'grid')
      ..set('mode', 'dark');
    await tester.pumpAndSettle();
    await shot(tester, '7-grid');
    await tester.tap(find.byType(MoneyText));
    await tester.pumpAndSettle();
    expect(find.text('January'), findsOneWidget);
    await shot(tester, '8-dark');
    // The tab it belongs to leads back.
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();
    expect(find.byType(MoneyText), findsOneWidget);
  });

  for (final layout in ['chat', 'grid']) {
    testWidgets('the days look like a link and open it, $layout', (
      tester,
    ) async {
      await january(tester);
      data.set('layout', layout);
      await tester.pumpAndSettle();
      final label = find.textContaining('22 more days');
      final text = tester.widget<Text>(label).textSpan! as TextSpan;
      expect(text.style?.decoration, isNull);
      final days = text.children!.single as TextSpan;
      expect(days.text, '22 more days');
      expect(days.style!.decoration, TextDecoration.underline);
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(find.text('January'), findsOneWidget);
    });
  }

  testWidgets('a good week is told here, and not in the chat', (tester) async {
    await january(tester);
    now = DateTime(2027, 1, 12, 20);
    spend('2027-01-12', 'Lunch', 'eating', 1200);
    await tester.pumpAndSettle();
    expect(data.book.weekWin(now), isNotNull);
    expect(find.text('See how you did'), findsNothing);
    await tester.tap(find.byType(MoneyText));
    await tester.pumpAndSettle();
    await shot(tester, '10-week');
    expect(find.text('You kept to your plan last week.'), findsOneWidget);
    await tester.tap(find.text('See how you did'));
    await tester.pumpAndSettle();
    expect(find.text('You kept to it'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    // Only in the month that is going on.
    await tester.tap(find.byTooltip('Month before'));
    await tester.pumpAndSettle();
    expect(find.text('See how you did'), findsNothing);
  });

  testWidgets('a month without spends says so', (tester) async {
    await open(tester, DateTime(2027, 2, 2, 9));
    await tester.tap(find.byType(MoneyText));
    await tester.pumpAndSettle();
    expect(find.text('Nothing spent this month yet.'), findsOneWidget);
    await tester.tap(find.byTooltip('Month before'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing spent in January.'), findsOneWidget);
  });

  for (final (size, text) in [
    (const Size(320, 568), 1.0),
    (const Size(360, 640), 1.6),
    (const Size(844, 390), 1.0),
  ]) {
    testWidgets('it fits ${size.width.toInt()} wide, text $text', (
      tester,
    ) async {
      await january(tester, size: size, text: text);
      await shot(tester, '9-${size.width.toInt()}-chat');
      await tester.tap(find.byType(MoneyText));
      await tester.pumpAndSettle();
      await shot(tester, '9-${size.width.toInt()}-history');
      await tester.tap(find.byTooltip('Month before'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'parking');
      await tester.pumpAndSettle();
      expect(find.text('3 found, RM 15.50'), findsOneWidget);
    });
  }

  testWidgets('every step moves', (tester) async {
    var frame = 0;
    Future<void> play(int milliseconds) async {
      for (var i = 0; i < milliseconds ~/ 40; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        if (film == null) continue;
        await tester.runAsync(() async {
          final box =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: 1.5);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$film/f${'${frame++}'.padLeft(4, '0')}.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
    }

    await january(tester, still: false);
    await play(800);

    // The page opens out of the number, and the total counts up.
    await tester.tap(find.byType(MoneyText));
    await play(200);
    expect(find.byKey(const ValueKey('talk')), findsNothing);
    expect(find.byType(RawImage), findsOneWidget, reason: 'the page before');
    expect(find.text('RM 1,410.20'), findsNothing);
    await play(1600);
    expect(find.text('RM 1,410.20'), findsOneWidget);

    // The months follow the finger.
    final at = tester.getTopLeft(find.text('Dinner')).dx;
    final finger = await tester.startGesture(const Offset(100, 600));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(12, 0));
      await play(40);
    }
    expect(tester.getTopLeft(find.text('Dinner').first).dx, isNot(at));
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(const Offset(26, 0));
      await play(40);
    }
    await finger.up();
    await play(1400);
    expect(find.text('December 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Month after'));
    await play(1400);
    expect(find.text('January'), findsOneWidget);

    // What a category leaves out folds away, and comes back.
    await tester.tap(find.text('Transport').first);
    await play(160);
    expect(find.text('Lunch'), findsOneWidget, reason: 'it folds');
    await play(1000);
    expect(find.text('Lunch'), findsNothing);
    await play(400);
    await tester.tap(find.text('All'));
    await play(1400);
    expect(find.text('Lunch'), findsOneWidget);

    for (var i = 1; i <= 'parking'.length; i++) {
      await tester.enterText(find.byType(TextField), 'parking'.substring(0, i));
      await play(160);
    }
    await play(1000);
    expect(find.text('3 found, RM 15.50'), findsOneWidget);
    final gone = data.book.find('parking').first;
    final undo = data.removeEntry(gone);
    await play(160);
    expect(find.text('Parking'), findsNWidgets(3), reason: 'one folds away');
    await play(900);
    expect(find.text('Parking'), findsNWidgets(2));
    undo();
    await play(900);
    expect(find.text('Parking'), findsNWidgets(3));
    await tester.tap(find.byTooltip('Clear'));
    await play(1000);

    // Back into the number.
    await tester.tap(find.byTooltip('Back'));
    await play(200);
    expect(find.byType(RawImage), findsOneWidget, reason: 'it shrinks');
    await play(1200);
    expect(find.byType(RawImage), findsNothing);
    expect(find.byKey(const ValueKey('talk')), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('quick taps on the arrows all count', (tester) async {
    await open(tester, DateTime(2027, 4, 2, 9), still: false);
    await tester.tap(find.byType(MoneyText));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Month before'));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.text('January'), findsOneWidget);
    await tester.tap(find.byTooltip('Month before'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('RM 3,210'), findsOneWidget);
  });
}
