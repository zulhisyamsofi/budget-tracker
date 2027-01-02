import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/ideas.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/money_parser.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/tips.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/money_text.dart';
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

/// Tips in the chat about what is easy to miss.
void main() {
  final key = GlobalKey();
  late Controller data;
  var day = DateTime(2026, 12, 1, 14);

  /// Later each time, so that messages have an order.
  DateTime tick() => day = day.add(const Duration(milliseconds: 600));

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
        FakeAccessibilityFeatures(
          disableAnimations: still,
          // With a screen reader a tip stays, so there is time to look at it.
          accessibleNavigation: still,
        );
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
    day = day.add(const Duration(minutes: 1));
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pumpAndSettle();
    await tap(tester, find.bySemanticsLabel(tr('Send')));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  final tab = find.byKey(const ValueKey('tip'));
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

  /// Turns the questions down, so that only the tips are left.
  void noIdeas(Controller c) =>
      c.set('ideas', [for (final i in Idea.values) '${i.name}:'].join(','));

  Tip? told() => data.tipFor(data.book.entries.last);
  void nextDay([int days = 1]) => day = day.add(Duration(days: days));

  for (final (size, text, lang) in const [
    (Size(390, 844), 1.0, 'en'),
    (Size(390, 844), 1.0, 'ms'),
    (Size(320, 568), 1.6, 'ms'),
  ]) {
    final name = '$lang-${size.width.round()}';
    testWidgets('every tip shows once, one a day, $name', (tester) async {
      await open(
        tester,
        size: size,
        text: text,
        before: (c) {
          ready(c);
          noIdeas(c);
          c.set('language', lang);
        },
      );
      await say(tester, 'Petrol 40');
      await say(tester, 'Lunch 12');
      expect(told(), isNull, reason: 'not on top of the welcome');
      final seen = <Tip>[];
      for (final (said, skip) in [
        ('Movie 18', 0),
        ('Dinner 30', 1),
        ('Groceries 85', 2),
        ('Flowers 40', 1),
        ('Lunch 11', 1),
        ('Petrol 40', 1),
        ('Lunch 9', 1),
        ('Lunch 8', 1),
        ('Lunch 7', 1),
        ('Lunch 6', 1),
      ]) {
        nextDay(skip);
        await say(tester, said);
        if (data.waiting.isNotEmpty) {
          data.answer(0, 'fun');
          await tester.pumpAndSettle();
        }
        final tip = told();
        if (tip == null) continue;
        seen.add(tip);
        await tester.drag(
          find.byKey(const ValueKey('talk')),
          const Offset(0, -900),
        );
        await tester.pumpAndSettle();
        expect(says(data.tipText(tip)), findsOneWidget);
        await shot(tester, 'tip-$name-${tip.name}');
      }
      expect(seen, hasLength(Tip.values.length));
      expect(seen.toSet(), Tip.values.toSet());
    });
  }

  testWidgets('gone with the next message, and no second one that day', (
    tester,
  ) async {
    await open(tester, before: ready);
    for (final said in ['Petrol 10', 'Lunch 10', 'Lunch 12']) {
      await say(tester, said);
    }
    expect(says('Hold your message'), findsOneWidget);
    await say(tester, 'Groceries 20');
    expect(tab, findsNothing);
    expect(says('someone at home'), findsNothing, reason: 'one a day, of both');
    nextDay();
    await say(tester, 'Groceries 20');
    expect(says('someone at home'), findsOneWidget);
    expect(tab, findsNothing);
    await tap(tester, 'No, just me');
    expect(tab, findsNothing);
  });

  testWidgets('not for someone who does it already', (tester) async {
    await open(
      tester,
      before: (c) {
        ready(c);
        noIdeas(c);
      },
    );
    await say(tester, 'Petrol 10');
    await tester.longPress(find.text('Petrol'));
    await tester.pumpAndSettle();
    expect(find.byType(SheetFrame), findsOneWidget);
    await tester.tapAt(const Offset(200, 5));
    await tester.pumpAndSettle();
    await say(tester, 'Lunch 5');
    await say(tester, 'undo');
    await say(tester, 'How much is left?');
    await say(tester, 'Lunch 6 cash');
    await say(tester, 'Lunch 7');
    expect(told(), Tip.price);
    await say(tester, 'change it to 20');
    expect(data.book.entries.last.sen, 2000);
    expect(tab, findsNothing);
    nextDay();
    await say(tester, 'Lunch 7');
    expect(told(), Tip.money);
  });

  testWidgets('the example question is asked with a tap', (tester) async {
    await open(
      tester,
      before: (c) {
        ready(c);
        noIdeas(c);
        for (final t in Tip.values) {
          if (t != Tip.ask) c.knows(t);
        }
      },
    );
    for (final said in ['Petrol 10', 'Lunch 10', 'Lunch 12']) {
      await say(tester, said);
    }
    await tap(tester, 'How much is left?');
    expect(says('You have RM'), findsOneWidget);
    expect(tab, findsNothing);
    expect(data.book.entries, hasLength(3));
  });

  /// Long enough for a tip to open or close.
  Future<void> run(WidgetTester tester, int ms) async {
    for (var i = 0; i < ms; i += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('it comes after the reply, and hides after five seconds', (
    tester,
  ) async {
    await open(tester, still: false, before: ready);
    await say(tester, 'Petrol 10');
    await say(tester, 'Lunch 10');
    await tester.enterText(find.byType(TextField).last, 'Lunch 12');
    await tester.pumpAndSettle();
    day = day.add(const Duration(minutes: 1));
    await tester.tap(find.bySemanticsLabel('Send'));
    await run(tester, 1750);
    expect(tab, findsNothing, reason: 'the reply first');
    double newest() => tester.getTopLeft(find.text('Lunch').last).dy;
    final before = newest();
    await run(tester, 600);
    expect(says('Hold your message'), findsOneWidget);
    // On top of the bar, and never over a message.
    final at = tester.getRect(tab);
    final bar = tester.getRect(find.byType(TextField).last);
    expect(at.bottom, moreOrLessEquals(bar.top, epsilon: 1));
    expect(newest(), moreOrLessEquals(before - at.height, epsilon: 1));
    await run(tester, 4000);
    expect(tab, findsOneWidget);
    await run(tester, 1500);
    expect(tab, findsNothing);
    expect(newest(), moreOrLessEquals(before, epsilon: 1));

    // It was told, so it is not there again after another page.
    await tester.tap(find.text('Wallets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    await run(tester, 2500);
    expect(tab, findsNothing);
    await say(tester, 'Lunch 9');
    await run(tester, 2500);
    expect(tab, findsNothing, reason: 'one a day');
  });

  testWidgets('the cross hides it at once', (tester) async {
    await open(tester, before: ready);
    for (final said in ['Petrol 10', 'Lunch 10', 'Lunch 12']) {
      await say(tester, said);
    }
    expect(tab, findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Hide'));
    await tester.pumpAndSettle();
    expect(tab, findsNothing);
    expect(told(), isNull);
  });

  testWidgets('it waits for a screen reader', (tester) async {
    await open(tester, before: ready);
    for (final said in ['Petrol 10', 'Lunch 10', 'Lunch 12']) {
      await say(tester, said);
    }
    await run(tester, 9000);
    expect(tab, findsOneWidget);
  });

  testWidgets('the big number, unless it was tapped before', (tester) async {
    void many(Controller c) {
      ready(c);
      noIdeas(c);
      c
        ..knows(Tip.edit)
        ..knows(Tip.undo);
      for (var i = 0; i < 7; i++) {
        c.say('Lunch 5');
      }
    }

    await open(tester, before: many);
    nextDay();
    await say(tester, 'Lunch 5');
    expect(told(), Tip.history);
    await tap(tester, 'Show me');
    expect(find.byTooltip('Back'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    expect(told(), Tip.history);

    await tester.pumpWidget(const SizedBox());
    await open(tester, before: many);
    await tester.tap(find.byType(MoneyText).first);
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Back'));
    nextDay();
    await say(tester, 'Lunch 5');
    expect(told(), isNot(anyOf(isNull, Tip.history)));
  });

  // What a tip tells people to type has to work.
  for (final lang in Language.values) {
    test('the examples do what they say, ${lang.name}', () async {
      final c = Controller(Store(NativeDatabase.memory()), clock: tick);
      await c.load();
      ready(c);
      language = lang;
      c.say('Petrol 50');
      String example(Tip tip, [int i = 0]) =>
          RegExp('“([^”]+)”').allMatches(c.tipText(tip)).elementAt(i)[1]!;
      Entry last() => c.book.entries.last;

      c.say(example(Tip.price));
      expect(last().sen, 2000);
      c.say(example(Tip.wallet));
      expect(c.personal.wallet(last().wallet)?.savedName, 'Cash');
      expect(c.book.entries, hasLength(2));
      c.say(example(Tip.undo));
      expect(c.book.entries, hasLength(1));
      c.say(example(Tip.yesterday));
      expect(c.book.entries.map((e) => e.day), contains('2026-11-30'));
      expect(c.book.entries, hasLength(2));
      final budgets = c.book.budgets.length;
      c.say(example(Tip.category));
      expect(c.book.budgets, hasLength(budgets + 1));
      c.say(tr('How much is left?'));
      expect(c.openNote?.reply, contains('RM'));
      expect(c.book.entries, hasLength(2));
      for (final (i, kind) in [Kind.income, Kind.lend].indexed) {
        c.say(example(Tip.money, i));
        if (c.waiting.isNotEmpty) {
          c.answerOwn(0, {Fact.wallet: c.wallets.first.id});
        }
        expect(last().kind, kind);
      }
      await c.saved;
    });
  }
}
