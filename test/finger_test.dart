import 'dart:io';

import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Small screens: everything can be reached, and is big enough for a finger.
void main() {
  late Controller data;
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    // With the test font, everything is far wider than on a phone.
    final onest = FontLoader('Onest');
    for (final w in [400, 500, 600, 700, 800]) {
      onest.addFont(
        File(
          'assets/fonts/Onest-$w.ttf',
        ).readAsBytes().then(ByteData.sublistView),
      );
    }
    await onest.load();
  });
  tearDown(() => language = Language.en);

  Future<void> open(
    WidgetTester tester,
    Size size, {
    bool started = true,
    double text = 1,
    Language speaks = Language.en,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    data = Controller(
      Store(NativeDatabase.memory()),
      clock: () => DateTime(2026, 12, 26, 14),
    );
    await tester.runAsync(data.load);
    if (started) {
      data.setUpUsual([(name: 'Bank', sen: 500000)]);
      data.set('language', speaks.name);
    }
    await tester.pumpWidget(RepaintBoundary(child: BudgetApp(data: data)));
    await tester.pumpAndSettle();
  }

  for (final started in [false, true]) {
    testWidgets('buttons fit a finger, set up: $started', (tester) async {
      await open(tester, const Size(320, 568), started: started);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });
  }

  testWidgets('all categories open with the phone on its side', (tester) async {
    await open(tester, const Size(568, 320), speaks: Language.ms);
    await tester.tap(find.text('Semua kategori'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Barang dapur'), findsWidgets);
  });

  for (final size in const [Size(320, 568), Size(568, 320)]) {
    testWidgets('a jar with large text on $size', (tester) async {
      await open(tester, size, text: 2, speaks: Language.ms);
      data.saveJar('Cuti ke Langkawi', 200000);
      data.pour(data.book.jars.single, 80000, data.wallets.first.id);
      await tester.tap(find.text('Tabung'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('RM 800'), findsOneWidget);
      await tester.ensureVisible(find.text('Keluarkan duit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluarkan duit'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(TextField), findsWidgets);
    });
  }
}
