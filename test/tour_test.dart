import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/tour.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/home.dart';
import 'package:budget_tracker/ui/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Set SHOTS to a folder to save a picture of each screen.
final shots = Platform.environment['SHOTS'];

/// The welcome, and the guide in the chat. Text that does not fit fails.
void main() {
  final key = GlobalKey();
  late Controller data;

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
      data = Controller(
        Store(NativeDatabase.memory()),
        clock: () => DateTime(2026, 12, 23, 14),
      );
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

  for (final (size, text, lang, name) in const [
    (Size(390, 844), 1.0, 'en', 'en'),
    (Size(390, 844), 1.0, 'ms', 'ms'),
    (Size(320, 568), 1.0, 'en', 'small'),
    (Size(320, 568), 1.6, 'en', 'small-big'),
    (Size(320, 568), 1.6, 'ms', 'small-big-ms'),
  ]) {
    testWidgets('from hello to the first budget, $name', (tester) async {
      await open(tester, size: size, text: text);
      if (lang == 'ms') await tap(tester, 'Bahasa Melayu');
      await shot(tester, '$name-1-hello');
      await tap(tester, 'Get started');
      await shot(tester, '$name-2-who');
      // The choices keep their words, however small the phone.
      final card = find.ancestor(
        of: find.text(tr('Just me')),
        matching: find.byType(Tap),
      );
      expect(tester.getSize(card.first).height, greaterThan(100 * text));
      await tap(tester, 'Just me');
      await shot(tester, '$name-3-wallets');
      await tap(tester, 'Bank');
      await shot(tester, '$name-3b-bank');
      await tap(tester, 'Maybank');
      await tester.enterText(find.byType(TextField).last, '1200');
      await tester.pumpAndSettle();
      await tap(tester, 'Add');
      await tap(tester, 'Cash');
      await tester.enterText(find.byType(TextField).last, '80');
      await tester.pumpAndSettle();
      await tap(tester, 'Add');
      await tap(tester, 'Pay later');
      await shot(tester, '$name-3c-later');
      await tap(tester, 'SPayLater');
      await tester.enterText(find.byType(TextField).last, '50');
      await tester.pumpAndSettle();
      await tap(tester, 'Add');
      expect(find.text('RM 1,280'), findsOneWidget);
      await shot(tester, '$name-3d-filled');
      await tap(tester, 'Next');
      expect(data.personal.allWallets, 128000);
      expect(data.wallets.last.later, isTrue);
      expect(data.personal.owedOn(data.wallets.last), 5000);
      expect(data.tour, Tour.ready);
      await shot(tester, '$name-4-ready');
      await tap(tester, 'Add my first spend');
      expect(find.text(tr('Set your budgets')), findsNothing);
      await shot(tester, '$name-5-spend');
      await say(tester, 'Lunch 18');
      expect(data.book.entries.single.sen, 1800);
      expect(find.text(tr('Set a budget')), findsOneWidget);
      expect(find.text(tr('Skip')), findsOneWidget);
      await shot(tester, '$name-6-reply');
      await tap(tester, 'Set a budget');
      await tester.enterText(find.byType(TextField).last, '500');
      await tester.pumpAndSettle();
      await tap(tester, 'Save budget');
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text(tr('Got it')), findsOneWidget);
      await shot(tester, '$name-7-end');
      await tap(tester, 'Got it');
      expect(data.tour, isNull);
      expect(find.text(tr('Got it')), findsNothing);
      await shot(tester, '$name-8-after');
    });
  }

  testWidgets('skipping, at once or halfway', (tester) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Skip for now');
    await tap(tester, 'Add my first spend');
    await tap(tester, 'Skip');
    expect(find.text('Set your budgets'), findsOneWidget);
    expect(find.text('Tell me what you spend'), findsOneWidget);
    expect(data.tour, isNull);
  });

  testWidgets('no budget, and going on without the guide', (tester) async {
    await open(tester);
    data
      ..setUp([(name: 'Bank', sen: 100000)], tour: true)
      ..startTour();
    await tester.pumpAndSettle();
    await say(tester, 'Lunch 18');
    await tap(tester, 'Not now');
    expect(says('Set a budget whenever'), findsOneWidget);
    // The next spend says enough.
    await say(tester, 'Dinner 20');
    expect(find.text('Got it'), findsNothing);
  });

  testWidgets('money in first needs no budget', (tester) async {
    await open(tester);
    data
      ..setUp([(name: 'Bank', sen: 100000)], tour: true)
      ..startTour();
    await tester.pumpAndSettle();
    await say(tester, 'Salary 5000');
    expect(says('That’s all there is'), findsOneWidget);
  });

  testWidgets('changing and removing a first wallet', (tester) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Bank');
    await tester.enterText(find.byType(TextField).last, '10');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    // Another one can't have the same name.
    await tap(tester, 'Another bank');
    expect(find.text('You already have Bank.'), findsOneWidget);
    await tap(tester, 'CIMB');
    await tester.enterText(find.byType(TextField).last, '20');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    expect(find.text('RM 30'), findsOneWidget);
    await tap(tester, 'CIMB');
    await tap(tester, 'Remove this wallet');
    expect(find.text('CIMB'), findsNothing);
    await tap(tester, find.text('10'));
    await tester.enterText(find.byType(TextField).last, '15');
    await tester.pumpAndSettle();
    await tap(tester, 'Save');
    await tap(tester, 'Next');
    expect(data.wallets.single.name, 'Bank');
    expect(data.book.allWallets, 1500);
  });

  testWidgets('harmful names and settings do nothing', (tester) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Bank');
    final name = find.byType(TextField).first;
    // Nothing that can be seen, so it is just "Bank".
    await tester.enterText(name, '\u200B\u202E');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    await tap(tester, 'E-wallet');
    await tester.enterText(name, "'; DROP TABLE items; <script>\u202E");
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    await tap(tester, 'Next');
    expect(
      [for (final w in data.wallets) w.name],
      ['Bank', "'; DROP TABLE items; <script>"],
    );
    // As they could come back from a changed backup file.
    data
      ..set('tour', '<b>')
      ..set('ideas', '::,,split,savings:x:y,\u0000')
      ..set('ideaDay', '9999999');
    await tester.pumpAndSettle();
    for (final said in ['Lunch 1', 'Dinner 90', 'Petrol 5', 'Groceries 9']) {
      await say(tester, said);
    }
    expect(data.book.entries, hasLength(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('only pay later still gets a wallet for own money', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Pay later');
    await tap(tester, 'Atome');
    await tap(tester, 'Add');
    await tap(tester, 'Next');
    expect([for (final w in data.wallets) w.name], ['Cash', 'Atome']);
  });

  testWidgets('people who used the app before see nothing new', (tester) async {
    await open(tester, before: (c) => c.setUp([(name: 'Bank', sen: 100000)]));
    expect(find.text('Set your budgets'), findsOneWidget);
    expect(find.text('Get started'), findsNothing);
    expect(says('all set'), findsNothing);
    expect(data.tour, isNull);
  });

  testWidgets('a restored backup goes straight in', (tester) async {
    late String file;
    await open(
      tester,
      before: (c) {
        c.setUp([(name: 'Maybank', sen: 100000)], tour: true);
        file = encodeBackup(c.personal.items, c.now);
      },
    );
    expect(find.text('You’re all set! 🎉'), findsOneWidget);
    await tester.runAsync(() => data.replaceAll(decodeBackup(file)));
    await tester.pumpAndSettle();
    expect(data.wallets.single.name, 'Maybank');
    expect(find.text('You’re all set! 🎉'), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a family is all set once there is one', (tester) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Me and my family');
    await tap(tester, 'Skip for now');
    expect(find.text('Start a family'), findsOneWidget);
    expect(find.text('You’re all set! 🎉'), findsNothing);
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('You’re all set! 🎉'), findsOneWidget);
  });

  testWidgets('shown again with pretend money', (tester) async {
    await open(
      tester,
      before: (c) => c
        ..setUp([(name: 'Maybank', sen: 100000)])
        ..spend(
          sen: 500,
          name: 'Kopi',
          budget: 'eating',
          wallet: c.wallets.first.id,
        ),
    );
    final before = encodeBackup(data.personal.items, data.now);
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Show me around');
    expect(find.text('Just practice'), findsOneWidget);
    await shot(tester, 'practice-1');
    await tap(tester, 'Send “Lunch 18”');
    await shot(tester, 'practice-2');
    await tap(tester, 'Set a budget');
    // Back closes the panel, not the practice.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SheetFrame), findsNothing);
    expect(find.text('Just practice'), findsOneWidget);
    await tap(tester, 'Set a budget');
    await tester.enterText(find.byType(TextField).last, '500');
    await tester.pumpAndSettle();
    await tap(tester, 'Save budget');
    await shot(tester, 'practice-3');
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await tap(tester, 'Done');
    expect(find.text('Just practice'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Show me around'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await shot(tester, 'practice-4-settings');
    expect(encodeBackup(data.personal.items, data.now), before);
    // The cross and the back button leave at any time.
    await tap(tester, 'Show me around');
    await tap(tester, find.byTooltip('Close'));
    expect(find.text('Just practice'), findsNothing);
    await tap(tester, 'Show me around');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Just practice'), findsNothing);
  });
}
