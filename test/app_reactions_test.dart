import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/app_reactions.dart';
import 'package:budget_tracker/data/book.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/money_replies.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/replies.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/chat_motion.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Where the app reacts to a message, and where it doesn't. Set SHOTS to a folder for pictures.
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
    now = now.add(const Duration(seconds: 5));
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

  List<String> reactions(WidgetTester tester) => [
    for (final r in tester.widgetList<AppReaction>(find.byType(AppReaction)))
      r.emoji,
  ];
  final yes = anyOf('👍', '👌');

  Entry spend(int i, int sen, {String budget = 'fun', String? day}) => Entry(
    'e$i',
    kind: Kind.spend,
    sen: sen,
    day: day ?? '2026-12-23',
    at: i,
    label: 'Thing',
    budget: budget,
  );
  List<String?> shocks(Budget budget, List<Entry> entries) {
    final book = Book([budget, ...entries]);
    return [for (final e in book.entries) shockAt(book, budget, e)];
  }

  test('only the first two spends over a budget are a shock', () {
    const fun = Budget('fun', name: 'Fun', monthly: 10000);
    expect(
      shocks(fun, [
        spend(1, 6000),
        spend(2, 4000),
        spend(3, 100),
        spend(4, 100),
        spend(5, 100),
        spend(6, 9000),
      ]),
      [null, null, '😱', '💀', null, null],
    );
    // One at once, and a new month starts again.
    expect(
      shocks(fun, [
        spend(1, 20000, day: '2026-11-20'),
        spend(2, 5000, day: '2026-11-21'),
        spend(3, 2000),
        spend(4, 12000),
      ]),
      ['😱', '💀', null, '😱'],
    );
  });

  test('a spend like never before is a surprise', () {
    const fun = Budget('fun', name: 'Fun');
    final usual = [for (var i = 0; i < 5; i++) spend(i, 2000 + i * 100)];
    expect(shocks(fun, [...usual, spend(9, 5000)]).last, '😮');
    expect(shocks(fun, [...usual, spend(9, 4800)]).last, isNull);
    expect(shocks(fun, [...usual.take(4), spend(9, 9000)]).last, isNull);
    // RM 12 after RM 3 is more than twice as much, and still small.
    final small = [for (var i = 0; i < 5; i++) spend(i, 300)];
    expect(shocks(fun, [...small, spend(9, 1200)]).last, isNull);
    const bills = Budget('bills', name: 'Bills');
    final paid = [
      for (var i = 0; i < 5; i++) spend(i, 2000, budget: 'bills'),
      spend(9, 90000, budget: 'bills'),
    ];
    expect(shocks(bills, paid).last, isNull);
  });

  test('old answers lose their emoji', () {
    String read(String reply) => Note.read({
      'id': 'n',
      'day': '2026-12-23',
      'at': 1,
      'reply': reply,
    })!.reply;
    expect(read('Done, that’s back. 👌'), 'Done, that’s back.');
    expect(read('Hey! 😊 What did you spend?'), 'Hey! What did you spend?');
    expect(read('Added “Food 🍜” now.'), 'Added “Food 🍜” now.');
  });

  testWidgets('a normal talk has no emojis at all', (tester) async {
    await open(tester);
    for (final text in [
      'Lunch 18',
      'Petrol 50',
      'Salary 5000',
      'Lent Ali 50',
      'How much is left?',
      'Can I afford a movie for 40?',
      'New category Pets',
      'Undo',
      'Hello',
      'Thanks',
    ]) {
      await say(tester, text);
    }
    expect(find.byType(AppReaction), findsNothing);
    final emoji = RegExp(r'[\u{1f300}-\u{1faff}]', unicode: true);
    for (final lang in Language.values) {
      language = lang;
      expect(
        data.notes.map((n) => n.reply),
        everyElement(isNot(matches(emoji))),
      );
      for (final e in data.book.entries) {
        final budget = data.book.budget(e.budget);
        expect(
          budget == null
              ? moneyReply(data.book, e, hidden: false)
              : replyTo(data.book, budget, e).text,
          isNot(matches(emoji)),
        );
      }
    }
    language = Language.en;
    await shot(tester, '1-normal');
  });

  testWidgets('over the budget, then further over', (tester) async {
    await open(tester);
    await say(tester, 'Movie 320');
    expect(find.byType(AppReaction), findsNothing);
    await say(tester, 'Concert 90');
    expect(reactions(tester), ['😱']);
    await say(tester, 'Karaoke 45');
    expect(reactions(tester), unorderedEquals(['😱', '💀']));
    await shot(tester, '2-over');
    await say(tester, 'Movie 20');
    expect(reactions(tester), hasLength(lessThan(3)));
  });

  testWidgets('a tapped answer gets an okay, a typed one does not', (
    tester,
  ) async {
    await open(tester);
    await say(tester, 'Lost Ark 20');
    expect(find.byType(AppReaction), findsNothing);
    await tap(tester, 'Fun');
    expect(reactions(tester), [yes]);
    await say(tester, 'Zorb 30');
    await say(tester, 'Fun');
    expect(data.book.entries, hasLength(2));
    expect(reactions(tester), [yes]);
    await shot(tester, '3-tapped');
    // Kept when the app is opened again.
    expect(data.agreed.where((id) => id.isNotEmpty), hasLength(1));
  });

  testWidgets('a shock comes before an okay', (tester) async {
    await open(tester);
    await say(tester, 'Lost Ark 500');
    await tap(tester, 'Fun');
    expect(reactions(tester), ['😱']);
    await shot(tester, '4-shock-first');
  });

  testWidgets('choices for money and requests', (tester) async {
    await open(tester);
    await say(tester, 'Received 200 from Ali');
    await tap(tester, 'Cash');
    expect(data.waiting, isEmpty);
    expect(reactions(tester), [yes]);
    final before = reactions(tester).length;
    await say(tester, 'New category');
    await say(tester, 'Pets');
    expect(reactions(tester), hasLength(before));
    await tap(tester, 'Not now');
    expect(reactions(tester), hasLength(before + 1));
    await shot(tester, '5-choices');
    await say(tester, 'What can you do?');
    await tap(tester, 'How much is left?');
    expect(data.notes.last.reaction, isNull);
  });

  testWidgets('a plain okay is answered with a reaction alone', (tester) async {
    await open(tester);
    await say(tester, 'Lunch 18');
    await say(tester, 'ok');
    expect(reactions(tester), ['👌']);
    expect(find.text('👌'), findsOneWidget);
    await shot(tester, '6-okay');
  });

  testWidgets('it pops up after the message, once', (tester) async {
    await open(tester, still: false);
    await tester.enterText(find.byType(TextField), 'Concert 900');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    double seen() => tester
        .widget<Opacity>(
          find
              .descendant(
                of: find.byType(AppReaction, skipOffstage: false),
                matching: find.byType(Opacity, skipOffstage: false),
                skipOffstage: false,
              )
              .first,
        )
        .opacity;
    expect(seen(), 0);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(seen(), 1);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });
}
