import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/family/service.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/emoji_picker.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/money_text.dart';
import 'package:budget_tracker/ui/reactions.dart';
import 'package:budget_tracker/ui/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'family_test.dart' show Line, config, fromNewer;
import 'usual.dart';

/// The family screens on one phone, with a partner on another.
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
  if (Platform.environment['FIRESTORE_EMULATOR_HOST'] == null) {
    test('family screens', () {}, skip: 'Needs the Firebase emulators');
    return;
  }
  final key = GlobalKey();
  final shots = Platform.environment['SHOTS'];
  late Controller data, partner;
  late Line line;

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

  Future<Controller> phone(String wallet) async {
    line = Line();
    var now = DateTime(2026, 12, 23, 14);
    final c = Controller(
      Store(NativeDatabase.memory()),
      // No two things happen at the same moment.
      clock: () => now = now.add(const Duration(milliseconds: 1)),
      config: config,
      client: line,
    );
    await c.load();
    c.setUpUsual([(name: wallet, sen: 100000)]);
    return c;
  }

  /// Lets real requests finish, then draws what came back.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 24; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final png = await (await box.toImage(
        pixelRatio: 2,
      )).toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> tap(WidgetTester tester, Object what) async {
    final found = what is Finder ? what : find.text('$what');
    await tester.ensureVisible(found.last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(found.last);
    await settle(tester);
  }

  Future<void> hold(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.longPress(find.text(text).last);
    await settle(tester);
  }

  Future<void> type(WidgetTester tester, int field, String text) async {
    // An open panel's fields, not those of the screen under it.
    final all = find.byType(TextField);
    final panel = find.byType(SheetFrame);
    final fields = panel.evaluate().isEmpty
        ? all
        : find.descendant(of: panel.last, matching: all);
    await tester.enterText(fields.at(field), text);
    await tester.pump();
  }

  testWidgets('start a family, let a partner in, and share', (tester) async {
    // The real thing, not the stand-in that widget tests get.
    HttpOverrides.global = null;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() async {
      partner = await phone('Aina CIMB');
      data = await phone('Maybank');
    });
    final mine = line;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data),
      ),
    );
    await settle(tester);
    expect(find.text('Personal'), findsNothing);

    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Share with your family');
    await shot(tester, '40-intro');
    await tap(tester, 'Start a family');
    await type(tester, 0, 'Hisyam');
    await tap(tester, 'Start');
    // The first request to a service that just started can take seconds.
    for (var i = 0; i < 10 && !data.family.inside; i++) {
      await settle(tester);
    }
    expect(find.text('Keep this code safe'), findsOneWidget);
    await shot(tester, '41-recovery');
    await tap(tester, 'I have written it down');
    expect(data.joining, isFalse);
    // Nothing is shared until I say so.
    expect(data.family.book.budgets, isEmpty);
    data.saveBudgets({'groceries': 90000, 'eating': 50000});
    await tap(tester, 'Chat');
    await tap(tester, 'All categories');
    await tap(tester, 'Groceries');
    expect(find.text('Only you see it.'), findsOneWidget);
    await tap(tester, 'Shared');
    await shot(tester, '42-share');
    await tap(tester, 'Save budget');
    await shot(tester, '42-shared');
    expect(data.family.book.budgets.single.name, 'Groceries');
    await tap(tester, find.byTooltip('Close'));
    for (final id in ['eating', 'fun']) {
      data.shareBudget(data.book.budget(id)!);
    }
    await settle(tester);
    await shot(tester, '42-family-empty');

    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Your family');
    await tap(tester, 'Invite someone');
    await shot(tester, '43-invite');
    final code = tester
        .widget<SelectableText>(find.byType(SelectableText))
        .semanticsLabel!;
    await tap(tester, find.byTooltip('Close'));
    await tester.runAsync(() => partner.family.ask(code, 'Aina'));
    await tester.pump(const Duration(seconds: 9));
    await settle(tester);
    expect(find.text('Aina wants to join'), findsOneWidget);
    expect(find.text(partner.family.waitingNumber!), findsOneWidget);
    await shot(tester, '44-asking');
    await tap(tester, 'Let them in');
    expect(find.text('Aina wants to join'), findsNothing);

    // The partner pays for something from their own wallet.
    await tester.runAsync(() async {
      await partner.family.sync(people: true);
      partner.spend(
        sen: 8000,
        name: 'Market',
        budget: 'groceries',
        wallet: partner.wallets.single.id,
      );
      await partner.family.saved;
      await partner.family.sync();
      expect(partner.family.unsent, isFalse);
    });
    expect(partner.personal.balance(partner.wallets.single.id), 92000);
    expect(partner.personal.spent('groceries', '2026-12'), 0);

    await tester.pump(const Duration(seconds: 9));
    await settle(tester);
    expect(find.text('Aina'), findsOneWidget);
    await shot(tester, '45-people');
    await tap(tester, 'Aina');
    await shot(tester, '46-member');
    await tap(tester, 'Make Aina an owner');
    expect(data.family.places.every((p) => p.owner), isTrue);

    await tap(tester, 'Chat');
    expect(find.text('Market'), findsOneWidget);
    expect(find.text('Aina, Groceries'), findsOneWidget);
    expect(find.textContaining('CIMB'), findsNothing);
    await tap(tester, find.bySemanticsLabel('Add with details'));
    await type(tester, 0, 'Lunch 18');
    expect(find.text('Maybank'), findsOneWidget);
    await tap(tester, 'Send');
    expect(data.personal.balance(data.wallets.single.id), 98200);
    // Both spends keep their answer, whoever added them.
    expect(reply('Groceries', '820'), findsOneWidget);
    expect(reply('Eating out', '482'), findsOneWidget);
    await shot(tester, '47-family-chat');

    // Money of my own stays out of the family, whatever I answer.
    Future<void> say(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await settle(tester);
      await tap(tester, find.bySemanticsLabel('Send'));
    }

    // Only my own spend can be put right, and my wallet keeps what it paid.
    await say('wrong category');
    expect(find.textContaining('Where should “Lunch” go?'), findsOneWidget);
    await say('fun');
    final lunch = data.family.book.entries.firstWhere(
      (e) => e.label == 'Lunch',
    );
    expect((lunch.budget, lunch.wallet), ('fun', ''));
    expect(data.personal.balance(data.wallets.single.id), 98200);
    await say('should be eating out');
    expect(reply('Eating out', '482'), findsOneWidget);
    expect(find.text('Market'), findsOneWidget);

    final shown = data.family.book.entries.length;
    await say('Salary 5000');
    expect(data.family.book.entries, hasLength(shown));
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await shot(tester, '47m-own-money');
    expect(data.personal.balance(data.wallets.single.id), 598200);
    await say('Lent Ali 50');
    expect(data.personal.owedTotal(toMe: true), 5000);
    expect(data.family.book.entries, hasLength(shown));
    expect(data.family.book.debts, isEmpty);
    expect(data.family.unsent, isFalse);
    for (final e in data.personal.entries.where((e) => !e.kind.ofFamily)) {
      data.removeEntry(e);
    }
    await settle(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);

    // The history says who, and only my own can be changed there.
    await tap(tester, find.byType(MoneyText));
    expect(find.text('RM 98'), findsOneWidget);
    expect(find.text('Groceries, Aina'), findsOneWidget);
    await shot(tester, '47a-history');
    await tap(tester, 'Market');
    expect(find.text('Only Aina can change this.'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, 'Lunch');
    expect(find.text('Change this'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, find.byTooltip('Back'));

    // A reaction to theirs, with one for mine coming back.
    expect(find.byTooltip('React'), findsNothing);
    expect(find.text('Hold the message to react'), findsOneWidget);
    await hold(tester, 'Market');
    // Above its message, which stays in view.
    expect(
      tester.getRect(find.bySemanticsLabel('Funny')).bottom,
      lessThan(tester.getRect(find.text('Market').last).top),
    );
    await shot(tester, '47b-react');
    await tap(tester, find.bySemanticsLabel('Funny'));
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Hold the message to react'), findsNothing);
    // Right under its message, not apart like the next one.
    Finder surface(String text) =>
        find.ancestor(of: find.text(text), matching: find.byType(Tap)).first;
    expect(
      tester.getRect(surface('You')).top -
          tester.getRect(surface('Market')).bottom,
      lessThanOrEqualTo(1),
    );
    await tester.runAsync(() async {
      await partner.family.sync();
      final book = partner.family.book;
      final market = book.entries.firstWhere((e) => e.label == 'Market');
      final lunch = book.entries.firstWhere((e) => e.label == 'Lunch');
      expect(book.reactionsTo(market).single.emoji, '😂');
      partner.react(market, '❤️');
      expect(partner.family.book.reactionsTo(market), hasLength(1));
      partner.react(lunch, '❤️');
      await partner.family.saved;
      await partner.family.sync();
    });
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(find.text('Aina'), findsOneWidget);
    await shot(tester, '47c-reactions');
    // The same emoji again takes it back.
    await tap(tester, 'You');
    await tap(tester, find.bySemanticsLabel('Funny'));
    expect(find.text('You'), findsNothing);

    // With motion, it flies from where it was picked. FILM saves the frames.
    final film = Platform.environment['FILM'];
    var frame = 0;
    Future<void> run(int milliseconds) async {
      for (var t = 0; t < milliseconds; t += 40) {
        await tester.pump(const Duration(milliseconds: 40));
        if (film == null) continue;
        await tester.runAsync(() async {
          final box =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final png = await (await box.toImage(
            pixelRatio: 2,
          )).toByteData(format: ui.ImageByteFormat.png);
          Directory('$film/react').createSync(recursive: true);
          File(
            '$film/react/${'${frame++}'.padLeft(4, '0')}.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
    }

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    await run(200);
    await tester.longPress(find.text('Market').last);
    await run(600);
    final face = find.byWidgetPredicate(
      (w) => w is EmojiText && w.emoji == '😂',
    );
    await tester.tap(find.bySemanticsLabel('Funny'));
    await run(480);
    expect(face, findsNWidgets(2), reason: 'one on its way, one to land on');
    await run(400);
    expect(face, findsNWidgets(10), reason: 'the burst');
    await run(1000);
    expect(face, findsOneWidget);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await settle(tester);
    await tap(tester, 'You');
    await tap(tester, find.bySemanticsLabel('Funny'));
    expect(find.text('You'), findsNothing);

    // Any other emoji, which then has a place in the row.
    Future<void> search(String text) async {
      await tester.enterText(find.byType(TextField).last, text);
      await tester.pumpAndSettle();
    }

    await hold(tester, 'Market');
    await tester.runAsync(loadEmojis);
    await tap(tester, find.bySemanticsLabel('More emojis'));
    await shot(tester, '47d-emojis');
    await tap(tester, find.bySemanticsLabel('Food and drink'));
    await shot(tester, '47e-food');
    await search('kucing');
    expect(find.bySemanticsLabel('cat face'), findsOneWidget);
    await shot(tester, '47f-search');
    await search('qqqq');
    expect(find.textContaining('No emoji found'), findsOneWidget);
    await search('heart on fire');
    await tap(tester, find.bySemanticsLabel('heart on fire'));
    expect(find.byType(EmojiSheet), findsNothing);
    expect(find.text('❤️‍🔥'), findsOneWidget);
    await shot(tester, '47g-picked');
    await tap(tester, 'You');
    expect(data.quickEmojis, ['❤️', '👍', '😂', '😮', '👏', '❤️‍🔥']);
    await shot(tester, '47h-row');
    await tester.tapAt(const Offset(200, 700));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('More emojis'), findsNothing);

    // Mine can be changed, theirs can't.
    await tap(tester, 'Market');
    expect(find.text('Only Aina can change this.'), findsOneWidget);
    await shot(tester, '48-theirs');
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, 'Lunch');
    await type(tester, 0, 'Lunch 20');
    await tap(tester, 'Save');
    expect(data.personal.balance(data.wallets.single.id), 98000);
    await tap(tester, 'Undo');
    expect(data.personal.balance(data.wallets.single.id), 98200);

    // The wallet stays here, however it is said.
    final before = data.book.entries.length;
    for (final text in [
      'Dinner 30 Maybank',
      'Maybank tea 4',
      'Flowers 9 CIMB',
    ]) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
      await tap(tester, find.bySemanticsLabel('Send'));
    }
    await tap(tester, 'Fun');
    await tap(tester, find.bySemanticsLabel('Add with details'));
    await type(tester, 0, 'Supper maybank 6');
    await tap(tester, 'Send');
    expect(data.book.entries, hasLength(before + 4));
    expect(find.text('From Maybank · Shared'), findsWidgets);
    await settle(tester);
    await tester.runAsync(() => partner.family.sync());
    final sent = partner.family.book;
    expect(sent.entries, hasLength(before + 4));
    for (final item in sent.items) {
      expect(
        jsonEncode(item.toJson()).toLowerCase(),
        isNot(anyOf(contains('maybank'), contains('cimb'))),
      );
    }
    for (final e in data.book.entries.reversed.take(4).toList()) {
      data.removeEntry(e);
    }
    await settle(tester);

    // Offline, then back.
    mine.cut = true;
    await tap(tester, find.bySemanticsLabel('Add with details'));
    await type(tester, 0, 'Rice 30');
    await tap(tester, 'Groceries');
    await tap(tester, 'Send');
    expect(find.text('Not sent yet. It goes when you are online.'), findsOne);
    await shot(tester, '49-offline');
    mine.cut = false;
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(
      find.text('Not sent yet. It goes when you are online.'),
      findsNothing,
    );
    await tester.runAsync(() => partner.family.sync());
    expect(partner.family.book.entries, hasLength(3));

    // The partner adds a category while my budgets are open.
    await tap(tester, 'All categories');
    await tester.runAsync(() async {
      final id = partner.addBudget('Pets', sen: 20000).id;
      partner.shareBudget(partner.book.budget(id)!);
      await partner.family.saved;
      await partner.family.sync();
    });
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(data.family.book.budgets.last.name, 'Pets');
    expect(data.personal.budgets.any((b) => b.name == 'Pets'), isFalse);
    await tap(tester, 'Pets');
    await tester.runAsync(() async {
      partner.removeBudget(partner.book.budgets.last);
      await partner.family.saved;
      await partner.family.sync();
    });
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(data.family.book.budgets, hasLength(3));
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, find.byTooltip('Close'));

    // What is private has its place in the same talk.
    data.saveBudgets({'transport': 10000});
    await say('Petrol 10');
    expect(data.family.book.entries, hasLength(3));
    expect(find.text('Petrol'), findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await shot(tester, '50-one-chat');
    data.removeEntry(data.book.entries.reduce((a, b) => a.at > b.at ? a : b));
    await settle(tester);

    // Both are paid from the same wallet, so both count against it.
    Finder plan(String text) => find.textContaining(text, findRichText: true);
    await tap(tester, 'All categories');
    await tap(tester, 'Groceries');
    await tap(tester, find.byTooltip('Compare with your wallets'));
    expect(plan('RM 952 in your wallets'), findsOneWidget);
    expect(plan('RM 100 still to spend in private categories'), findsOneWidget);
    expect(
      plan('RM 1,272 still to spend in shared categories'),
      findsOneWidget,
    );
    expect(plan('RM 420 more than you have now'), findsOneWidget);
    expect(plan('Others in your family may pay part'), findsOneWidget);
    await shot(tester, '52-both-budgets');
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, 'Wallets');
    expect(find.text('RM 952'), findsOneWidget);
    await tap(tester, find.byTooltip('Hide amounts'));
    expect(find.textContaining('952'), findsNothing);
    await shot(tester, '51-hidden');
    await tap(tester, 'Maybank');
    await tap(tester, 'Save');
    expect(data.personal.balance(data.wallets.single.id), 95200);
    await tap(tester, find.byTooltip('Show amounts'));
    expect(find.text('RM 952'), findsOneWidget);

    // An answer leads to the right page.
    Future<void> ask(String question) async {
      await type(tester, 0, question);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await settle(tester);
    }

    await tap(tester, 'Chat');
    await ask('How do I set up a family?');
    expect(find.textContaining('already in one'), findsOneWidget);
    await shot(tester, '53-family-question');
    await tap(tester, 'Take me there');
    expect(find.text('Invite someone'), findsOneWidget);
    await tap(tester, 'Chat');
    await ask('How do I add a wallet?');
    await tap(tester, 'Take me there');
    expect(find.text('Move money'), findsNothing);
    expect(find.text('Add money in'), findsOneWidget);
    expect(partner.notes, isEmpty);

    // Taken out by the other owner.
    await tester.runAsync(() async {
      await partner.family.sync(people: true);
      await partner.family.remove(
        partner.family.places.firstWhere((p) => p.member == data.family.me),
      );
    });
    await tap(tester, 'Chat');
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(find.textContaining('no longer in the family'), findsOneWidget);
    expect(data.family.inside, isFalse);
    expect(data.personal.balance(data.wallets.single.id), 95200);
    // What I spent is mine still. What they spent is gone.
    await shot(tester, '54-taken-out');
    expect(data.book.entries.map((e) => e.label), ['Lunch', 'Rice']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('a new family is all set once its code is seen', (tester) async {
    HttpOverrides.global = null;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() async {
      data = await phone('Maybank');
      data
        ..set('tour', 'ready')
        ..set('space', 'family');
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data),
      ),
    );
    await settle(tester);
    expect(find.textContaining('all set'), findsNothing);
    await tap(tester, 'Start a family');
    await type(tester, 0, 'Hisyam');
    await tap(tester, 'Start');
    for (var i = 0; i < 10 && !data.family.inside; i++) {
      await settle(tester);
    }
    expect(find.text('Keep this code safe'), findsOneWidget);
    await tap(tester, 'I have written it down');
    expect(find.textContaining('Your family budget is ready'), findsOneWidget);
    await shot(tester, '46-family-all-set');
    // The walkthrough has its own pretend money, also from here.
    await tap(tester, 'Show me around');
    expect(find.text('Write what you spend'), findsOneWidget);
    await tap(tester, 'Skip');
    await tap(tester, 'Skip everything');
    expect(data.joining, isFalse);
    expect(data.family.inside, isTrue);
    expect(data.book.entries, isEmpty);
    await type(tester, 0, 'Groceries 50');
    await tap(tester, find.bySemanticsLabel('Send'));
    expect(find.text('Set a budget'), findsOneWidget);
    await tap(tester, 'Not now');
    expect(data.book.entries.single.sen, 5000);

    // Colours go with the phone. A shared category is deleted for everyone.
    for (final (key, code) in [
      ('mode', 'light'),
      ('chat1', '12204A'),
      ('chat2', 'FF9DBB'),
      ('back', 'E2F4F1'),
    ]) {
      data.set(key, code);
    }
    await settle(tester);
    Color page() => Theme.of(
      tester.element(find.byType(Scaffold).first),
    ).scaffoldBackgroundColor;
    expect(page(), const Color(0xFFE2F4F1));
    await shot(tester, '47-family-colours');
    data.shareBudget(data.book.budget('groceries')!, past: true);
    await settle(tester);
    expect(data.book.budgets, hasLength(6));
    await tap(tester, 'All categories');
    await tester.longPress(find.text('Groceries').last);
    await settle(tester);
    await shot(tester, '48-family-held');
    await tap(tester, find.bySemanticsLabel('Delete Groceries'));
    await shot(tester, '49-family-asks');
    await tap(tester, 'Delete');
    expect(data.book.budgets, hasLength(5));
    expect(data.family.book.goneBudgets.single.name, 'Groceries');
    expect(data.book.entries.single.sen, 5000);
    await shot(tester, '50-family-none');
    await tap(tester, find.byTooltip('Close'));
    [...data.book.budgets].forEach(data.removeBudget);
    await settle(tester);
    await type(tester, 0, 'Lunch 18');
    await tap(tester, find.bySemanticsLabel('Send'));
    await shot(tester, '51-personal-none');
    await tap(tester, '+ Eating out');
    expect(data.personal.budgets.single.id, 'eating');
    expect(data.family.book.budgets, isEmpty);
    await shot(tester, '52-personal-first');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('keep a backup, lose the phone, and get it back', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return call.method == 'Clipboard.getData' ? {'text': copied} : null;
      },
    );
    Future<void> show(Controller c) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: BudgetApp(key: ValueKey(c), data: c),
        ),
      );
      await settle(tester);
    }

    await tester.runAsync(() async => data = await phone('Bank'));
    data.saveBudgets({for (final b in data.book.budgets) b.id: 60000});
    final bank = data.wallets.first.id;
    for (final (name, budget, sen) in [
      ('Rent', 'bills', 50000),
      ('Petrol', 'transport', 6000),
      ('Lunch', 'eating', 1800),
      ('Market', 'groceries', 12800),
      ('Coffee', 'eating', 950),
    ]) {
      data.spend(sen: sen, name: name, budget: budget, wallet: bank);
    }
    await show(data);
    await shot(tester, 'b1-offer');
    await tap(tester, 'Yes, keep them safe');
    await shot(tester, 'b2-turn-on');
    await tap(tester, 'Turn on');
    expect(find.text('Keep this code safe'), findsOneWidget);
    await shot(tester, 'b3-code');
    // Closed without keeping the code: the chat asks again.
    await tap(tester, find.byTooltip('Close'));
    expect(find.text('One more step'), findsOneWidget);
    await shot(tester, 'b4-one-more-step');
    await tap(tester, 'Show my code');
    await tap(tester, 'Copy the code');
    expect(copied, startsWith('Budget Tracker backup code: '));
    expect(find.text('One more step'), findsNothing);
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tester.scrollUntilVisible(
      find.text('Erase everything'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await settle(tester);
    expect(find.text('On. Last copy: today, 2:00 PM'), findsOneWidget);
    await shot(tester, 'b5-settings');
    await tap(tester, 'Automatic backup');
    await shot(tester, 'b6-on');
    await tap(tester, find.byTooltip('Close'));

    await tester.runAsync(() async {
      partner = Controller(
        Store(NativeDatabase.memory()),
        clock: () => DateTime(2026, 12, 23, 14),
        config: config,
        client: Line(),
      );
      await partner.load();
    });
    await show(partner);
    await tap(tester, 'Restore a backup');
    await tap(tester, 'Paste');
    await shot(tester, 'b7-restore');
    await tap(tester, 'Find my records');
    expect(find.text('5 records'), findsOneWidget);
    await shot(tester, 'b8-found');
    await tap(tester, 'Bring everything back');
    expect(find.text('Welcome back. Your records are here'), findsOneWidget);
    await shot(tester, 'b9-back');
    expect(partner.personal.entries, hasLength(5));

    // Turned off again from Settings.
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tester.scrollUntilVisible(
      find.text('Automatic backup'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tap(tester, 'Automatic backup');
    await tap(tester, 'Turn off and delete the online copy');
    await tap(tester, 'Turn off and delete');
    expect(partner.backup.on, isFalse);
    await tester.pumpWidget(const SizedBox());
    data.dispose();
    partner.dispose();
    // The test's own web connections close after 15 seconds.
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('says when a newer version is needed or out', (tester) async {
    HttpOverrides.global = null;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const apk =
        'https://github.com/zulhisyamsofi/budget-tracker/releases/download/'
        'v99.0.0/budget-tracker-99.0.0.apk';
    final store = Store(NativeDatabase.memory());
    final opened = <Uri>[];
    var hour = 10;
    await tester.runAsync(() async {
      line = Line();
      data = Controller(
        store,
        clock: () => DateTime(2026, 12, 23, hour),
        config: config,
        client: line,
      );
      await data.load();
      data.setUpUsual([(name: 'Maybank', sen: 100000)]);
      await data.startFamily('Hisyam');
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(
          data: data,
          openLink: (link) async {
            opened.add(link);
            return true;
          },
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Download'), findsNothing, reason: 'no release yet');

    line.release = jsonEncode({
      'tag_name': 'v99.0.0',
      'assets': [
        {'state': 'uploaded', 'browser_download_url': apk},
      ],
    });
    hour += 2;
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(find.text('New version available'), findsOneWidget);
    await shot(tester, '60-new-version');
    await tap(tester, 'Download');
    expect(opened, [Uri.parse(apk)]);
    expect(find.textContaining('Open the downloaded file'), findsOneWidget);
    await tap(tester, find.byTooltip('Not now'));
    expect(find.text('Download'), findsNothing);

    // It comes back when this version is too old for the family.
    final service = Service(
      config,
      client: line,
      uid: data.family.places.single.uid,
      refresh: (await tester.runAsync(store.loadLink))!['refresh'] as String?,
      onSignIn: (_, _) async {},
    );
    await tester.runAsync(() => fromNewer(data.family, store, service));
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(find.textContaining('this version can’t show'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
    expect(find.byTooltip('Not now'), findsNothing);
    await tester.pump(const Duration(seconds: 7));
    await shot(tester, '61-behind');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });
}
