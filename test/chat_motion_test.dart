import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/backup_files.dart';
import 'package:budget_tracker/ui/chat_motion.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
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
  final typing = find.byKey(const ValueKey('typing'));
  final flight = find.byType(Flight);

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

  Future<void> open(WidgetTester tester, {bool still = false}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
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
      data
        ..setUpUsual([(name: 'Bank', sen: 642000), (name: 'Cash', sen: 18000)])
        ..saveBudgets(const {'groceries': 90000, 'eating': 50000, 'fun': 35000})
        // No question or tip of the app, for this day.
        ..set('ideaDay', data.today)
        ..say('Groceries 64')
        ..say('Breakfast 9')
        ..say('Coffee 12');
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data, files: BackupFiles()),
      ),
    );
    await tester.pumpAndSettle();
  }

  var frame = 0;
  Future<void> run(WidgetTester tester, int milliseconds) async {
    for (var t = 0; t < milliseconds; t += 40) {
      await tester.pump(const Duration(milliseconds: 40));
      if (film == null) continue;
      await tester.runAsync(() async {
        final box =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final png = await (await box.toImage()).toByteData(
          format: ui.ImageByteFormat.png,
        );
        final name = '${frame++}'.padLeft(4, '0');
        File('$film/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await run(tester, 400);
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pump();
  }

  testWidgets('a sent message flies to its place, then the reply is typed', (
    tester,
  ) async {
    await open(tester);
    expect(flight, findsNothing);
    expect(typing, findsNothing, reason: 'old messages stay as they are');

    final older = find.text('Coffee');
    final before = tester.getTopLeft(older).dy;
    await send(tester, 'Lunch 18');
    expect(flight, findsOneWidget);
    expect(find.textContaining('RM 461'), findsNothing);
    expect(
      tester.getTopLeft(older).dy,
      moreOrLessEquals(before, epsilon: 1),
      reason: 'the older ones do not jump',
    );
    await run(tester, 560);
    expect(typing, findsNothing);
    await run(tester, 200);
    expect(flight, findsNothing);
    expect(typing, findsOneWidget);
    await run(tester, 200);
    expect(tester.getTopLeft(older).dy, lessThan(before - 50));
    await run(tester, 1400);
    expect(typing, findsNothing);
    expect(find.textContaining('RM 461'), findsOneWidget);

    await tester.tap(find.text('Wallets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat'));
    await tester.pump();
    expect(typing, findsNothing, reason: 'it only happens once');
    expect(find.textContaining('RM 461'), findsOneWidget);
  });

  testWidgets('a question and its answer move the same way', (tester) async {
    await open(tester);
    await send(tester, 'Xylophone 40');
    expect(flight, findsOneWidget);
    expect(find.textContaining('Which category'), findsNothing);
    await run(tester, 1600);
    expect(find.textContaining('Which category'), findsOneWidget);

    final message = find.text('Xylophone');
    final before = tester.getTopLeft(message).dy;
    await tester.tap(find.text('Fun').last);
    await tester.pump();
    expect(flight, findsNothing);
    expect(
      tester.getTopLeft(message).dy,
      moreOrLessEquals(before, epsilon: 1),
      reason: 'the message stays where it was',
    );
    await run(tester, 1600);
    expect(find.textContaining('RM 310'), findsOneWidget);

    // A price that was missing joins the message above it.
    await send(tester, 'Lunch');
    await run(tester, 1600);
    expect(find.textContaining('How much was it'), findsOneWidget);
    await send(tester, '25');
    expect(flight, findsOneWidget);
    await run(tester, 2000);
    expect(flight, findsNothing);
    expect(find.textContaining('RM 454'), findsOneWidget);
  });

  testWidgets('two at once, several in one, another day, and cancel', (
    tester,
  ) async {
    await open(tester);
    await send(tester, 'Lunch 18');
    await tester.enterText(find.byType(TextField), 'Tea 5');
    await run(tester, 40);
    await tester.tap(find.bySemanticsLabel('Send'));
    await run(tester, 2000);
    expect(find.textContaining('RM 456'), findsOneWidget);

    await send(tester, 'Dinner 20, groceries 30');
    await run(tester, 2800);
    expect(find.textContaining('RM 436'), findsOneWidget);
    expect(find.textContaining('RM 806'), findsOneWidget);

    await send(tester, 'Supper 10 yesterday');
    await run(tester, 2000);
    expect(find.text('Added to another day'), findsOneWidget);

    await send(tester, 'Xylophone 40');
    await run(tester, 1600);
    await send(tester, 'cancel');
    await run(tester, 2000);
    expect(flight, findsNothing);
    expect(find.text('Xylophone'), findsNothing);
    expect(find.textContaining('dropped “Xylophone 40”'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('a moved spend gets a new reply, typed again', (tester) async {
    await open(tester);
    await send(tester, 'Ayam 50');
    await run(tester, 2400);
    await send(tester, 'wrong category');
    await run(tester, 2400);
    await tester.tap(find.text('Eating out'));
    await run(tester, 800);
    expect(typing, findsOneWidget);
    await run(tester, 1000);
    expect(find.textContaining('RM 429'), findsOneWidget);

    await send(tester, 'should be fun');
    await run(tester, 2400);
    expect(flight, findsNothing);
    expect(find.text('should be fun'), findsNothing);
    expect(find.textContaining('RM 300'), findsOneWidget);
    await send(tester, 'wrong category');
    expect(flight, findsOneWidget);
    await run(tester, 2400);
    expect(find.text('wrong category'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  final pencil = find.byKey(const ValueKey('pencil'));
  double shows(WidgetTester tester) => tester
      .widget<Opacity>(
        find.ancestor(of: pencil, matching: find.byType(Opacity)).first,
      )
      .opacity;

  testWidgets('a pencil next to a sent message fades away in five seconds', (
    tester,
  ) async {
    await open(tester);
    expect(pencil, findsNothing, reason: 'not next to old messages');
    await send(tester, 'Salary 5000 bank');
    await run(tester, 640);
    expect(shows(tester), moreOrLessEquals(1, epsilon: 0.02));
    expect(
      tester.getRect(pencil).right,
      lessThan(tester.getRect(find.text('Salary')).left),
    );
    await run(tester, 1000);
    expect(shows(tester), moreOrLessEquals(0.8, epsilon: 0.03));
    final at = tester.getRect(find.text('Salary'));
    await run(tester, 2000);
    expect(shows(tester), moreOrLessEquals(0.4, epsilon: 0.03));
    await run(tester, 1800);
    expect(shows(tester), moreOrLessEquals(0.04, epsilon: 0.03));
    await run(tester, 280);
    expect(pencil, findsNothing);
    final then = tester.getRect(find.text('Salary'));
    expect(then.left, at.left, reason: 'the message stays where it was');
    expect(then.width, at.width);

    await tester.tap(find.text('Wallets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat'));
    await tester.pump();
    expect(pencil, findsNothing, reason: 'it only shows once');
  });

  testWidgets('a spend has Edit under its reply, and no pencil', (
    tester,
  ) async {
    await open(tester);
    await send(tester, 'Lunch 18');
    await run(tester, 2400);
    expect(pencil, findsNothing);
    await tester.tap(find.text('Edit'));
    await run(tester, 1200);
    expect(find.text('Paid from'), findsOneWidget);
    await tester.tap(find.text('Cash').last);
    await run(tester, 200);
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('From Cash'), findsOneWidget);
    expect(pencil, findsNothing);

    // Neither with another category, nor after Undo.
    data.spend(
      sen: 1800,
      name: 'Lunch',
      budget: 'fun',
      wallet: data.wallets.first.id,
      day: data.today,
      edit: data.book.entries.last,
    );
    await run(tester, 1600);
    expect(pencil, findsNothing);
    final undo = data.removeEntry(data.book.entries.last);
    await tester.pumpAndSettle();
    undo();
    await run(tester, 200);
    await tester.pumpAndSettle();
    expect(find.text('Lunch'), findsOneWidget);
  });

  testWidgets('each new message has its own pencil, money in as well', (
    tester,
  ) async {
    await open(tester);
    await send(tester, 'Dinner 20, groceries 30');
    await run(tester, 1500);
    // The link is only under the last one.
    expect(pencil, findsOneWidget);
    await tester.pumpAndSettle();
    expect(pencil, findsNothing);
    await send(tester, 'Salary 5000 bank');
    await run(tester, 800);
    expect(pencil, findsOneWidget);
    await tester.pumpAndSettle();

    // Once the question is answered.
    await send(tester, 'Xylophone 40');
    await run(tester, 1600);
    expect(pencil, findsNothing);
    await tester.tap(find.text('Fun').last);
    await run(tester, 2400);
    expect(pencil, findsNothing);
    expect(find.text('Edit'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('the pencil keeps its five seconds without motion', (
    tester,
  ) async {
    await open(tester, still: true);
    await send(tester, 'Salary 5000 bank');
    await run(tester, 2500);
    expect(shows(tester), moreOrLessEquals(0.5, epsilon: 0.05));
    await run(tester, 2600);
    expect(pencil, findsNothing);
  });

  testWidgets('nothing moves for someone who asked for less motion', (
    tester,
  ) async {
    await open(tester, still: true);
    await tester.enterText(find.byType(TextField), 'Lunch 18');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pump();
    expect(flight, findsNothing);
    expect(typing, findsNothing);
    expect(find.textContaining('RM 461'), findsOneWidget);
  });
}
