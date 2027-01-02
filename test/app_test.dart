import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/family/vault.dart';
import 'package:budget_tracker/data/legal.dart';
import 'package:budget_tracker/data/nudges.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/version.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/family.dart';
import 'package:budget_tracker/ui/backup_files.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/money_text.dart';
import 'package:budget_tracker/ui/palette.dart';
import 'package:budget_tracker/ui/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'usual.dart';

class FakeFiles extends BackupFiles {
  String? content;
  @override
  Future<String?> read() async => content;
  @override
  Future<bool> write(String name, String text) async {
    content = text;
    return true;
  }
}

/// Set SHOTS to a folder to save a picture of each screen.
final shots = Platform.environment['SHOTS'];

/// The chat's reply about [budget] that says [money].
Finder reply(String budget, String money) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      switch (w.data ?? w.textSpan!.toPlainText()) {
        final said =>
          said.contains(budget) &&
              said.contains('RM $money') &&
              said.length > budget.length + money.length + 8,
      },
);

void main() {
  late Controller data;
  late FakeFiles files;
  final key = GlobalKey();

  setUpAll(() async {
    // Each test has its own in-memory database.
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
    final root = Platform.environment['FLUTTER_ROOT'];
    final icons = File(
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(read(icons.path))).load();
    }
  });

  Future<void> open(
    WidgetTester tester, {
    bool started = true,
    Size size = const Size(390, 844),
    double text = 1,
    DateTime Function()? clock,
    http.Client? client,
    Future<bool> Function(Uri)? openLink,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    // The jar's water never stops, so tests ask for no motion.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    files = FakeFiles();
    await tester.runAsync(() async {
      data = Controller(
        Store(NativeDatabase.memory()),
        clock: clock ?? () => DateTime(2026, 12, 23, 14),
        client: client,
      );
      await data.load();
      if (started) {
        data.setUpUsual([
          (name: 'Bank', sen: 642000),
          (name: 'Cash', sen: 18000),
        ]);
        await data.saved;
      }
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: openLink == null
            ? BudgetApp(data: data, files: files)
            : BudgetApp(data: data, files: files, openLink: openLink),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> tap(WidgetTester tester, Object what) async {
    final found = switch (what) {
      final Finder f => f,
      _ => find.text('$what'),
    };
    // Long lists only build what is near the screen.
    if (found.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        found,
        200,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.ensureVisible(found.last);
    await tester.pumpAndSettle();
    await tester.tap(found.last);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, int field, String text) async {
    // An open panel's fields, not those of the screen under it.
    final all = find.byType(TextField);
    final panel = find.byType(SheetFrame);
    final fields = panel.evaluate().isEmpty
        ? all
        : find.descendant(of: panel.last, matching: all);
    await tester.enterText(fields.at(field), text);
    await tester.pumpAndSettle();
  }

  /// Lets the message at the bottom time out.
  Future<void> rest(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  }

  void budgets() => data.saveBudgets(const {
    'groceries': 90000,
    'eating': 50000,
    'transport': 40000,
    'bills': 153000,
    'fun': 35000,
    'health': 50000,
  });

  testWidgets('a wrong category is put right in the chat', (tester) async {
    await open(tester);
    budgets();
    await tester.pumpAndSettle();
    Future<void> say(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
    }

    await say('Lunch 18');
    await say('Ayam 50');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    // Only the newest one offers it.
    expect(find.text('Wrong category?'), findsOneWidget);
    await shot(tester, '70-reply');
    await tap(tester, 'Wrong category?');
    expect(find.text('Wrong category?'), findsNothing);
    expect(find.textContaining('Where should “Ayam” go?'), findsOneWidget);
    expect(find.text('Groceries'), findsNothing);
    await shot(tester, '71-ask');
    await tap(tester, 'Keep it in Groceries');
    expect(reply('Groceries', '850'), findsOneWidget);

    await say('wrong category');
    expect(find.text('wrong category'), findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await shot(tester, '72-typed');
    await tap(tester, 'Eating out');
    expect(
      find.text('“Ayam” is in Eating out now. I’ll remember that.'),
      findsOneWidget,
    );
    expect(reply('Eating out', '432'), findsOneWidget);
    expect(find.text('Wrong category?'), findsNothing);
    await shot(tester, '73-fixed');
    await tap(tester, 'Undo');
    expect(reply('Groceries', '850'), findsOneWidget);

    await tester.longPress(reply('Groceries', '850'));
    await tester.pumpAndSettle();
    expect(find.text('Change this'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    data.set('language', 'ms');
    await say('salah kategori');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await shot(tester, '74-malay');
    await rest(tester);
  });

  testWidgets('first launch to first spend', (tester) async {
    await open(tester, started: false);
    await shot(tester, '01-start');
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Bank');
    await tap(tester, 'Maybank');
    await type(tester, 1, 'abc');
    await tap(tester, 'Add');
    expect(find.byType(SheetFrame), findsOneWidget, reason: 'not a number');
    await type(tester, 1, '1,000');
    await tap(tester, 'Add');
    await tap(tester, 'Cash');
    await type(tester, 0, '50');
    await tap(tester, 'Add');
    expect(find.text('RM 1,050'), findsOneWidget);
    await shot(tester, '02-wallets');
    await tap(tester, 'Next');
    expect(data.book.allWallets, 105000);
    await tap(tester, 'Skip, I’ll look around myself');
    await tap(tester, 'Got it');
    await shot(tester, '03-empty');
    await tester.enterText(find.byType(TextField), 'My cat is asleep');
    await tester.pumpAndSettle();
    await tap(tester, find.bySemanticsLabel('Send'));
    expect(find.textContaining('didn’t get that'), findsOneWidget);
    await shot(tester, '03b-not-a-spend');
    await tap(tester, 'Clear this');
    await rest(tester);
    expect(data.book.budgets, isEmpty);
    await tap(tester, 'All categories');
    expect(find.textContaining('Nothing here yet'), findsOneWidget);
    await shot(tester, '04-none');
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, 'Add your first category');
    await type(tester, 0, 'Food');
    await type(tester, 1, '500');
    await shot(tester, '04-first-category');
    await tap(tester, 'Add category');
    expect(find.text('RM 500'), findsWidgets);
    await rest(tester);
    await tap(tester, find.bySemanticsLabel('Add with details'));
    await type(tester, 0, 'Lunch 18');
    expect(find.text('RM 18 for Lunch, in Food'), findsOneWidget);
    await shot(tester, '05-spend');
    await tap(tester, 'Send');
    expect(reply('Food', '482'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(data.book.entries, isEmpty);
    await rest(tester);
  });

  testWidgets('money in, loans and moves in the chat', (tester) async {
    await open(tester);
    budgets();
    data.set('noBackup', '1');
    await tester.pumpAndSettle();
    Future<void> say(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
      await tap(tester, find.bySemanticsLabel('Send'));
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
    }

    final bank = data.wallets.first.id, cash = data.wallets.last.id;
    await say('Salary 5000');
    expect(find.text('Which wallet did it go into?'), findsOneWidget);
    await shot(tester, 'm1-into');
    await tap(tester, 'Bank');
    expect(find.textContaining('Bank now has RM 11,420'), findsOneWidget);
    await say('Lent Ali 50');
    expect(find.textContaining('Ali owes you RM 50'), findsOneWidget);
    await say('Withdrew 200');
    expect(find.textContaining('Cash now has RM 380'), findsOneWidget);
    expect(data.book.balance(bank), 642000 + 500000 - 5000 - 20000);
    await shot(tester, 'm2-chat');
    await say('Ali paid me back');
    await shot(tester, 'm3-all');
    await tap(tester, 'All of it, RM 50');
    expect(find.textContaining('All settled with Ali'), findsOneWidget);
    await say('Pinjam Mei 100');
    await shot(tester, 'm4-direction');
    await tap(tester, 'I borrowed it');
    expect(find.textContaining('You owe Mei RM 100'), findsOneWidget);
    await say('Allowance 300');
    await shot(tester, 'm5-in-or-out');
    await tap(tester, 'It came in');
    await say('Lunch 18');
    await shot(tester, 'm6-mixed');

    // The wrong wallet is put right from the message.
    await tap(tester, 'Allowance');
    await shot(tester, 'm7-change-wallet');
    await tap(tester, find.text('Cash').last);
    expect(
      data.book.entries.firstWhere((e) => e.label == 'Allowance').wallet,
      cash,
    );
    await rest(tester);
    await tap(tester, 'Took out cash');
    await shot(tester, 'm8-change-move');
    await tap(tester, 'Remove it');
    await rest(tester);
    data.set('mode', 'dark');
    await tester.pumpAndSettle();
    await shot(tester, 'm9-dark');
    data.set('mode', 'light');
    await tester.pumpAndSettle();

    await tap(tester, 'Wallets');
    await shot(tester, 'w1-wallets');
    final before = data.book.balance(cash);
    await tap(tester, 'Move money');
    await type(tester, 0, '200');
    await shot(tester, 'w2-move');
    await tap(tester, 'Move it');
    expect(data.book.balance(cash), before + 20000);
    await shot(tester, 'w3-moved');
    await rest(tester);
    await tap(tester, 'Chat');
    await tap(tester, 'RM 200 moved from Bank to Cash');
    // Picking the other wallet turns it around.
    await tap(tester, find.text('Cash').first);
    await tap(tester, 'Save');
    expect(data.book.balance(cash), before - 20000);
  });

  testWidgets('cash without a wallet for it makes one', (tester) async {
    await open(tester, started: false, size: const Size(320, 640), text: 1.3);
    data.setUpUsual([(name: 'Bank', sen: 100000)]);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Withdrew 200');
    await tester.pumpAndSettle();
    await tap(tester, find.bySemanticsLabel('Send'));
    await tap(tester, '+ New');
    await type(tester, 1, '10');
    await shot(tester, 'm10-new-wallet');
    await tap(tester, 'Add wallet');
    expect(data.waiting, isEmpty);
    expect(data.wallets.last.name, 'Cash');
    expect(data.book.balance(data.wallets.last.id), 21000);
    expect(data.book.balance(data.wallets.first.id), 80000);
    await tap(tester, 'Wallets');
    await shot(tester, 'm11-small');
  });

  testWidgets('skipping the setup leads to nudges, one at a time', (
    tester,
  ) async {
    await open(tester, started: false);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Skip for now');
    await tap(tester, 'Skip, I’ll look around myself');
    await tap(tester, 'Got it');
    Future<void> say(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
      await tap(tester, find.bySemanticsLabel('Send'));
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
    }

    final card = find.text('Set your budgets');
    final ask = find.text('Set a budget');
    expect(find.text('Add your first category'), findsOneWidget);
    expect(card, findsNothing);
    expect(ask, findsNothing);
    await say('Lunch 18');
    expect(find.text('Groceries'), findsNothing);
    await shot(tester, '89-suggests');
    await tap(tester, '+ Eating out');
    expect(data.book.budgets.single.id, 'eating');
    expect(ask, findsOneWidget);
    expect(find.textContaining('budget for Eating out?'), findsOneWidget);
    expect(card, findsNothing, reason: 'one nudge at a time');
    await shot(tester, '90-ask');
    await tap(tester, 'Not now');
    expect(ask, findsNothing);
    expect(card, findsOneWidget);
    await say('Dinner 20');
    expect(ask, findsNothing, reason: 'once per category');

    await say('Petrol 50');
    await tap(tester, '+ Transport');
    await tap(tester, ask);
    await type(tester, 1, '300');
    await tap(tester, 'Save budget');
    expect(reply('Transport', '250'), findsOneWidget);
    expect(ask, findsNothing);
    expect(card, findsNothing);
    await rest(tester);
    // Another category is still offered one.
    await say('Cinema 25');
    await tap(tester, '+ Fun');
    expect(ask, findsOneWidget);

    await tap(tester, 'Wallets');
    await shot(tester, '91-wallets');
    Color? total() => tester.widget<MoneyText>(find.byType(MoneyText)).colour;
    expect(data.book.allWallets, isNegative);
    expect(total(), looks[defaultLook]!.light.down);
    await tap(tester, 'Add what you have now');
    await type(tester, 0, '1,200');
    await tap(tester, 'Save');
    expect(data.book.allWallets, 120000, reason: 'what there is now');
    expect(total(), isNull);
    expect(find.text('Add what you have now'), findsNothing);
    await tap(tester, 'Undo');
    expect(data.book.allWallets, -11300);
    await tap(tester, find.byTooltip('Don’t remind me'));
    expect(find.text('Add what you have now'), findsNothing);
    await rest(tester);
  });

  testWidgets('type in the chat bar like a chat', (tester) async {
    await open(tester);
    budgets();
    final bar = find.byType(TextField);
    Future<void> say(String text) async {
      await tester.enterText(bar, text);
      await tester.pumpAndSettle();
      await tap(tester, find.bySemanticsLabel('Send'));
    }

    expect(find.bySemanticsLabel('Send'), findsNothing);
    await tap(tester, bar);
    expect(find.byType(SheetFrame), findsNothing);
    await tester.enterText(bar, 'Lunch 18');
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Add with details'), findsNothing);
    await shot(tester, '80-typing');
    await tap(tester, find.bySemanticsLabel('Send'));
    expect(find.textContaining('a day'), findsNothing);
    expect(reply('Eating out', '482'), findsOneWidget);
    expect(find.text('From Bank'), findsOneWidget);
    expect(find.bySemanticsLabel('Add with details'), findsOneWidget);
    // The keyboard stays, by the button and by the keyboard's own Send.
    bool focused() => tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode
        .hasFocus;
    expect(focused(), isTrue);
    await tester.enterText(bar, 'petrol 50 cash');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(focused(), isTrue);
    expect(find.text('From Cash'), findsOneWidget);
    expect(reply('Transport', '350'), findsOneWidget);

    // Not sure: it asks, and the answer can be typed.
    await say('Flowers 40');
    expect(data.book.entries, hasLength(2));
    const which = 'Which category should I take it from?';
    expect(find.text(which), findsOneWidget);
    await shot(tester, '81-asks');
    await say('presents');
    expect(find.textContaining('I don’t have “presents”'), findsOneWidget);
    await shot(tester, '82-unknown');
    await say('fun');
    expect(data.book.entries.last.budget, 'fun');
    expect(data.waiting, isEmpty);
    expect(find.text(which), findsOneWidget, reason: 'the talk stays');
    expect(reply('Fun', '310'), findsOneWidget);
    await shot(tester, '83-answered');

    // It learned that one. Tapping an answer and adding a category work too.
    await say('Flowers 25');
    expect(data.book.entries.last.sen, 2500);
    await say('Rug 90');
    await tap(tester, '+ New');
    await type(tester, 0, 'Home');
    await tap(tester, 'Add category');
    expect(reply('Home', '90'), findsOneWidget);
    expect(data.book.entries.last.label, 'Rug');

    // Sending goes back to the newest message.
    await tester.drag(find.byKey(const ValueKey('talk')), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(reply('Home', '90'), findsNothing);
    await say('Sofa 900');
    expect(find.text('Don’t add this'), findsOneWidget);
    await tap(tester, 'Don’t add this');
    expect(data.waiting, isEmpty);
    await tap(tester, 'Undo');
    expect(data.waiting.single.text, 'Sofa 900');
    await say('cancel');
    expect(data.waiting, isEmpty);
    expect(data.book.entries, hasLength(5));
    await rest(tester);

    // The keyboard is up, on small phones too, and with big text.
    await say('Lamp 30');
    for (final (size, text) in [
      (const Size(390, 844), 1.0),
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 1.6),
      (const Size(844, 390), 1.0),
    ]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.4);
      await tester.pumpAndSettle();
      await shot(tester, '84-${size.width.toInt()}-keyboard');
    }
    await rest(tester);
  });

  testWidgets('the chat reminds when a budget runs low', (tester) async {
    await open(tester);
    budgets();
    final bar = find.byType(TextField);
    for (final text in [
      'Lunch 18',
      'Dinner 250',
      'Coffee 150',
      'Cake 82',
      'Pizza 30',
    ]) {
      await tester.enterText(bar, text);
      await tester.pumpAndSettle();
      await tap(tester, find.bySemanticsLabel('Send'));
    }
    expect(reply('Eating out', '30'), findsOneWidget);
    await shot(tester, '85-reminders');
  });

  testWidgets('Claude100 200 is RM 200 for Claude100', (tester) async {
    await open(tester);
    budgets();
    await tap(tester, find.bySemanticsLabel('Add with details'));
    await type(tester, 0, 'Claude100 200');
    await tap(tester, 'Bills');
    expect(find.text('RM 200 for Claude100, in Bills'), findsOneWidget);
    await tap(tester, 'Send');
    expect(data.book.entries.single.sen, 20000);
    expect(data.book.bills.single.name, 'Claude100');
    // Next time it is one tap, with last time's amount.
    await rest(tester);
    await tap(tester, find.bySemanticsLabel('Add with details'));
    await tap(tester, 'Claude100 ✓');
    expect(find.text('RM 200 for Claude100, in Bills'), findsOneWidget);
    await type(tester, 0, 'Claude100');
    expect(find.text('Add an amount, with a space before it'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
  });

  testWidgets('change and remove a spend', (tester) async {
    await open(tester);
    budgets();
    data.spend(
      sen: 1800,
      name: 'Lunch',
      budget: 'eating',
      wallet: data.book.wallets.first.id,
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Lunch');
    await type(tester, 0, 'Lunch 20');
    await tap(tester, 'Fun');
    await tap(tester, 'Yesterday');
    await tap(tester, 'Cash');
    await tap(tester, 'Save');
    final e = data.book.entries.single;
    expect((e.sen, e.budget, e.day), (2000, 'fun', '2026-12-22'));
    expect(data.book.balance(data.book.wallets.last.id), 16000);
    await rest(tester);
    await tap(tester, 'Lunch');
    await tap(tester, 'Remove it');
    expect(data.book.entries, isEmpty);
    await rest(tester);
  });

  testWidgets('tap or hold a spend in the chat to change it', (tester) async {
    await open(tester);
    budgets();
    await tester.enterText(find.byType(TextField), 'Lunch 18');
    await tester.pumpAndSettle();
    await tap(tester, find.bySemanticsLabel('Send'));
    await tester.longPress(find.text('Lunch'));
    await tester.pumpAndSettle();
    expect(find.text('Change this'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, 'Lunch');
    await tap(tester, 'Remove it');
    expect(data.book.entries, isEmpty);
    await rest(tester);
  });

  testWidgets('amounts show how they change', (tester) async {
    await open(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    budgets();
    await tester.pumpAndSettle();
    expect(find.text('RM 4,180'), findsOneWidget);
    final bank = data.book.wallets.first.id;
    final undo = data.spend(
      sen: 1800,
      name: 'Lunch',
      budget: 'eating',
      wallet: bank,
    );
    await tester.pump();
    for (final ms in [60, 100, 400, 500, 250]) {
      await tester.pump(Duration(milliseconds: ms));
      expect(
        tester.widget<Text>(find.text('−RM 18').last).style!.color,
        looks['blue']!.light.down,
      );
      await shot(tester, '87-falling-$ms');
    }
    await tester.pumpAndSettle();
    expect(find.text('−RM 18'), findsNothing);
    expect(find.text('RM 4,162'), findsOneWidget);
    undo();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('+RM 18'), findsWidgets);
    // A changed plan is not money moving.
    data.saveBudgets(const {'fun': 0});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('+RM 18'), findsNothing);
    expect(find.text('RM 3,830'), findsOneWidget);

    await tap(tester, 'Wallets');
    data.income(520000, bank);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final rising = find.text('+RM 5,200').last;
    final low = tester.getTopLeft(rising).dy;
    // It merges into the number from below, and only then the number runs.
    expect(find.text('RM 6,600'), findsOneWidget);
    await shot(tester, '88-rising-1');
    await tester.pump(const Duration(milliseconds: 420));
    expect(tester.getTopLeft(rising).dy, lessThan(low));
    await shot(tester, '88-rising-2');
    await tester.pump(const Duration(milliseconds: 230));
    await shot(tester, '88-rising-3');
    expect(find.text('+5,200'), findsNothing, reason: 'only the big one');
    expect(find.text('11,620'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('+RM 5,200'), findsNothing);
    // Nothing gives away an amount that is hidden.
    data.set('hide', '1');
    await tester.pumpAndSettle();
    data.income(1000, bank);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('+'), findsNothing);
    await tester.pumpAndSettle();
  });

  test('red and green can be read in every look', () {
    double ratio(Color a, Color b) {
      final l = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (l[1] + 0.05) / (l[0] + 0.05);
    }

    for (final look in looks.values) {
      for (final p in [look.light, look.dark]) {
        for (final colour in [p.down, p.up]) {
          for (final back in [p.back, p.card]) {
            expect(ratio(colour, back), greaterThan(4.5), reason: look.name);
          }
        }
      }
    }
  });

  testWidgets('wallets, debts and savings', (tester) async {
    await open(tester);
    await tap(tester, 'Wallets');
    await tap(tester, 'Add money in');
    await type(tester, 0, '5200');
    await tap(tester, 'Add money');
    expect(find.text('RM 11,800'), findsOneWidget);
    await shot(tester, '06-wallets');
    await tap(tester, 'Bank');
    await type(tester, 1, '100');
    await tap(tester, 'Save');
    expect(find.text('RM 280'), findsOneWidget);
    await tap(tester, 'Add a wallet');
    await type(tester, 0, 'E-wallet');
    await type(tester, 1, '95.50');
    await tap(tester, 'Add wallet');
    expect(find.text('RM 375.50'), findsOneWidget);

    await tap(tester, 'Owed');
    await tap(tester, 'Add a debt');
    await type(tester, 0, 'Farid');
    await type(tester, 1, '60');
    await shot(tester, '07-debt');
    await tap(tester, 'Save debt');
    await tap(tester, 'Add a debt');
    await tap(tester, 'I owe them');
    await type(tester, 0, 'Dan');
    await type(tester, 1, '45');
    await tap(tester, 'Save debt');
    await rest(tester);
    await shot(tester, '08-owed');
    await tap(tester, find.text('Debt paid').first);
    await type(tester, 0, '70');
    expect(find.text('That is more than RM 60.'), findsOneWidget);
    await type(tester, 0, '20');
    await tap(tester, 'Debt paid');
    expect(find.text('RM 40 still to go'), findsOneWidget);

    await tap(tester, 'Savings');
    await tap(tester, 'Start a savings jar');
    await type(tester, 0, 'Trip');
    await type(tester, 1, '100');
    await tap(tester, 'Save goal');
    await tap(tester, 'Pour money in');
    await type(tester, 0, '9999');
    expect(find.textContaining('There is only'), findsOneWidget);
    await type(tester, 0, '60');
    await tap(tester, 'Pour');
    expect(find.text('RM 40 to go'), findsOneWidget);
    await rest(tester);
    await shot(tester, '09-savings');
    await tap(tester, 'Take money out');
    await type(tester, 0, '10');
    await tap(tester, 'Take out');
    await tap(tester, 'Pour money in');
    await tap(tester, 'E-wallet');
    await type(tester, 0, '50');
    await tap(tester, 'Pour');
    expect(find.text('You filled the jar'), findsOneWidget);
    await shot(tester, '10-win');
    await tap(tester, 'Back');
    final all = data.book.allWallets;
    await tap(tester, 'Empty the jar');
    await tap(tester, 'Move it and finish');
    expect(find.text('What are you saving for?'), findsOneWidget);
    expect(data.book.allWallets, all + 10000);
    await tap(tester, 'Undo');
    expect(find.text('You reached your goal!'), findsOneWidget);
    await tap(tester, 'Chat');
    await shot(tester, '11-history');
    await tap(tester, 'You lent Farid RM 60');
    await tap(tester, 'Remove it');
    expect(data.book.debts.length, 1);
    await rest(tester);
  });

  testWidgets('add your own categories', (tester) async {
    await open(tester);
    budgets();
    await tester.pumpAndSettle();
    await tap(tester, 'All categories');
    await tap(tester, 'Add a category');
    await type(tester, 0, 'groceries');
    expect(find.text('You already have groceries.'), findsOneWidget);
    await tap(tester, 'Add category');
    expect(data.book.budgets, hasLength(6));
    await type(tester, 0, 'Pets');
    await type(tester, 1, '200');
    await shot(tester, '60-new-category');
    await tap(tester, 'Add category');
    expect(data.book.budgets.last.monthly, 20000);
    await rest(tester);
    await shot(tester, '61-all-categories');
    await tap(tester, find.byTooltip('Close'));

    // Straight from a spend: it is picked, and the typed text stays.
    await tap(tester, find.bySemanticsLabel('Add with details'));
    await type(tester, 0, 'Flowers 40');
    await tap(tester, '+ New');
    await type(tester, 0, 'Gifts');
    await tap(tester, 'Add category');
    expect(find.text('RM 40 for Flowers, in Gifts'), findsOneWidget);
    await shot(tester, '62-spend');
    await tap(tester, 'Send');
    await rest(tester);
    expect(reply('Gifts', '40'), findsOneWidget);
    await shot(tester, '63-chat');

    // The reply is about the spend, so holding it lets the category be changed.
    await tester.longPress(reply('Gifts', '40'));
    await tester.pumpAndSettle();
    expect(find.text('Change this'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, 'All categories');
    await tap(tester, 'Gifts');
    await shot(tester, '64-used');
    await tap(tester, 'Delete category');
    expect(find.textContaining('stays in your history'), findsOneWidget);
    await shot(tester, '64-asks');
    await tap(tester, 'Keep it');
    expect(data.book.budgets, hasLength(8));
    await tap(tester, find.byTooltip('Close').last);
    await shot(tester, '64b-all');
    await tap(tester, 'Pets');
    await tap(tester, 'Delete category');
    expect(find.textContaining('200 a month'), findsOneWidget);
    await tap(tester, 'Delete');
    expect(find.text('Pets'), findsNothing);
    await tap(tester, find.byTooltip('Close'));
    expect(data.book.budgets, hasLength(7));

    // An older spend keeps its answer, and changing it corrects the next.
    final bank = data.book.wallets.first.id;
    data.spend(sen: 1800, name: 'Lunch', budget: 'eating', wallet: bank);
    data.spend(sen: 3200, name: 'Dinner', budget: 'eating', wallet: bank);
    await tester.pumpAndSettle();
    expect(reply('Eating out', '482'), findsOneWidget);
    expect(reply('', '450'), findsOneWidget);
    await shot(tester, '66-replies');
    await tap(tester, 'Lunch');
    await type(tester, 0, 'Lunch 28');
    await tap(tester, 'Save');
    expect(reply('', '472'), findsOneWidget);
    expect(reply('', '440'), findsOneWidget);
    await rest(tester);

    for (final name in [
      'Pets',
      'Petrol',
      'Clothes',
      'Kids',
      'School',
      'Parents',
      'Travel',
      'Hobbies',
      'Coffee',
      'Home',
      'Garden',
      'Repairs',
      'Insurance',
      'Tax',
      'Charity',
      'Beauty',
      'Sports',
      'Music',
      'Books',
      'Phone',
      'Parking',
      'Snacks',
      'Other',
    ]) {
      data.addBudget(name, sen: 10000);
    }
    expect(data.book.budgets, hasLength(30));
    data.spend(
      sen: 2500,
      name: 'Cat food',
      budget: data.book.budgets[7].id,
      wallet: bank,
    );
    await tester.pumpAndSettle();
    await shot(tester, '70-chat-30');
    await tap(tester, 'All categories');
    await shot(tester, '71-all-30');
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, find.bySemanticsLabel('Add with details'));
    await type(tester, 0, 'Shirt 60');
    await shot(tester, '72-spend-30');
    await tap(tester, 'See all 30');
    await shot(tester, '73-spend-all-30');
    await tap(tester, 'Clothes');
    expect(find.text('RM 60 for Shirt, in Clothes'), findsOneWidget);
    expect(find.text('Snacks'), findsNothing);
    await tap(tester, 'Send');
    await rest(tester);
    await tap(tester, find.bySemanticsLabel('Settings'));
    await shot(tester, '74-settings-30');
    await tap(tester, 'Chat');
    for (final (size, text) in [
      (const Size(390, 844), 1.0),
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 1.6),
      (const Size(844, 390), 1.0),
    ]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      for (final layout in ['chat', 'grid']) {
        data.set('layout', layout);
        await tester.pumpAndSettle();
        await shot(tester, '65-${size.width.toInt()}-$layout');
      }
    }
  });

  testWidgets('the wallets are one tap away while setting budgets', (
    tester,
  ) async {
    await open(tester);
    Finder line(String text) => find.textContaining(text, findRichText: true);
    final info = find.byTooltip('Compare with your wallets');
    final bank = data.book.wallets.first.id;
    // Spent already, so it is out of the wallets: 6,600 - 200 = 6,400.
    data.spend(sen: 20000, name: 'Market', budget: 'groceries', wallet: bank);
    await tester.pumpAndSettle();
    await tap(tester, 'Not now');
    await tap(tester, 'Set your budgets');
    await tap(tester, 'Groceries');
    await type(tester, 1, '900');
    expect(line('in your wallets'), findsNothing);
    await tap(tester, info);
    expect(line('RM 6,400 in your wallets'), findsOneWidget);
    expect(line('RM 700 still to spend in your budgets'), findsOneWidget);
    expect(line('RM 5,700 not planned yet'), findsOneWidget);
    await shot(tester, '81-all-info');
    await tap(tester, find.byTooltip('Close').last);
    // What was typed is still there.
    await tap(tester, 'Save budget');
    await tap(tester, 'Health');
    await type(tester, 1, '6000');
    await tap(tester, info);
    expect(line('RM 300 more than you have now'), findsOneWidget);
    await tap(tester, find.byTooltip('Close').last);
    await tap(tester, 'Save budget');
    expect(data.book.planTotal(), 690000, reason: 'over is still saved');

    await rest(tester);
    await tap(tester, 'Groceries');
    await type(tester, 1, '599');
    await shot(tester, '83-one');
    await tap(tester, info);
    expect(line('RM 1 not planned yet'), findsOneWidget);
    await shot(tester, '83-one-info');
    await tap(tester, find.byTooltip('Close').last);
    expect(find.text('599'), findsOneWidget);
    await tap(tester, 'Save budget');
    expect(data.book.budget('groceries')!.monthly, 59900);
    await rest(tester);

    data.set('hide', '1');
    await tester.pumpAndSettle();
    await tap(tester, 'Add a category');
    await type(tester, 0, 'Baby');
    await type(tester, 1, '2');
    await tap(tester, info);
    expect(line('RM 6,400'), findsNothing);
    expect(line('More than you have now'), findsOneWidget);
    await shot(tester, '84-hidden');
    await tap(tester, find.byTooltip('Close').last);
    expect(find.widgetWithText(TextField, 'Baby'), findsOneWidget);
    await shot(tester, '84-new');
    await tap(tester, find.byTooltip('Close').last);
    await tap(tester, 'Discard');
    expect(find.text('New category'), findsNothing);
  });

  testWidgets('asks before typed budgets are lost', (tester) async {
    // Tall enough to see some of the page above the panel.
    await open(tester, size: const Size(390, 1100));
    [...data.book.budgets].forEach(data.removeBudget);
    await tester.pumpAndSettle();
    await tap(tester, 'Add your first category');
    final sheet = find.text('New category');
    final asks = find.text('Discard your changes?');
    // Nothing typed, nothing to ask.
    await tester.tapAt(const Offset(195, 4));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);

    await tap(tester, 'Add your first category');
    await type(tester, 0, '900');
    Future<void> asked(Future<void> Function() leave) async {
      await leave();
      await tester.pumpAndSettle();
      expect(asks, findsOneWidget);
      await tap(tester, 'Keep editing');
      expect(asks, findsNothing);
      expect(find.widgetWithText(TextField, '900'), findsOneWidget);
    }

    await asked(() => tester.tapAt(const Offset(195, 4)));
    await shot(tester, '100-budgets');
    await asked(() => tester.tap(find.byTooltip('Close')));
    await asked(() => tester.binding.handlePopRoute());
    await asked(() => tester.fling(sheet, const Offset(0, 300), 1500));

    // A tap outside the question keeps everything too.
    await tester.tapAt(const Offset(195, 4));
    await tester.pumpAndSettle();
    await shot(tester, '101-asks');
    await tester.tapAt(const Offset(195, 4));
    await tester.pumpAndSettle();
    expect(asks, findsNothing);
    expect(find.widgetWithText(TextField, '900'), findsOneWidget);

    // Back as it was, there is nothing to lose.
    await type(tester, 0, '');
    await tester.fling(sheet, const Offset(0, 300), 1500);
    await tester.pumpAndSettle();
    expect(asks, findsNothing);
    expect(sheet, findsNothing);

    await tap(tester, 'Add your first category');
    await type(tester, 0, '900');
    await tester.tapAt(const Offset(195, 4));
    await tester.pumpAndSettle();
    await tap(tester, 'Discard');
    expect(sheet, findsNothing);
    expect(data.book.budgets, isEmpty);

    // Saving never asks.
    await tap(tester, 'Add your first category');
    await type(tester, 0, '900');
    await tap(tester, 'Add category');
    expect(asks, findsNothing);
    expect(data.book.budgets.single.name, '900');
    await rest(tester);
  });

  testWidgets('changing a spend asks before the change is lost', (
    tester,
  ) async {
    await open(tester);
    data.say('Lunch 18');
    await tester.pumpAndSettle();
    await tap(tester, find.textContaining('Lunch').first);
    expect(find.text('Change this'), findsOneWidget);
    await tester.tapAt(const Offset(195, 4));
    await tester.pumpAndSettle();
    expect(find.text('Change this'), findsNothing);
    await tap(tester, find.textContaining('Lunch').first);
    await tap(
      tester,
      find.descendant(
        of: find.byType(SheetFrame),
        matching: find.text('Groceries'),
      ),
    );
    await tester.tapAt(const Offset(195, 4));
    await tester.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tap(tester, 'Discard');
    expect(data.book.entries.single.budget, 'eating');
  });

  testWidgets('an unsent message stays, and closing the app asks', (
    tester,
  ) async {
    final left = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') left.add(call.method);
        return null;
      },
    );
    await open(tester);
    await type(tester, 0, 'Lunch 1');
    await tap(tester, 'Wallets');
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Chat');
    expect(find.text('Lunch 1'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tap(tester, 'Keep editing');
    expect(left, isEmpty);
    expect(find.text('Lunch 1'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, 'Discard');
    expect(left, hasLength(1));

    // With nothing typed, back closes the app at once.
    await type(tester, 0, '');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsNothing);
    expect(left, hasLength(2));
  });

  testWidgets('the first wallets page has a way back', (tester) async {
    await open(tester, started: false);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Cash');
    await type(tester, 0, '1,000');
    await tap(tester, 'Add');
    await shot(tester, '106-first-wallets');
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('Who is this budget for?'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tap(tester, 'Keep editing');
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    expect(find.text('RM 1,000'), findsOneWidget, reason: 'nothing is lost');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Who is this budget for?'), findsOneWidget);
  });

  testWidgets('a picked chip counts as a change', (tester) async {
    await open(tester);
    await tap(tester, 'Owed');
    await tap(tester, 'Add a debt');
    await tap(tester, 'I owe them');
    await tap(tester, find.byTooltip('Close'));
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tap(tester, 'Discard');
    expect(find.byType(SheetFrame), findsNothing);
  });

  testWidgets('the family page has a way back', (tester) async {
    await open(tester);
    await tap(tester, find.bySemanticsLabel('Settings'));
    await shot(tester, '103-settings');
    for (final leave in [
      () => tap(tester, find.byTooltip('Back')),
      () async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      },
    ]) {
      await tap(tester, 'Share with your family');
      expect(find.text('Start a family'), findsOneWidget);
      await shot(tester, '104-family');
      await leave();
      expect(find.text('Start a family'), findsNothing);
      expect(find.text('Share with your family'), findsOneWidget);
      expect(data.familySpace, isFalse);
    }
  });

  testWidgets('a small phone also reaches every category', (tester) async {
    await open(tester, size: const Size(360, 640));
    budgets();
    await tester.pumpAndSettle();
    expect(find.text('All categories'), findsOneWidget);
    await shot(tester, '105-small');
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(find.text('All categories'), findsNothing);
  });

  testWidgets('several savings jars', (tester) async {
    await open(tester);
    await tap(tester, 'Savings');
    Future<void> goal(String name, String target) async {
      await type(tester, 0, name);
      await type(tester, 1, target);
      await tap(tester, 'Save goal');
    }

    await tap(tester, 'Start a savings jar');
    await goal('Langkawi trip', '3000');
    await tap(tester, 'Pour money in');
    await type(tester, 0, '1200');
    await tap(tester, 'Pour');
    await rest(tester);
    await shot(tester, '40-one-jar');
    await tap(tester, 'Add another jar');
    await goal('New phone', '400');
    await rest(tester);
    await tap(tester, 'New phone');
    await tap(tester, 'Pour money in');
    await type(tester, 0, '400');
    await tap(tester, 'Pour');
    await tap(tester, 'Back');
    await tap(tester, find.byTooltip('All jars'));
    await tap(tester, 'Add a jar');
    await goal('Emergency', '5000');
    await rest(tester);
    expect(find.text('RM 1,600'), findsOneWidget);
    expect(find.text('RM 1,800 to go'), findsOneWidget);
    expect(find.text('You reached your goal!'), findsOneWidget);
    await shot(tester, '41-jars');

    // The phone's back button goes to the list first, then home.
    await tap(tester, 'Langkawi trip');
    await shot(tester, '42-jar');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Add a jar'), findsOneWidget);

    // Editing changes only the jar that is open.
    await tap(tester, 'Emergency');
    await tap(tester, 'Edit goal');
    await shot(tester, '43-edit');
    await goal('Rainy day', '6000');
    await tap(tester, 'Savings');
    expect(find.text('Langkawi trip'), findsOneWidget);
    expect(find.text('RM 6,000 to go'), findsOneWidget);

    await tap(tester, 'Rainy day');
    await tap(tester, 'Edit goal');
    await tap(tester, 'Remove this jar');
    expect(find.text('Rainy day'), findsNothing);
    await tap(tester, 'Undo');
    expect(find.text('Rainy day'), findsOneWidget);
    await tap(tester, 'Savings');
    await tap(tester, 'New phone');
    await tap(tester, 'Edit goal');
    expect(find.text('Remove this jar'), findsNothing);
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, 'Empty the jar');
    await tap(tester, 'Move it and finish');
    expect(find.text('RM 1,200'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('What did you spend?'), findsOneWidget);
    await rest(tester);
    data.set('mode', 'dark');
    await tap(tester, 'Savings');
    await shot(tester, '44-jars-dark');

    for (final (size, text) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 1.6),
      (const Size(1280, 800), 1.0),
      (const Size(844, 390), 1.0),
    ]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      await tap(tester, 'Savings');
      await shot(tester, '45-${size.width.toInt()}-jars');
      await tap(tester, 'Langkawi trip');
      await shot(tester, '45-${size.width.toInt()}-jar');
    }
  });

  testWidgets('settings: look, backup, restore and erase', (tester) async {
    await open(tester);
    budgets();
    await tap(tester, find.bySemanticsLabel('Settings'));
    await shot(tester, '12-settings');
    await tap(tester, 'Appearance');
    await shot(tester, '13-appearance');
    await tap(tester, 'Dark');
    await tap(tester, 'Navy and pink');
    await tap(tester, 'Grid');
    await tap(tester, 'See my budget');
    await shot(tester, '14-grid-dark');
    await tap(tester, find.bySemanticsLabel('Add to Transport'));
    await type(tester, 0, '20');
    expect(find.text('RM 20 for Transport, in Transport'), findsOneWidget);
    await tap(tester, 'Save');
    expect(data.book.entries.single.budget, 'transport');

    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Automatic backup');
    await tap(tester, 'Save a file instead');
    expect(find.text('Backup saved'), findsOneWidget);
    await tap(tester, 'Automatic backup');
    expect(find.text('Last file saved: Today'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    final good = files.content!;
    await tap(tester, 'Erase everything');
    await tap(tester, 'Erase');
    await tester.runAsync(() => Future.delayed(Durations.short4));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
    files.content = 'not a backup';
    await tap(tester, 'Restore a backup');
    await tap(tester, 'Use a backup file instead');
    expect(find.text('This file is not a budget backup.'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    files.content = good;
    await tap(tester, 'Restore a backup');
    await tap(tester, 'Use a backup file instead');
    await tester.runAsync(() => Future.delayed(Durations.short4));
    await tester.pumpAndSettle();
    expect(data.book.entries.single.sen, 2000);
    await rest(tester);
  });

  testWidgets('one look for the personal and the family side', (tester) async {
    final store = Store(NativeDatabase.memory());
    Future<void> start() async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        data = Controller(store, clock: () => DateTime(2026, 12, 23, 14));
        await data.load();
      });
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: BudgetApp(data: data),
        ),
      );
      await tester.pumpAndSettle();
    }

    void looksLike(Color back, {required bool grid}) {
      final page = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(page).scaffoldBackgroundColor, back);
      expect(find.text('Budgets'), grid ? findsOneWidget : findsNothing);
      expect(find.text('Chat'), grid ? findsNothing : findsOneWidget);
    }

    await open(tester);
    await tester.runAsync(
      () => store.writeFamily(
        link: {
          'key': base64Encode(List.filled(32, 7)),
          'fid': 'family',
          'me': 'me',
          'app': appVersion,
        },
      ),
    );
    await start();
    data.setUpUsual([(name: 'Bank', sen: 642000)]);
    await tester.pumpAndSettle();

    // Chosen on the personal side.
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Appearance');
    await tap(tester, 'Dark');
    await tap(tester, 'Navy and pink');
    await tap(tester, 'Grid');
    await tap(tester, 'See my budget');
    looksLike(looks['navy']!.dark.back, grid: true);
    await tap(tester, 'Family');
    expect(data.shared, isTrue);
    looksLike(looks['navy']!.dark.back, grid: true);
    await shot(tester, '15-family-grid-dark');

    // Chosen on the family side.
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Appearance');
    await tap(tester, 'Light');
    await tap(tester, 'Green and lime');
    await shot(tester, '16-family-appearance');
    await tap(tester, 'Chat');
    await tap(tester, 'See my budget');
    looksLike(looks['lime']!.light.back, grid: false);
    await tap(tester, 'Personal');
    looksLike(looks['lime']!.light.back, grid: false);

    // It stays on this phone, also after closing the app.
    expect(data.family.unsent, isFalse);
    expect(data.family.book.settings, isEmpty);
    await tap(tester, 'Family');
    // Saving needs both real time and the test's own clock.
    var saved = false;
    unawaited(data.saved.then((_) => saved = true));
    for (var i = 0; i < 100 && !saved; i++) {
      await tester.runAsync(() => Future.delayed(Durations.short1));
      await tester.pump();
    }
    expect(saved, isTrue);
    await start();
    expect(data.shared, isTrue);
    looksLike(looks['lime']!.light.back, grid: false);
  });

  testWidgets('a full budget in every look, on small and large screens', (
    tester,
  ) async {
    await open(tester);
    budgets();
    final bank = data.book.wallets.first.id;
    void spend(int day, String name, String budget, int sen) => data.spend(
      sen: sen,
      name: name,
      budget: budget,
      wallet: bank,
      day: '2026-12-${'$day'.padLeft(2, '0')}',
    );
    spend(1, 'Rent', 'bills', 110000);
    spend(3, 'Internet', 'bills', 13900);
    spend(16, 'Market', 'groceries', 8200);
    spend(22, 'Toll', 'transport', 1200);
    spend(23, 'Concert with a very long name indeed', 'fun', 41050);
    spend(23, 'Petrol', 'transport', 5000);
    spend(23, 'Lunch', 'eating', 1800);
    await tester.pumpAndSettle();
    await shot(tester, '20-chat');
    data.set('layout', 'grid');
    await tester.pumpAndSettle();
    await shot(tester, '21-grid');
    // From 90% of the plan, the share spent is red. The plan is RM 4,180.
    Color? share(String text) =>
        (tester.widget<Text>(find.textContaining(text)).textSpan! as TextSpan)
            .style!
            .color;
    expect(share('43%'), isNull);
    for (final (sen, text, red) in [
      (192850, '89%', false),
      (195000, '90%', true),
    ]) {
      final undo = data.spend(
        sen: sen,
        name: 'Trip',
        budget: 'fun',
        wallet: bank,
      );
      await tester.pumpAndSettle();
      expect(share(text), red ? looks['blue']!.light.down : null);
      await shot(tester, '21a-$text');
      undo();
    }
    // More than the whole plan: both layouts go below zero.
    final undo = data.spend(
      sen: 300000,
      name: 'Sofa',
      budget: 'fun',
      wallet: bank,
    );
    await tester.pumpAndSettle();
    expect(find.text('−RM 631.50'), findsOneWidget);
    await shot(tester, '21b-grid-over');
    data.set('layout', 'chat');
    await tester.pumpAndSettle();
    expect(find.text('−RM 631.50'), findsOneWidget);
    expect(find.textContaining('over budget'), findsOneWidget);
    await shot(tester, '21c-chat-over');
    data.set('layout', 'grid');
    undo();
    data.dontAskForBackup(); // Its offer comes before last week.
    await tester.pumpAndSettle();
    await tap(tester, 'See how you did');
    await shot(tester, '22-week');
    await tap(tester, 'Back');
    await tap(tester, 'Bills');
    await shot(tester, '23-bills');
    await tap(tester, find.byTooltip('Close'));
    for (final (size, text) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 1.6),
      (const Size(1280, 800), 1.0),
      (const Size(844, 390), 1.0),
    ]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      for (final layout in ['chat', 'grid']) {
        data.set('layout', layout);
        await tester.pumpAndSettle();
        await shot(tester, '30-${size.width.toInt()}-$layout');
        await tap(tester, layout == 'chat' ? 'Chat' : 'Budgets');
        for (final t in ['Wallets', 'Owed', 'Savings']) {
          await tap(tester, t);
        }
        await tap(tester, find.bySemanticsLabel('Settings'));
        await tap(tester, 'Appearance');
        await tap(tester, layout == 'chat' ? 'Chat' : 'Budgets');
      }
    }
    for (final look in looks.keys) {
      data.set('colour', look);
      await tester.pumpAndSettle();
    }
    expect(decodeBackup(encodeBackup(data.book.items, data.now)), isNotEmpty);
  });

  testWidgets('a wrong invite is explained, and a right one can be pasted', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => switch (call.method) {
        'Clipboard.getData' when copied == 'no' => throw PlatformException(
          code: 'no',
        ),
        'Clipboard.getData' => {'text': copied},
        _ => null,
      },
    );
    await open(tester);
    data.set('space', 'family');
    await tester.pumpAndSettle();
    await tap(tester, 'I have an invite');
    await tap(tester, 'Ask to join');
    expect(find.text('Please paste your invite first.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'ABCD-1234');
    await tap(tester, 'Ask to join');
    expect(find.text('Please add your name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Aina');
    await tap(tester, 'Ask to join');
    expect(find.textContaining('not a valid invite'), findsOneWidget);
    await shot(tester, '60-wrong-invite');

    copied = 'hello';
    await tap(tester, 'Paste');
    expect(find.textContaining('What you copied is not'), findsOneWidget);
    copied = 'no';
    await tap(tester, 'Paste');
    expect(find.textContaining('Pasting was not allowed'), findsOneWidget);
    final code = await Code.write(CodeType.invite, List.filled(16, 7));
    copied = 'Join us!\n\n$code\n\nIt works once.';
    await tap(tester, 'Paste');
    expect(find.text(code), findsOneWidget);
    expect(find.byType(ProblemCard), findsNothing);
    await shot(tester, '61-pasted');
  });

  testWidgets('someone without a family hears of a new version', (
    tester,
  ) async {
    const apk =
        'https://github.com/zulhisyamsofi/budget-tracker/releases/download/'
        'v99.0.0/budget-tracker-99.0.0.apk';
    var out = false;
    var hour = 10;
    final opened = <Uri>[];
    await open(
      tester,
      clock: () => DateTime(2026, 12, 23, hour),
      client: MockClient((request) async {
        expect(request.url.host, 'api.github.com');
        return http.Response(
          jsonEncode({
            'tag_name': out ? 'v99.0.0' : 'v0.1.0',
            'assets': [
              {'state': 'uploaded', 'browser_download_url': apk},
            ],
          }),
          200,
        );
      }),
      openLink: (link) async {
        opened.add(link);
        return true;
      },
    );
    expect(find.text('New version available'), findsNothing);

    // Released while the app was in the background.
    out = true;
    hour = 12;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    // Lets the answer arrive.
    await tester.runAsync(() => Future<void>.delayed(Durations.short2));
    await tester.pumpAndSettle();
    expect(find.text('New version available'), findsOneWidget);
    await shot(tester, '70-new-version-alone');
    await tap(tester, 'Download');
    expect(opened, [Uri.parse(apk)]);
    await tap(tester, find.byTooltip('Not now'));
    expect(find.text('New version available'), findsNothing);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('shows the legal notes before starting', (tester) async {
    await open(tester, started: false);
    await shot(tester, '94-start');
    await tap(tester, 'Privacy and disclaimer');
    expect(find.text('Budget Tracker $appVersion'), findsOneWidget);
    await tap(tester, 'Disclaimer');
    expect(find.text(disclaimer.first.text), findsOneWidget);
  });

  testWidgets('shows the legal notes in Settings', (tester) async {
    await open(tester);
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'About this app');
    await shot(tester, '95-about');
    for (final (row, notes) in [
      ('Disclaimer', disclaimer),
      ('Privacy', privacy),
      ('Copyright', rights),
    ]) {
      await tap(tester, row);
      await shot(tester, '96-$row');
      for (final note in notes) {
        expect(find.text(note.title), findsOneWidget);
        expect(find.text(note.text), findsOneWidget);
      }
      await tap(tester, find.byTooltip('Close').last);
    }
    await tap(tester, 'Open-source licences');
    await shot(tester, '97-licences');
    expect(find.text('Powered by Flutter'), findsOneWidget);
  });

  test('the public page has the same words as the app', () {
    final page = File('web/privacy.html').readAsStringSync();
    final shown = [
      for (final m in RegExp('<(?:h3|p)>([^<]+)</').allMatches(page)) m[1],
    ];
    expect(shown, [
      for (final note in [...privacy, ...disclaimer, ...rights]) ...[
        note.title,
        note.text,
      ],
    ]);
  });

  test('fonts and emojis are in the list of licences', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    addLicences();
    final names = {
      await for (final l in LicenseRegistry.licenses) ...l.packages,
    };
    expect(names, containsAll(['Onest', 'Noto Emoji', 'Emojibase']));
  });
}
