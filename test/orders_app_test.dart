import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/auto_backup.dart';
import 'package:budget_tracker/ui/budget_sheets.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/family.dart';
import 'package:budget_tracker/ui/history.dart';
import 'package:budget_tracker/ui/home.dart';
import 'package:budget_tracker/ui/import.dart';
import 'package:budget_tracker/ui/owed.dart';
import 'package:budget_tracker/ui/questions.dart';
import 'package:budget_tracker/ui/report_bug.dart';
import 'package:budget_tracker/ui/savings.dart';
import 'package:budget_tracker/ui/settings.dart';
import 'package:budget_tracker/ui/wallets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Requests in the chat, on the screen. Set SHOTS to a folder for pictures.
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
      data.setUp([(name: 'Maybank', sen: 642000), (name: 'Cash', sen: 18000)]);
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

  testWidgets('undo, and bring it back', (tester) async {
    await open(tester);
    await say(tester, 'Petrol 50');
    await say(tester, 'Lunch 18');
    await say(tester, 'Undo the spending');
    expect(find.text('Undo the spending'), findsOneWidget);
    expect(find.text('Lunch'), findsNothing);
    expect(find.textContaining('I removed “Lunch”, RM 18'), findsOneWidget);
    await shot(tester, 'en-1-undo');
    await tap(tester, 'Bring it back');
    expect(find.text('Lunch'), findsOneWidget);
    await say(tester, 'change it to 20');
    expect(data.book.entries.last.sen, 2000);
    await say(tester, 'that was yesterday');
    await shot(tester, 'en-2-change');
    // The answer stays where it was in the talk.
    await say(tester, 'Dinner 30');
    expect(find.text('that was yesterday'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('that was yesterday')).dy,
      lessThan(tester.getTopLeft(find.text('Dinner')).dy),
    );
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('a pasted list keeps its lines, and each is a spend', (
    tester,
  ) async {
    await open(tester);
    final field = find.byType(TextField);
    final low = tester.getSize(field).height;
    const list = 'Nasi Ayam 20\nTeh o ais 5\nBurnt Cheesecake 13';
    await tester.enterText(field, list);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, list);
    expect(tester.getSize(field).height, greaterThan(low));
    await shot(tester, 'en-list-bar');
    await say(tester, list);
    expect([for (final e in data.book.entries) e.sen], [2000, 500, 1300]);
    expect(tester.getSize(field).height, low);
    await shot(tester, 'en-list');
  });

  testWidgets('a new category, step by step', (tester) async {
    await open(tester);
    await say(tester, 'Lunch 18');
    await say(tester, 'create a new category');
    await shot(tester, 'en-3-category-ask');
    await say(tester, 'Pets');
    await say(tester, '200');
    await say(tester, 'Pet food 30');
    await shot(tester, 'en-4-category');
    expect(find.textContaining('RM 170'), findsOneWidget);
  });

  testWidgets('questions', (tester) async {
    await open(tester);
    await say(tester, 'Lunch 18');
    await say(tester, 'Petrol 50');
    await say(tester, 'how much is left for food?');
    await say(tester, 'what did I spend today?');
    await shot(tester, 'en-5-questions');
    await say(tester, 'what can you do?');
    expect(find.text('New category'), findsOneWidget);
    await shot(tester, 'en-6-help');
    await tap(tester, 'How much is left?');
    expect(find.textContaining('You have RM 3,612 left'), findsOneWidget);
    // Buttons of an older answer are gone.
    expect(find.text('New category'), findsNothing);
  });

  testWidgets('questions about the app lead to the right page', (tester) async {
    await open(tester);
    await say(tester, 'Lunch 18');
    await say(tester, 'How do I edit my spendings?');
    await shot(tester, 'en-8-edit');
    await say(tester, 'How do I add more categories?');
    await shot(tester, 'en-9-category');
    await say(tester, 'How can I see my past spendings?');
    await shot(tester, 'en-10-history');
    await tap(tester, 'Take me there');
    expect(find.byType(HistoryScreen), findsOneWidget);
    await shot(tester, 'en-11-history-page');
    await tap(tester, 'Chat');
    Future<void> leads(String question, Type page) async {
      await say(tester, question);
      await tap(tester, 'Take me there');
      expect(find.byType(page), findsOneWidget, reason: question);
      if (find.byTooltip('Close').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Close').last);
        await tester.pumpAndSettle();
      } else {
        await tap(tester, 'Chat');
      }
    }

    await leads('How do I add a savings?', SavingsScreen);
    await leads('how to add wallet', WalletsScreen);
    await leads('how do I record a loan', OwedScreen);
    await leads('how do I change the theme?', SettingsScreen);
    for (final (question, sheet) in [
      ('how do I change my budget?', AllBudgetsSheet),
      ('how do I edit my categories?', EveryBudgetSheet),
      ('how do I back up?', TurnOnSheet),
      ('I lost my phone', RestoreSheet),
      ('can I import from spendee?', ImportSheet),
      ('can I change the language?', LanguageSheet),
      ('how do I report a bug?', BugSheet),
    ]) {
      await say(tester, question);
      await tap(tester, 'Take me there');
      expect(find.byType(sheet), findsOneWidget, reason: question);
      Navigator.pop(tester.element(find.byType(sheet)));
      await tester.pumpAndSettle();
    }
    await say(tester, 'How do I set up a family?');
    await shot(tester, 'en-12-family');
    await tap(tester, 'Take me there');
    expect(find.byType(FamilyIntro), findsOneWidget);
    await shot(tester, 'en-13-family-page');
  });

  testWidgets('a question it does not know', (tester) async {
    await open(tester);
    await say(tester, 'Lunch 18 yesterday');
    await say(tester, 'How much did I spent yesterday?');
    await say(tester, 'How do I add a savings?');
    await shot(tester, 'en-14-savings');
    await say(tester, 'why is the sky blue?');
    await shot(tester, 'en-15-unsure');
    await say(tester, 'tell me a joke');
    await say(tester, 'who won the match last night?');
    await say(tester, 'What else can I ask?');
    await shot(tester, 'en-16-topics');
  });

  /// For what may be further down a long page.
  Future<void> tapFar(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      120,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await tap(tester, text);
  }

  testWidgets('every question on one page', (tester) async {
    await open(tester);
    await say(tester, 'What else can I ask?');
    await tap(tester, 'Take me there');
    expect(find.byType(QuestionsScreen), findsOneWidget);
    await shot(tester, 'en-17-questions');
    expect(find.textContaining('Just type what it was'), findsNothing);
    await tap(tester, 'How do I edit a spend?');
    expect(find.textContaining('Hold the message, and'), findsOneWidget);
    await shot(tester, 'en-18-answer');
    // One is open at a time, and a second tap closes it.
    await tap(tester, 'How do I delete a spend?');
    expect(find.textContaining('Hold the message, and'), findsNothing);
    await tap(tester, 'How do I delete a spend?');
    expect(find.text('Take me there'), findsNothing);

    await tester.enterText(find.byType(TextField), 'receipt');
    await tester.pumpAndSettle();
    expect(find.text('Can I scan a receipt?'), findsOneWidget);
    expect(find.text('How do I edit a spend?'), findsNothing);
    await tester.enterText(find.byType(TextField), 'xyzzy');
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing found'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'savings');
    await tester.pumpAndSettle();
    await shot(tester, 'en-19-search');
    await tap(tester, 'How do I start saving?');
    await tap(tester, 'Take me there');
    expect(find.byType(QuestionsScreen), findsNothing);
    expect(find.byType(SavingsScreen), findsOneWidget);
  });

  testWidgets('the questions are in Settings, also for Grid', (tester) async {
    await open(tester, settings: const {'layout': 'grid'});
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tapFar(tester, 'Questions and answers');
    expect(find.textContaining('pick Chat in Settings'), findsOneWidget);
    await tap(tester, 'Where are my past spends?');
    await tap(tester, 'Take me there');
    expect(find.byType(HistoryScreen), findsOneWidget);
    // And back to Settings without one.
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await shot(tester, 'en-20-settings');
    await tapFar(tester, 'Questions and answers');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  for (final (size, text) in [
    (const Size(320, 480), 1.0),
    (const Size(360, 640), 2.0),
  ]) {
    testWidgets('the questions fit ${size.width.round()} wide, text $text', (
      tester,
    ) async {
      addTearDown(() => language = Language.en);
      await open(
        tester,
        size: size,
        text: text,
        settings: const {'language': 'ms'},
      );
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await tapFar(tester, 'Soalan dan jawapan');
      await tapFar(tester, 'Macam mana nak edit spending?');
      expect(tester.takeException(), isNull);
      await shot(tester, 'ms-10-questions-${size.width.round()}');
    });
  }

  testWidgets('questions in Malay', (tester) async {
    addTearDown(() => language = Language.en);
    await open(tester, settings: const {'language': 'ms'});
    await say(tester, 'Nasi lemak 8');
    await say(tester, 'macam mana nak edit spending?');
    await shot(tester, 'ms-8-edit');
    await say(tester, 'mana sejarah?');
    await say(tester, 'macam mana nak tambah kategori?');
    await shot(tester, 'ms-9-category');
    expect(find.text('Jom ke sana'), findsOneWidget);
    await say(tester, 'kenapa langit biru?');
    await say(tester, 'siapa menang bola semalam?');
    await say(tester, 'boleh tanya apa lagi?');
    await shot(tester, 'ms-11-topics');
    await tap(tester, 'Jom ke sana');
    await tap(tester, 'Macam mana nak edit spending?');
    await shot(tester, 'ms-12-questions');
  });

  testWidgets('wallet amounts are covered later too', (tester) async {
    await open(tester);
    await say(tester, 'how much is in cash?');
    expect(find.textContaining('Cash has RM 180'), findsOneWidget);
    data.set('hide', '1');
    await tester.pumpAndSettle();
    expect(find.textContaining('RM 180'), findsNothing);
    expect(find.textContaining('RM ••••'), findsOneWidget);
  });

  testWidgets('an answer while another question is open', (tester) async {
    await open(tester);
    await say(tester, 'Lunch 18');
    await say(tester, 'Flowers 40');
    await say(tester, 'how much is left?');
    expect(data.waiting, hasLength(1));
    expect(
      tester.getTopLeft(find.text('how much is left?')).dy,
      greaterThan(tester.getTopLeft(find.text('Flowers')).dy),
    );
    await tap(tester, 'Fun');
    expect(data.book.entries.last.label, 'Flowers');
  });

  testWidgets('from before the first record', (tester) async {
    await open(tester);
    await say(tester, 'hello');
    expect(find.textContaining('Hey!'), findsOneWidget);
    await say(tester, 'Lunch 18');
    await say(tester, 'undo');
    expect(find.textContaining('Hey!'), findsOneWidget);
    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    await say(tester, 'Lunch 18');
    expect(find.text('Today'), findsOneWidget);
    // The next day has its own line.
    now = DateTime(2026, 12, 24, 9);
    await say(tester, 'Petrol 20');
    now = DateTime(2026, 12, 25, 9);
    await say(tester, 'baki');
    expect(find.text('Today'), findsOneWidget);
    await say(tester, 'Dinner 30');
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
  });

  testWidgets('in the guide for new people', (tester) async {
    await open(tester, settings: {'tour': 'chat'});
    expect(find.textContaining('What was your last one?'), findsOneWidget);
    await say(tester, 'hello');
    expect(find.textContaining('What did you spend today?'), findsOneWidget);
    expect(find.textContaining('What was your last one?'), findsNothing);
    await shot(tester, 'guide-1-hello');
    await say(tester, 'Lunch 18');
    expect(find.textContaining('That’s all there is to it!'), findsOneWidget);
    expect(data.book.entries.single.sen, 1800);
    await say(tester, 'undo');
    expect(find.textContaining('That’s all there is to it!'), findsNothing);
    expect(find.text('Bring it back'), findsOneWidget);
    await shot(tester, 'guide-2-undo');
    await say(tester, 'Dinner 20');
    expect(find.textContaining('That’s all there is to it!'), findsOneWidget);
    await shot(tester, 'guide-3-end');
  });

  testWidgets('an idea makes way for an answer', (tester) async {
    await open(tester);
    await say(tester, 'Petrol 10');
    await say(tester, 'Lunch 10');
    await say(tester, 'Dinner 90');
    expect(find.text('Yes, they owe me'), findsOneWidget);
    await say(tester, 'How much is left for food?');
    expect(find.text('Yes, they owe me'), findsNothing);
    await shot(tester, 'idea-gone');
  });

  testWidgets('so does the offer of a budget', (tester) async {
    await open(tester);
    data.saveBudgets(const {'fun': 0});
    await say(tester, 'Cinema 20');
    expect(find.textContaining('Want to set a monthly budget'), findsOneWidget);
    await say(tester, 'Fun budget 200');
    expect(find.textContaining('Want to set a monthly budget'), findsNothing);
    expect(data.book.budget('fun')!.monthly, 20000);
    await say(tester, 'undo');
    expect(data.book.budget('fun')!.monthly, 0);
    expect(find.textContaining('Want to set a monthly budget'), findsNothing);
  });

  testWidgets('with motion', (tester) async {
    await open(tester, still: false);
    await say(tester, 'Petrol 50');
    await say(tester, 'Lunch 18');
    await say(tester, 'undo');
    await say(tester, 'undo');
    await tap(tester, 'Bring it back');
    expect(find.text('Lunch'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in Malay', (tester) async {
    await open(tester, settings: {'language': 'ms'});
    await say(tester, 'Nasi lemak 8');
    await say(tester, 'padam yang tadi');
    await say(tester, 'Teh ais 3');
    await say(tester, 'tukar jadi 4');
    await shot(tester, 'ms-1-undo');
    await say(tester, 'tambah kategori kucing');
    await say(tester, '150');
    await say(tester, 'berapa baki makan?');
    await shot(tester, 'ms-2-category');
  });

  for (final (size, text) in [
    (const Size(320, 568), 1.6),
    (const Size(360, 640), 1.3),
  ]) {
    testWidgets('it fits ${size.width.round()} wide, text $text', (
      tester,
    ) async {
      await open(tester, size: size, text: text);
      for (final said in [
        'Lunch 18',
        'Lunch 20',
        'delete lunch',
        'delete the parachute lessons',
        'new category Something with a really long name for no good reason',
        'set hotel budget to 300',
        'what can you do?',
        'wallet balance',
      ]) {
        await say(tester, said);
        expect(tester.takeException(), isNull, reason: said);
      }
    });
  }
}
