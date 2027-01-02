import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/bills.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/recap.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/backup_files.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Set SHOTS to a folder to save pictures, and FILM to save the recap's moves,
/// 25 a second.
final shots = Platform.environment['SHOTS'];
final film = Platform.environment['FILM'];

void main() {
  late Controller data;
  late DateTime now;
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

  void spend(String day, String name, String budget, int sen, {int from = 0}) =>
      data.spend(
        sen: sen,
        name: name,
        budget: budget,
        wallet: data.wallets[from].id,
        day: day,
      );

  /// A December with one budget over, seen from [at].
  Future<void> december(DateTime at) async {
    now = DateTime(2026, 12, 1, 9);
    data = Controller(Store(NativeDatabase.memory()), clock: () => now);
    addTearDown(data.dispose);
    await data.load();
    data
      ..setUpUsual([(name: 'Bank', sen: 642000), (name: 'Cash', sen: 18000)])
      ..set('mode', 'light')
      ..saveBudgets(const {
        'groceries': 90000,
        'eating': 50000,
        'transport': 40000,
        'bills': 153000,
        'fun': 35000,
        'health': 20000,
      });
    spend('2026-12-01', 'Rent', 'bills', 110000);
    spend('2026-12-03', 'Claude', 'bills', 9000, from: 1);
    spend('2026-12-05', 'Electricity', 'bills', 9600);
    spend('2026-12-20', 'Internet', 'bills', 13900);
    spend('2026-12-12', 'Market', 'groceries', 64250);
    spend('2026-12-15', 'Petrol', 'transport', 31000);
    spend('2026-12-24', 'Cinema', 'fun', 38200);
    spend('2026-12-28', 'Pharmacy', 'health', 3850);
    spend('2026-12-30', 'Dinner', 'eating', 41200);
    now = at;
  }

  test('a recap adds up the month and keeps its plan', () async {
    await december(DateTime(2026, 12, 31));
    expect(data.recap('2026-12'), isNull, reason: 'it still runs');
    now = DateTime(2027, 1, 1);
    data.keepPlan();
    final recap = data.newRecap!;
    expect(recap.spent, 321000);
    expect(recap.plan, 388000);
    expect((recap.kept, recap.budgets.length), (5, 6));
    expect(recap.most!.budget.id, 'groceries', reason: 'bills do not count');
    expect(data.recap('2026-11'), isNull, reason: 'nothing was spent');

    // January's budgets do not rewrite December. A late record does count.
    data.saveBudgets(const {'groceries': 10000});
    expect(data.recap('2026-12')!.plan, 388000);
    spend('2026-12-31', 'Party', 'fun', 5000);
    expect(data.recap('2026-12')!.spent, 326000);

    data.sawRecap(recap);
    expect(data.newRecap, isNull);
    expect(data.recap('2026-12'), isNotNull, reason: 'it stays in the talk');
    now = DateTime(2027, 2, 9);
    expect(data.recap('2026-12')!.plan, 388000);
  });

  test('a month without budgets is not measured against later ones', () async {
    now = DateTime(2026, 12, 30);
    data = Controller(Store(NativeDatabase.memory()), clock: () => now);
    addTearDown(data.dispose);
    await data.load();
    data.setUpUsual([(name: 'Bank', sen: 0)]);
    spend('2026-12-30', 'Lunch', 'eating', 1800);
    now = DateTime(2027, 1, 1);
    data
      ..keepPlan()
      ..saveBudgets(const {'eating': 50000});
    expect(data.recap('2026-12')!.plan, 0);
    expect(data.recap('2026-12')!.budgets, isEmpty);
  });

  test('bills are due near last month’s day, until paid or put away', () async {
    List<String> due() => [for (final b in data.billsToPay) b.bill.name];
    await december(DateTime(2026, 12, 31));
    expect(due(), isEmpty, reason: 'the first month has no usual bills');
    now = DateTime(2027, 1, 1);
    expect(due(), ['Rent', 'Claude']);
    now = DateTime(2027, 1, 2);
    expect(due(), ['Rent', 'Claude', 'Electricity']);

    final claude = data.book.bills.firstWhere((b) => b.name == 'Claude');
    final undo = data.payBill(claude);
    expect(due(), ['Rent', 'Electricity']);
    final paid = data.book.entries.last;
    expect((paid.sen, paid.day), (9000, '2027-01-02'));
    expect(paid.wallet, data.wallets[1].id, reason: 'from where it was paid');
    undo();
    expect(due(), ['Rent', 'Claude', 'Electricity']);

    final back = data.putBillsAway();
    expect(due(), isEmpty);
    now = DateTime(2027, 1, 17);
    expect(due(), ['Internet'], reason: 'it was not on show yet');
    back();
    expect(due(), hasLength(4));
    data.putBillsAway();
    // Not paid in January, so it is not a monthly bill any more.
    now = DateTime(2027, 2, 28);
    expect(due(), isEmpty);
  });

  test('a bill paid on the 31st shows in a short month', () async {
    await december(DateTime(2027, 1, 31));
    spend('2027-01-31', 'Water', 'bills', 2000);
    now = DateTime(2027, 2, 24);
    expect(data.billsToPay, isEmpty);
    now = DateTime(2027, 2, 25);
    expect(data.billsToPay.single.bill.name, 'Water');
  });

  Future<void> open(
    WidgetTester tester,
    DateTime at, {
    bool still = true,
    Size size = const Size(390, 844),
    double text = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() => december(at));
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data, files: const BackupFiles()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String? folder, String name) async {
    if (folder == null) return;
    await tester.runAsync(() async {
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: folder == shots ? 2 : 1);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$folder/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> rest(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  }

  testWidgets('the chat closes the month and asks about bills', (tester) async {
    await open(tester, DateTime(2027, 1, 1, 9));
    expect(find.textContaining('December is wrapped up'), findsOneWidget);
    await shot(tester, shots, '1-chat');
    await tester.tap(find.text('See your December'));
    await tester.pumpAndSettle();
    expect(find.text('You kept to 5 of 6 budgets'), findsOneWidget);
    expect(find.text('RM 32 over'), findsOneWidget);
    await shot(tester, shots, '2-recap');
    await tester.tap(find.text('Start January'));
    await tester.pumpAndSettle();
    expect(find.textContaining('December is wrapped up'), findsOneWidget);

    await tester.tap(find.text('Claude 90'));
    await tester.pumpAndSettle();
    expect(find.text('Claude 90'), findsNothing);
    expect(find.text('Rent 1,100'), findsOneWidget);
    await shot(tester, shots, '3-paid');
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Claude 90'), findsOneWidget);

    // A new price is typed like any other spend.
    await tester.enterText(find.byType(TextField), 'Claude 95');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(data.billsToPay.map((b) => b.bill.name), ['Rent']);
    await tester.tap(find.text('Not this month'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Still to pay'), findsNothing);
    await rest(tester);
  });

  testWidgets('the grid shows one card at a time', (tester) async {
    await open(tester, DateTime(2027, 1, 2, 9));
    data.set('layout', 'grid');
    await tester.pumpAndSettle();
    expect(find.textContaining('still to pay'), findsNothing);
    await shot(tester, shots, '4-grid-recap');
    await tester.tap(find.text('December is wrapped up!'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start January'));
    await tester.pumpAndSettle();
    expect(find.text('3 bills still to pay'), findsOneWidget);
    await shot(tester, shots, '5-grid-bills');
    await tester.tap(find.text('3 bills still to pay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Claude'));
    await tester.pumpAndSettle();
    await shot(tester, shots, '6-sheet');
    await tester.tap(find.text('Rent'));
    await tester.tap(find.text('Electricity'));
    await tester.pumpAndSettle();
    expect(find.text('All paid'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await rest(tester);
    expect(find.textContaining('still to pay'), findsNothing);
  });

  for (final (size, text) in [
    (const Size(320, 568), 1.0),
    (const Size(360, 640), 1.6),
    (const Size(844, 390), 1.0),
  ]) {
    testWidgets('it fits ${size.width.toInt()} wide, text $text', (
      tester,
    ) async {
      await open(tester, DateTime(2027, 1, 2, 9), size: size, text: text);
      await shot(tester, shots, '9-${size.width.toInt()}-chat');
      Future<void> showDecember() async {
        await tester.scrollUntilVisible(
          find.text('See your December'),
          100,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('talk')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(find.text('See your December'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('See your December'));
        await tester.pumpAndSettle();
      }

      await showDecember();
      await shot(tester, shots, '9-${size.width.toInt()}-recap');
      await tester.tap(find.text('Start January'));
      data.set('layout', 'grid');
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 bills still to pay'));
      await tester.pumpAndSettle();
      await shot(tester, shots, '9-${size.width.toInt()}-sheet');
    });
  }

  testWidgets('the recap plays', (tester) async {
    await open(tester, DateTime(2027, 1, 1, 9), still: false);
    await tester.tap(find.text('See your December'));
    for (var i = 0; i < 125; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      await shot(tester, film, 'f${'$i'.padLeft(3, '0')}');
    }
    await tester.pumpAndSettle();
    expect(find.text('RM 3,210'), findsOneWidget);
  });
}
