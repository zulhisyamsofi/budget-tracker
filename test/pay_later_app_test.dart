import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/backup_files.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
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

void main() {
  late Controller data;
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
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    // The jar's water never stops, so tests ask for no motion.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() async {
      data = Controller(
        Store(NativeDatabase.memory()),
        clock: clock ?? () => DateTime(2026, 12, 23, 14),
      );
      await data.load();
      if (started) {
        data.setUpUsual([
          (name: 'Bank', sen: 642000),
          (name: 'Cash', sen: 18000),
        ]);
      }
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data, files: BackupFiles()),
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

  Finder filled(String text) => find.byWidgetPredicate(
    (w) => w is TextField && w.controller?.text == text,
  );
  Wallet shopee() =>
      data.wallets.firstWhere((w) => w.name.startsWith('Shopee'));

  testWidgets('from adding it to paying it back', (tester) async {
    await open(tester);
    budgets();
    await tester.pumpAndSettle();
    await tap(tester, 'Wallets');
    await tap(tester, 'Add a wallet');
    // Its name says what it is.
    await type(tester, 0, 'Shopee PayLater');
    expect(find.text('How much do you owe on it now? (RM)'), findsOneWidget);
    await type(tester, 2, '500');
    await shot(tester, 'pl-1-add');
    await tap(tester, 'Add wallet');
    expect((shopee().later, shopee().limit), (true, 50000));
    await rest(tester);

    await tap(tester, 'Chat');
    await tester.enterText(
      find.byType(TextField),
      'Nasi ayam 50 shopeepaylater',
    );
    await tester.pumpAndSettle();
    await tap(tester, find.bySemanticsLabel('Send'));
    await rest(tester);
    expect(
      find.textContaining('You owe Shopee PayLater RM 50 now.'),
      findsOneWidget,
    );
    await shot(tester, 'pl-2-chat');

    await tap(tester, 'Wallets');
    expect(find.text('−50'), findsOneWidget);
    expect(find.text('Pay later, RM 450 left to use'), findsOneWidget);
    expect(
      find.text('in all your wallets, without the RM 50 you owe'),
      findsOneWidget,
    );
    await shot(tester, 'pl-3-wallets');

    await tap(tester, 'Owed');
    expect(find.text('You owe Shopee PayLater'), findsOneWidget);
    expect(find.text('RM 50'), findsOneWidget);
    await shot(tester, 'pl-4-owed');
    await tap(tester, 'Pay bill');
    // Not paid with itself.
    expect(
      find.descendant(
        of: find.byType(SheetFrame),
        matching: find.text('Shopee PayLater'),
      ),
      findsNothing,
    );
    await shot(tester, 'pl-5-pay');
    await tap(tester, 'Bill paid');
    expect(data.personal.owedLater, 0);
    expect(data.personal.allWallets, 655000);
    expect(data.personal.spent('eating', '2026-12'), 5000);
    await rest(tester);
    expect(find.text('All settled. Nobody owes anybody.'), findsOneWidget);
    await tap(tester, 'Chat');
    expect(find.text('You paid Shopee PayLater back RM 50'), findsOneWidget);
    await shot(tester, 'pl-6-paid');
  });

  testWidgets('a bill for less, then for more', (tester) async {
    await open(tester);
    budgets();
    data.saveWallet('Shopee PayLater', later: true, limit: 50000);
    data.say('Nasi ayam 50 shopee paylater');
    data.say('Nasi lemak 12 shopee paylater');
    data.say('Nasi goreng 18 shopee paylater');
    await tester.pumpAndSettle();
    await tap(tester, 'Owed');
    await shot(tester, 'bill-1-owed');
    await tap(tester, 'Pay bill');
    expect(filled('80'), findsOneWidget);
    await type(tester, 0, '62');
    expect(
      find.text('You will still owe RM 18, for the next bill.'),
      findsOneWidget,
    );
    await shot(tester, 'bill-2-less');
    await tap(tester, 'Cash');
    await tap(tester, 'Bill paid');
    expect(data.personal.owedLater, 1800);
    await rest(tester);
    await tap(tester, 'Pay bill');
    await type(tester, 0, '25');
    await shot(tester, 'bill-3-more');
    await tap(tester, 'Fun');
    // From the same wallet as the last time.
    await tap(tester, 'Bill paid');
    expect(data.personal.owedLater, 0);
    expect(data.personal.spent('fun', '2026-12'), 700);
    expect(data.personal.balance(data.wallets[1].id), 18000 - 6200 - 2500);
    await rest(tester);
  });

  testWidgets('a wallet set up before, with its limit as money', (
    tester,
  ) async {
    await open(tester);
    budgets();
    data.saveWallet('Shopee Paylater', opening: 50000);
    data.say('Nasi ayam 50 shopee paylater');
    await tester.pumpAndSettle();
    await tap(tester, 'Wallets');
    // Putting it at 0 sets what is in it now. The spend is already in there.
    data.saveWallet(shopee().name, opening: 5000, edit: shopee(), fix: true);
    await tester.pumpAndSettle();
    expect(data.personal.balance(shopee().id), 0);
    final spend = data.personal.entries.single;
    void payFrom(String wallet) => data.spend(
      sen: 5000,
      name: spend.label,
      budget: spend.budget!,
      wallet: wallet,
      edit: spend,
    );
    payFrom(data.wallets.first.id);
    expect(data.personal.balance(shopee().id), 5000);
    payFrom(shopee().id);
    expect(data.personal.balance(shopee().id), 0);
    await tester.pumpAndSettle();
    await shot(tester, 'pl-7-old');
    await tap(tester, 'Is this pay later? Tap to set it up.');
    // Both are worked out from what was there.
    expect(filled('50'), findsOneWidget);
    expect(filled('500'), findsOneWidget);
    await shot(tester, 'pl-8-switch');
    await tap(tester, 'Save');
    expect(data.personal.owedLater, 5000);
    expect(find.text('Pay later, RM 450 left to use'), findsOneWidget);
    await rest(tester);
  });

  testWidgets('a name can sound like pay later without being it', (
    tester,
  ) async {
    await open(tester);
    data.saveWallet('Paylater savings', opening: 50000);
    await tester.pumpAndSettle();
    await tap(tester, 'Wallets');
    await tap(tester, 'Paylater savings');
    await tap(tester, 'My money');
    expect(filled('500'), findsOneWidget);
    await tap(tester, 'Save');
    await rest(tester);
    expect(find.text('Is this pay later? Tap to set it up.'), findsNothing);
    expect(data.personal.balance(data.wallets.last.id), 50000);
  });

  testWidgets('saving a wallet that is below zero leaves it there', (
    tester,
  ) async {
    await open(tester);
    data.saveWallet('Tabung', opening: -5000);
    await tester.pumpAndSettle();
    await tap(tester, 'Wallets');
    await tap(tester, 'Tabung');
    await type(tester, 0, 'Tabung lama');
    await tap(tester, 'Save');
    expect(data.wallets.last.name, 'Tabung lama');
    expect(data.personal.balance(data.wallets.last.id), -5000);
    await rest(tester);
  });

  testWidgets('money moves only from own wallets', (tester) async {
    await open(tester);
    data.saveWallet('Atome', later: true, opening: -5000);
    data.removeWallet(data.wallets[1]);
    await tester.pumpAndSettle();
    await tap(tester, 'Wallets');
    await tap(tester, 'Move money');
    await type(tester, 0, '20');
    await tap(tester, 'Move it');
    final move = data.personal.entries.single;
    expect(
      (move.wallet, move.to),
      (data.wallets.first.id, data.wallets.last.id),
    );
    await rest(tester);
  });

  testWidgets('a bill and a limit are not lost by mistake', (tester) async {
    await open(tester);
    budgets();
    data.saveWallet('Shopee PayLater', later: true, limit: 50000);
    data.say('Nasi ayam 50 shopee paylater');
    await tester.pumpAndSettle();
    final asks = find.text('Discard your changes?');
    await tap(tester, 'Owed');
    await tap(tester, 'Pay bill');
    await tap(tester, find.byTooltip('Close'));
    expect(asks, findsNothing);
    await tap(tester, 'Pay bill');
    await type(tester, 0, '45');
    await tap(tester, find.byTooltip('Close'));
    expect(asks, findsOneWidget);
    await tap(tester, 'Keep editing');
    expect(find.text('45'), findsOneWidget);
    await tap(tester, 'Bill paid');
    expect(asks, findsNothing);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    await tap(tester, 'Wallets');
    await tap(tester, 'Shopee PayLater');
    await type(tester, 2, '600');
    await tap(tester, find.byTooltip('Close'));
    expect(asks, findsOneWidget);
    await tap(tester, 'Discard');
    expect(find.byType(SheetFrame), findsNothing);
    expect(data.wallets.last.limit, 50000);
  });

  for (final (width, text) in [(390.0, 1.0), (360.0, 1.6)]) {
    testWidgets('in Malay it fits $width wide, text $text', (tester) async {
      await open(tester, size: Size(width, 780), text: text);
      budgets();
      data.set('language', 'ms');
      data.saveWallet('Shopee PayLater', later: true, limit: 50000);
      data.saveWallet('Kad kredit', opening: 20000);
      data.say('Nasi ayam 50 shopee paylater');
      data.say('Bayar shopee paylater 20 dari bank');
      await tester.pumpAndSettle();
      await shot(tester, 'pl-ms-$text-chat');
      for (final tab in ['Dompet', 'Hutang']) {
        await tap(tester, tab);
        await shot(tester, 'pl-ms-$text-$tab');
      }
      await tap(tester, 'Bayar bil');
      await type(tester, 0, '45');
      await shot(tester, 'pl-ms-$text-zbill');
      await tap(tester, find.byTooltip('Tutup'));
      await tap(tester, find.widgetWithText(BigButton, 'Buang'));
      await tap(tester, 'Dompet');
      await tap(tester, 'Shopee PayLater');
      await shot(tester, 'pl-ms-$text-sheet');
      await tap(tester, find.byTooltip('Tutup'));
      data.set('hide', '1');
      await tester.pumpAndSettle();
      expect(find.textContaining('RM 470'), findsNothing);
    });
  }
}
