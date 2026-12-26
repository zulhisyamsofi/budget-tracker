import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/recap.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/backup_files.dart';
import 'package:budget_tracker/ui/budget_sheets.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/notice.dart';
import 'package:budget_tracker/ui/palette.dart';
import 'package:budget_tracker/ui/spend_sheet.dart';
import 'package:budget_tracker/ui/wallets.dart';
import 'package:budget_tracker/ui/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Set SHOTS to a folder to save pictures.
final shots = Platform.environment['SHOTS'];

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

  void spend(String day, String name, String budget, int sen) {
    now = now.add(const Duration(seconds: 1));
    data.spend(
      sen: sen,
      name: name,
      budget: budget,
      wallet: data.wallets.first.id,
      day: day,
    );
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    now = DateTime(2026, 11, 28, 12);
    data = Controller(Store(NativeDatabase.memory()), clock: () => now);
    addTearDown(data.dispose);
    await tester.runAsync(data.load);
    data
      ..setUp([(name: 'Bank', sen: 642000)])
      ..set('mode', 'light')
      ..saveBudgets(const {
        'groceries': 90000,
        'eating': 50000,
        'transport': 40000,
        'bills': 60000,
        'fun': 35000,
        'health': 20000,
      });
    spend('2026-11-28', 'Bus', 'transport', 500);
    spend('2026-11-28', 'Supper', 'eating', 1500);
    now = DateTime(2026, 12, 26, 12);
    data.keepPlan();
    spend('2026-12-20', 'Dinner', 'eating', 4600);
    spend('2026-12-21', 'Petrol', 'transport', 8000);
    spend('2026-12-22', 'Internet', 'bills', 13900);
    spend('2026-12-23', 'Pharmacy', 'health', 3850);
    spend('2026-12-26', 'Cinema', 'fun', 3800);
    spend('2026-12-26', 'Market', 'groceries', 14320);
    spend('2026-12-26', 'Lunch', 'eating', 1800);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data, files: const BackupFiles()),
      ),
    );
    await tester.pumpAndSettle();
  }

  double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (max(x, y) + 0.05) / (min(x, y) + 0.05);
  }

  final ids = [...rowColours.keys, for (var i = 0; i < 24; i++) 'own$i'];

  test('30 categories have 30 colours', () {
    expect({for (final id in ids) rowColour(id, ids)}, hasLength(30));
  });

  test('every name is easy to read on every reply', () {
    for (final look in looks.values) {
      for (final p in [look.light, look.dark]) {
        for (final id in ids) {
          final ink = inkOf(rowColour(id, ids), p.theirs);
          expect(
            contrast(ink, p.theirs),
            greaterThanOrEqualTo(4.5),
            reason: '${look.name}, $id',
          );
        }
      }
    }
  });

  /// The colour [name] is written in, in a reply with [part].
  Color? inkIn(WidgetTester tester, String part, String name) {
    Color? colour;
    final text = tester.widget<Text>(find.textContaining(part).last);
    text.textSpan?.visitChildren((span) {
      if (span is TextSpan && span.text == name) colour = span.style?.color;
      return true;
    });
    return colour;
  }

  testWidgets('a reply names its category in colour', (tester) async {
    await open(tester);
    final inks = categoryInks(
      data.book.budgets,
      looks[defaultLook]!.light.theirs,
    );
    expect(inkIn(tester, 'RM 436', 'Eating out'), inks['Eating out']);
    await shot(tester, '1-chat-light');
    data.set('mode', 'dark');
    await tester.pumpAndSettle();
    await shot(tester, '1-chat-dark');

    // Only as a whole word.
    data.addBudget('Go');
    await tester.pumpAndSettle();
    expect(inkIn(tester, 'RM 436', 'Go'), isNull);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('a reply opens its category in the history', (tester) async {
    await open(tester);
    await tester.tap(find.textContaining('RM 436'));
    await tester.pumpAndSettle();
    expect(find.text('December'), findsOneWidget);
    expect(find.text('RM 64'), findsOneWidget);
    expect(find.text('spent\n2 times'), findsOneWidget);
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Market'), findsNothing);
    await shot(tester, '2-history-light');
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await shot(tester, '3-history-all-light');
    data.set('mode', 'dark');
    await tester.pumpAndSettle();
    await shot(tester, '3-history-all-dark');
    await tester.tap(find.text('Eating out').first);
    await tester.pumpAndSettle();
    await shot(tester, '2-history-dark');
  });

  testWidgets('an old reply opens its own month, and back returns to it', (
    tester,
  ) async {
    await open(tester);
    final reply = find.textContaining('RM 485');
    await tester.scrollUntilVisible(
      reply,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('talk')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    final at = tester.getTopLeft(reply);
    await tester.tap(reply);
    await tester.pumpAndSettle();
    expect(find.text('November'), findsOneWidget);
    expect(find.text('Supper'), findsOneWidget);
    expect(find.text('Bus'), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(reply), at);
  });

  testWidgets('holding a reply still changes the spend', (tester) async {
    await open(tester);
    await tester.longPress(find.textContaining('RM 436'));
    await tester.pumpAndSettle();
    expect(find.text('Change this'), findsOneWidget);
  });

  testWidgets('an answer about a category opens it too', (tester) async {
    await open(tester);
    Future<void> ask(String text) async {
      now = now.add(const Duration(seconds: 1));
      data.say(text);
      await tester.pumpAndSettle();
    }

    await ask('How much is left for transport?');
    await shot(tester, '4-answer-light');
    await tester.tap(find.textContaining('Transport has'));
    await tester.pumpAndSettle();
    expect(find.text('Petrol'), findsOneWidget);
    expect(find.text('Lunch'), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await ask('How much did I spend on transport last month?');
    await tester.tap(find.textContaining('spent on Transport'));
    await tester.pumpAndSettle();
    expect(find.text('November'), findsOneWidget);
    expect(find.text('Bus'), findsOneWidget);
  });

  testWidgets('a category page has no list of spends', (tester) async {
    await open(tester);
    await tester.tap(find.text('All categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eating out').last);
    await tester.pumpAndSettle();
    expect(find.text('Save budget'), findsOneWidget);
    expect(find.text('This month'), findsNothing);
    expect(find.byIcon(Icons.edit_rounded), findsNWidgets(2));
    await shot(tester, '5-category-light');
    data.set('mode', 'dark');
    await tester.pumpAndSettle();
    await shot(tester, '5-category-dark');
  });

  testWidgets('every theme', (tester) async {
    await open(tester);
    for (final look in looks.keys) {
      for (final mode in ['light', 'dark']) {
        data
          ..set('colour', look)
          ..set('mode', mode);
        await tester.pumpAndSettle();
        await shot(tester, 'theme-$look-$mode');
      }
    }
  });

  testWidgets('saved things have a pencil in their fields, new ones do not', (
    tester,
  ) async {
    await open(tester);
    data.set('mode', 'dark');
    await tester.pumpAndSettle();
    final pencils = find.descendant(
      of: find.byType(Field),
      matching: find.byIcon(Icons.edit_rounded),
    );
    Future<void> sheet(Widget child, int count, String name) async {
      unawaited(openSheet(tester.element(find.byType(NoticeBar)), child));
      await tester.pumpAndSettle();
      expect(pencils, findsNWidgets(count), reason: name);
      await shot(tester, '6-$name');
      Navigator.of(tester.element(find.byType(SheetFrame))).pop();
      await tester.pumpAndSettle();
    }

    expect(pencils, findsNothing, reason: 'the chat bar');
    final lunch = data.book.entries.last;
    await sheet(SpendSheet(edit: lunch), 1, 'spend');
    await sheet(const SpendSheet(), 0, 'new-spend');
    await sheet(WalletSheet(edit: data.wallets.first), 2, 'wallet');
    await sheet(const WalletSheet(), 0, 'new-wallet');
    await sheet(const AllBudgetsSheet(), 6, 'budgets');
    await sheet(const NewBudgetSheet(), 0, 'new-category');
  });

  testWidgets('every category in one talk', (tester) async {
    await open(tester);
    tester.view.physicalSize = const Size(390, 1500);
    for (final (name, sen) in [
      ('Pets', 15000),
      ('Gifts', 20000),
      ('Travel', 50000),
      ('Baby', 30000),
    ]) {
      final id = data.addBudget(name, sen: sen).id;
      spend('2026-12-26', '$name shop', id, 2500);
    }
    await tester.pumpAndSettle();
    await shot(tester, '7-all');
    data.set('mode', 'dark');
    await tester.pumpAndSettle();
    await shot(tester, '7-all-dark');
  });
}
