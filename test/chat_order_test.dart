import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// The talk stays in the order it was sent, also around a message that still
/// waits for an answer. Set SHOTS to a folder for pictures.
void main() {
  final shots = Platform.environment['SHOTS'];
  final key = GlobalKey();
  late Controller data;
  var now = DateTime(2026);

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

  Future<void> open(
    WidgetTester tester, {
    bool still = true,
    Map<String, String> settings = const {'mode': 'dark'},
  }) async {
    now = DateTime(2026, 12, 26, 11, 20);
    // Tall, so that the whole talk is there.
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() async {
      data = Controller(
        Store(NativeDatabase.memory()),
        clock: () => now = now.add(const Duration(milliseconds: 1)),
      );
      await data.load();
      data.setUpUsual([
        (name: 'Maybank', sen: 642000),
        (name: 'Cash', sen: 18000),
      ]);
      data.saveBudgets(const {'eating': 50000, 'fun': 35000});
      settings.forEach(data.set);
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shot(
    WidgetTester tester,
    String name, [
    double height = 844,
  ]) async {
    if (shots == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    tester.view.physicalSize = Size(390, height);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    tester.view.physicalSize = const Size(390, 2400);
    await tester.pumpAndSettle();
  }

  Future<void> say(WidgetTester tester, String text) async {
    now = now.add(const Duration(minutes: 1));
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    now = now.add(const Duration(minutes: 1));
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  void inOrder(WidgetTester tester, List<String> texts) {
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    for (var i = 1; i < texts.length; i++) {
      expect(
        top(texts[i]),
        greaterThan(top(texts[i - 1])),
        reason: '${texts[i]} after ${texts[i - 1]}',
      );
    }
  }

  const more = 'How do I add more categories?';
  const edit = 'How do I edit my spendings?';

  for (final still in [true, false]) {
    testWidgets('questions after one that is still open, still: $still', (
      tester,
    ) async {
      await open(tester, still: still);
      await say(tester, 'Lunch 18');
      await say(tester, 'Lost Ark 20');
      await say(tester, more);
      inOrder(tester, ['Lunch', 'Lost Ark', more]);
      await say(tester, edit);
      expect(data.waiting, hasLength(1));
      inOrder(tester, ['Lunch', 'Lost Ark', more, edit]);
      if (still) await shot(tester, '1-open', 1300);
      await say(tester, 'Dinner 30');
      inOrder(tester, ['Lunch', 'Lost Ark', more, edit, 'Dinner']);
      // Answered where it is, it stays there.
      await tap(tester, 'Fun');
      expect(data.waiting, isEmpty);
      inOrder(tester, ['Lunch', 'Lost Ark', more, edit, 'Dinner']);
      expect(find.text('11:22 AM'), findsOneWidget);
      if (still) await shot(tester, '2-answered');
      // It was the last thing that happened, so that is what "undo" is about.
      await say(tester, 'undo');
      expect([for (final e in data.book.entries) e.label], ['Lunch', 'Dinner']);
    });

    testWidgets('a typed answer to one further up, still: $still', (
      tester,
    ) async {
      await open(tester, still: still);
      await say(tester, 'Lost Ark 20');
      await say(tester, more);
      await say(tester, 'fun');
      expect(data.waiting, isEmpty);
      expect(data.book.entries.single.budget, 'fun');
      inOrder(tester, ['Lost Ark', more, 'fun']);
      expect(find.textContaining('went into Fun'), findsOneWidget);
      if (still) await shot(tester, '3-typed');
      await tap(tester, 'Undo');
      expect(data.book.entries, isEmpty);
    });

    testWidgets('two open ones keep their places, still: $still', (
      tester,
    ) async {
      await open(tester, still: still);
      await say(tester, 'Lost Ark 20');
      await say(tester, more);
      await say(tester, 'Sofa 900');
      await say(tester, 'Lunch 18');
      inOrder(tester, ['Lost Ark', more, 'Sofa', 'Lunch']);
      await tap(tester, 'Fun');
      expect(data.waiting.single.text, 'Sofa 900');
      expect(data.book.entries.first.label, 'Lost Ark');
      inOrder(tester, ['Lost Ark', more, 'Sofa', 'Lunch']);
      await tap(tester, 'Don’t add this');
      expect(data.waiting, isEmpty);
      inOrder(tester, ['Lost Ark', more, 'Lunch']);
    });
  }

  testWidgets('what is no answer is a message of its own', (tester) async {
    await open(tester);
    await say(tester, 'Lost Ark 20');
    await say(tester, more);
    await say(tester, 'dinosaur');
    expect(data.waiting.first.tried, isNull);
    inOrder(tester, ['Lost Ark', more, 'Dinosaur']);
  });

  testWidgets('"undo" and "skip" with one further up', (tester) async {
    await open(tester);
    await say(tester, 'Lost Ark 20');
    await say(tester, 'Lunch 18');
    await say(tester, 'undo');
    expect(data.book.entries, isEmpty);
    expect(data.waiting, hasLength(1));
    await say(tester, 'skip');
    expect(data.waiting, isEmpty);
    expect(data.notes.last.reply, contains('“Lost Ark 20”'));
  });

  testWidgets('money in, answered late', (tester) async {
    await open(tester);
    await say(tester, 'Lent 50');
    expect(data.waiting, hasLength(1));
    await say(tester, more);
    await say(tester, 'Ali');
    expect(data.waiting, isEmpty);
    expect(data.book.debts.single.person, 'Ali');
    expect(data.notes.last.reply, contains('is added'));
    expect(data.notes.last.said, 'Ali');
  });

  testWidgets('one left open over midnight', (tester) async {
    await open(tester);
    await say(tester, 'Lost Ark 20');
    now = DateTime(2026, 12, 27, 9);
    await say(tester, 'Lunch 18');
    inOrder(tester, ['Yesterday', 'Lost Ark', 'Today', 'Lunch']);
    await tap(tester, 'Fun');
    inOrder(tester, ['Yesterday', 'Lost Ark', 'Today', 'Lunch']);
    expect(data.book.entries.first.day, '2026-12-26');
  });
}
