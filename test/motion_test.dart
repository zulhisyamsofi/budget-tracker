import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/backup_files.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/move_motion.dart';
import 'package:budget_tracker/ui/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Set FILM to a folder to save the moves as pictures, 25 a second.
final film = Platform.environment['FILM'];

void main() {
  late Controller data;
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

  Future<void> open(WidgetTester tester, {String layout = 'chat'}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      data = Controller(
        Store(NativeDatabase.memory()),
        clock: () => DateTime(2026, 12, 23, 14),
      );
      await data.load();
      data
        ..setUpUsual([(name: 'Bank', sen: 642000), (name: 'Cash', sen: 18000)])
        ..set('layout', layout)
        ..set('mode', 'light')
        ..saveBudgets(const {
          'groceries': 90000,
          'eating': 50000,
          'transport': 40000,
          'fun': 35000,
        })
        ..spend(
          sen: 6400,
          name: 'Groceries',
          budget: 'groceries',
          wallet: data.wallets.first.id,
          day: '2026-12-17',
        );
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data, files: BackupFiles()),
      ),
    );
    await tester.pumpAndSettle();
  }

  final frames = <String, int>{};
  Future<void> run(WidgetTester tester, String scene, int milliseconds) async {
    for (var t = 0; t < milliseconds; t += 40) {
      await tester.pump(const Duration(milliseconds: 40));
      if (film == null) continue;
      final n = frames[scene] = (frames[scene] ?? -1) + 1;
      await tester.runAsync(() async {
        final box =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final png = await (await box.toImage()).toByteData(
          format: ui.ImageByteFormat.png,
        );
        Directory('$film/$scene').createSync(recursive: true);
        File(
          '$film/$scene/${'$n'.padLeft(4, '0')}.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  }

  testWidgets('pages push each other out, and the mark slides', (tester) async {
    await open(tester);
    await run(tester, 'tabs', 200);
    await tester.tap(find.text('Wallets'));
    await tester.pump();
    await run(tester, 'tabs', 80);
    final total = find.text('in all your wallets');
    expect(total, findsOneWidget);
    expect(find.byType(RawImage), findsOneWidget, reason: 'the page before');
    expect(tester.getTopLeft(total).dx, greaterThan(60));
    await run(tester, 'tabs', 600);
    expect(find.byType(RawImage), findsNothing);
    expect(tester.getTopLeft(total).dx, lessThan(30));
    await tester.tap(find.text('Savings'));
    await run(tester, 'tabs', 700);
    await tester.tap(find.text('Chat'));
    await tester.pump();
    await run(tester, 'tabs', 80);
    expect(
      tester.getTopLeft(find.text('Groceries').first).dx,
      lessThan(100),
      reason: 'going back comes from the left',
    );
    await run(tester, 'tabs', 700);
    // Quicker than the pages can move.
    for (final t in ['Owed', 'Savings', 'Wallets', 'Chat', 'Owed']) {
      await tester.tap(find.text(t));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle();
    expect(find.text('Who owes who'), findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
  });

  testWidgets('a button gives way, and the message springs up', (tester) async {
    await open(tester);
    await tester.tap(find.text('Wallets'));
    await tester.pumpAndSettle();
    final button = find.descendant(
      of: find.widgetWithText(BigButton, 'Add money in'),
      matching: find.byType(InkWell),
    );
    final wide = tester.getRect(button).width;
    final finger = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 150));
    await run(tester, 'press', 120);
    expect(tester.getRect(button).width, lessThan(wide - 8));
    await finger.up();
    await run(tester, 'press', 500);
    await tester.enterText(find.byType(TextField), '200');
    await run(tester, 'press', 200);
    await tester.tap(find.text('Add money'));
    await tester.pump();
    await run(tester, 'press', 80);
    final notice = find.textContaining('added to Bank');
    final low = tester.getTopLeft(notice).dy;
    await run(tester, 'press', 1900);
    expect(tester.getTopLeft(notice).dy, lessThan(low - 20));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
  });

  testWidgets('used up blocks fall and the ring fills', (tester) async {
    await open(tester, layout: 'grid');
    await run(tester, 'grid', 200);
    await tester.tap(find.bySemanticsLabel('Add to Eating out'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Birthday dinner 190');
    await run(tester, 'grid', 200);
    await tester.tap(find.byType(BigButton).last);
    await tester.pump();
    await run(tester, 'grid', 2400);
    expect(find.text('RM 310'), findsOneWidget);
    expect(find.textContaining('12%'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await run(tester, 'grid', 1600);
    expect(find.text('RM 500'), findsOneWidget);
    expect(find.textContaining('3%'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('coins leave the jar, and a full one is celebrated', (
    tester,
  ) async {
    await open(tester);
    await tester.runAsync(() async {
      data.saveJar('Langkawi trip', 300000);
      data.pour(data.book.jars.single, 200000, data.wallets.first.id);
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Savings'));
    await run(tester, 'jar', 700);
    await tester.tap(find.text('Take money out'));
    await run(tester, 'jar', 500);
    await tester.enterText(find.byType(TextField), '800');
    await run(tester, 'jar', 200);
    await tester.tap(find.text('Take out'));
    await tester.pump();
    await run(tester, 'jar', 200);
    expect(find.text('RM 1,200'), findsNothing);
    await run(tester, 'jar', 2000);
    expect(find.text('RM 1,200'), findsOneWidget);

    await tester.tap(find.text('Pour money in'));
    await run(tester, 'win', 500);
    await tester.enterText(find.byType(TextField), '1800');
    await run(tester, 'win', 80);
    await tester.tap(find.text('Pour'));
    await tester.pump();
    await run(tester, 'win', 1200);
    expect(find.text('You filled the jar'), findsNothing);
    await run(tester, 'win', 4200);
    expect(find.text('You filled the jar'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Empty the jar'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a paid debt is stamped and leaves', (tester) async {
    await open(tester);
    final wallet = data.wallets.first.id;
    await tester.runAsync(() async {
      data
        ..addDebt(person: 'Farid', sen: 5000, owedToMe: true, wallet: wallet)
        ..addDebt(person: 'Mei', sen: 3000, owedToMe: false, wallet: wallet)
        ..addDebt(person: 'Dan', sen: 12000, owedToMe: true, wallet: wallet);
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Owed'));
    await run(tester, 'debt', 700);
    Future<void> pay() async {
      await tester.tap(find.text('Debt paid').first);
      await run(tester, 'debt', 500);
      await tester.tap(find.text('Debt paid').last);
      await tester.pump();
    }

    await pay();
    await run(tester, 'debt', 800);
    expect(find.text('Settled'), findsOneWidget);
    expect(find.text('Farid'), findsOneWidget);
    await run(tester, 'debt', 1600);
    expect(find.text('Settled'), findsNothing);
    expect(find.text('Farid'), findsNothing);
    // Undone while it is on its way out.
    await pay();
    await run(tester, 'debt', 800);
    expect(find.text('You owe Mei'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Settled'), findsNothing);
    expect(find.text('You owe Mei'), findsOneWidget);
    // Part of it: the card stays.
    await tester.tap(find.text('Debt paid').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '20');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Debt paid').last);
    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('new colours spread over the old ones', (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await run(tester, 'theme', 200);
    for (final pick in ['Navy and pink', 'Dark']) {
      await tester.tap(find.text(pick));
      await tester.pump();
      await run(tester, 'theme', 200);
      expect(find.byType(RawImage), findsOneWidget);
      await run(tester, 'theme', 900);
      expect(find.byType(RawImage), findsNothing);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('coins carry moved money from wallet to wallet', (tester) async {
    await open(tester);
    await tester.tap(find.text('Wallets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move money'));
    await run(tester, 'move', 500);
    await tester.enterText(find.byType(TextField), '200');
    await run(tester, 'move', 200);
    await tester.tap(find.text('Move it'));
    await tester.pump();
    await run(tester, 'move', 200);
    expect(find.text('6,356'), findsOneWidget, reason: 'not gone yet');
    await run(tester, 'move', 480);
    expect(find.text('6,356'), findsNothing);
    expect(find.text('180'), findsOneWidget, reason: 'nothing landed yet');
    await run(tester, 'move', 1600);
    expect(find.text('6,156'), findsOneWidget);
    expect(find.text('380'), findsOneWidget);
    expect(find.text('RM 6,536'), findsOneWidget, reason: 'the same in all');
    // And back, with money coming in while the coins are on their way.
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await run(tester, 'move', 600);
    expect(find.text('6,356'), findsNothing);
    data.income(1000, data.wallets.last.id);
    await tester.pumpAndSettle();
    expect(find.text('6,356'), findsOneWidget);
    expect(find.text('190'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('coins hop in the chat before it answers a move', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'Withdrew 200');
    await run(tester, 'chat', 300);
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pump();
    await run(tester, 'chat', 1200);
    expect(find.byType(CoinHop), findsOneWidget);
    expect(find.textContaining('Cash now has'), findsNothing);
    await run(tester, 'chat', 2000);
    expect(find.byType(CoinHop), findsNothing);
    expect(find.textContaining('Cash now has RM 380'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('moved money shows at once with less motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester);
    await tester.tap(find.text('Wallets'));
    await tester.pumpAndSettle();
    final [bank, cash] = data.wallets;
    data.move(20000, from: bank.id, to: cash.id);
    await tester.pump();
    expect(find.text('6,156'), findsOneWidget);
    expect(find.text('380'), findsOneWidget);
    data.set('hide', '1');
    await tester.pump();
    expect(find.text('380'), findsNothing);
  });
}
