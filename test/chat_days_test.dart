import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/days.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/day_label.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Days and times in the chat. Set SHOTS to a folder for pictures.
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
    Size size = const Size(390, 844),
    double text = 1,
    bool still = true,
    Map<String, String> settings = const {},
  }) async {
    now = DateTime(2026, 12, 23, 14);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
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
      data.saveBudgets(const {
        'groceries': 90000,
        'eating': 50000,
        'transport': 40000,
        'bills': 153000,
        'fun': 35000,
      });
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

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> say(WidgetTester tester, String text) async {
    now = now.add(const Duration(minutes: 7));
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    now = now.add(const Duration(seconds: 5));
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('the first message after midnight begins a new day', (
    tester,
  ) async {
    await open(tester);
    now = DateTime(2026, 12, 23, 23, 40);
    await say(tester, 'Supper 12');
    expect(find.text('Today'), findsOneWidget);
    now = DateTime(2026, 12, 24, 0, 3);
    await say(tester, 'Flowers 40');
    // It still waits for a category.
    expect(data.waiting, hasLength(1));
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Today')).dy,
      lessThan(tester.getTopLeft(find.text('Flowers')).dy),
    );
    await shot(tester, 'en-1-question');
    await tap(tester, 'Fun');
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('12:10 AM'), findsOneWidget);
  });

  testWidgets('midnight passes while the app is open', (tester) async {
    await open(tester);
    now = DateTime(2026, 12, 23, 23, 40);
    await say(tester, 'Supper 12');
    now = DateTime(2026, 12, 23, 23, 59);
    // Coming back to the app sets the clock again.
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    now = DateTime(2026, 12, 24, 0, 0, 1);
    await tester.pump(const Duration(seconds: 62));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsNothing);
    expect(find.text('Yesterday'), findsOneWidget);
  });

  testWidgets('a time for each kind of message', (tester) async {
    await open(tester);
    await say(tester, 'Lunch 18');
    expect(find.text('2:07 PM'), findsOneWidget);
    await say(tester, 'Salary 5000');
    expect(find.text('2:14 PM'), findsOneWidget);
    await say(tester, 'how much is left?');
    expect(find.text('2:21 PM'), findsOneWidget);
    // For another day, the time alone would tell the wrong thing.
    await say(tester, 'Yesterday petrol 50');
    expect(find.text('2:28 PM'), findsNothing);
    expect(
      find.textContaining('Added today, 2:28 PM', skipOffstage: false),
      findsOneWidget,
    );
    await tester.drag(
      find.byKey(const ValueKey('talk')),
      const Offset(0, 5000),
    );
    await tester.pumpAndSettle();
    await shot(tester, 'en-2-kinds');
  });

  testWidgets('an answered question keeps the time it was sent', (
    tester,
  ) async {
    await open(tester);
    await say(tester, 'Flowers 40');
    expect(find.text('2:07 PM'), findsOneWidget);
    now = DateTime(2026, 12, 23, 17);
    await tap(tester, 'Fun');
    expect(find.text('2:07 PM'), findsOneWidget);
    // Also when something newer came in between: it stays where it was.
    await say(tester, 'Sofa 900');
    await say(tester, 'Lunch 18');
    now = DateTime(2026, 12, 23, 18);
    await tap(tester, 'Health');
    expect(
      [for (final e in data.book.entries) e.label],
      ['Flowers', 'Sofa', 'Lunch'],
    );
    expect(find.text('6:00 PM'), findsNothing);
    expect(find.text('5:07 PM'), findsOneWidget);
    expect(data.sentAt, isNull);
  });

  test('no time is made up', () {
    language = Language.en;
    final today = DateTime(2026, 12, 24, 9);
    int at(DateTime d) => d.millisecondsSinceEpoch;
    // From another app, with only a date.
    expect(stampOf(at(DateTime(2026, 11, 2)) + 412, '2026-11-02', today), (
      time: null,
      added: null,
    ));
    // From a changed app or a broken file.
    for (final odd in [0, -5, 9007199254740991]) {
      expect(stampOf(odd, '2026-11-02', today), (time: null, added: null));
    }
    expect(stampOf(at(DateTime(2026, 11, 2, 0, 5)), '2026-11-02', today), (
      time: '12:05 AM',
      added: null,
    ));
  });

  testWidgets('the day stays in sight while scrolling', (tester) async {
    await open(tester);
    for (final day in ['2026-12-19', '2026-12-22', '2026-12-23']) {
      now = parseDay(day).add(const Duration(hours: 8));
      for (var n = 0; n < 6; n++) {
        now = now.add(const Duration(minutes: 97));
        data.spend(
          sen: 400 + 350 * n,
          name: ['Coffee', 'Lunch', 'Teh tarik', 'Burger', 'Dinner', 'Roti'][n],
          budget: 'eating',
          wallet: data.wallets.first.id,
          day: day,
        );
      }
    }
    await tester.pumpAndSettle();
    final float = find.descendant(
      of: find.byType(DayFloat),
      matching: find.byType(AnimatedOpacity),
    );
    String? label() => tester.widget<AnimatedOpacity>(float).opacity == 0
        ? null
        : tester
              .widget<Text>(
                find.descendant(of: float, matching: find.byType(Text)),
              )
              .data;
    expect(label(), isNull);
    final talk = find.byKey(const ValueKey('talk'));
    Future<void> drag(double by) async {
      await tester.drag(talk, Offset(0, by));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    }

    await drag(40);
    expect(label(), 'Today');
    await drag(1000);
    expect(label(), 'Yesterday');
    await shot(tester, 'en-3-scrolled');
    await drag(950);
    expect(label(), '19 December');
    await tester.pump(const Duration(seconds: 2));
    expect(label(), isNull);
    // At the oldest message its own line is there.
    await drag(5000);
    expect(label(), isNull);
    expect(find.widgetWithText(DayLine, '19 December'), findsOneWidget);
    await drag(-9000);
    expect(label(), isNull);
  });

  for (final (name, settings, text, size) in [
    ('en-light', <String, String>{}, 1.0, const Size(390, 844)),
    ('en-dark', {'mode': 'dark'}, 1.0, const Size(390, 844)),
    ('ms-light', {'language': 'ms'}, 1.0, const Size(390, 844)),
    ('ms-dark', {'language': 'ms', 'mode': 'dark'}, 1.0, const Size(390, 844)),
    ('small-large-text', <String, String>{}, 1.6, const Size(320, 640)),
  ]) {
    testWidgets('looks: $name', (tester) async {
      await open(tester, settings: settings, text: text, size: size);
      final malay = settings['language'] == 'ms';
      now = DateTime(2026, 12, 22, 20, 5);
      await say(tester, 'Groceries 86.40');
      now = DateTime(2026, 12, 23, 8, 31);
      await say(tester, malay ? 'Nasi lemak 8' : 'Coffee 9');
      await say(tester, malay ? 'Pinjamkan Ali 50' : 'Lent Ali 50');
      now = DateTime(2026, 12, 24, 0, 3);
      await say(tester, malay ? 'Burger 14' : 'Supper 14');
      await shot(tester, name);
      expect(tester.takeException(), isNull);
      expect(data.book.entries.last.at, greaterThan(0));
    });
  }
}
