import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/money_replies.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/replies.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/hello.dart';
import 'package:budget_tracker/ui/home.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Set FILM to a folder to save the first screen as pictures, 25 a second.
final film = Platform.environment['FILM'];

/// The talk on the first screen.
void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDown(() => language = Language.en);

  for (final lang in Language.values) {
    test('Chat really answers that, ${lang.name}', () async {
      language = lang;
      var now = DateTime(2026, 12, 23, 14);
      final c = Controller(
        Store(NativeDatabase.memory()),
        clock: () => now = now.add(const Duration(milliseconds: 1)),
      );
      await c.load();
      c
        ..setUpUsual([(name: tr('Bank'), sen: 107800)])
        ..saveBudgets({'eating': 50000, 'transport': 30000, 'fun': 20000})
        ..saveJar('Japan', 500000);
      final typed = lang == Language.en ? 'Lent Ali 50' : 'Pinjamkan Ali 50';
      for (final chat in helloChats) {
        now = now.add(const Duration(seconds: 2));
        final notes = c.notes.length;
        final value = chat.value?.replaceAll(RegExp('[+,]'), '');
        c.say(chat == helloChats.last ? typed : [chat.title, ?value].join(' '));
        if (value == null) {
          expect(c.notes.length, notes + 1, reason: chat.title);
          expect(c.notes.last.reply, chat.answer);
        } else {
          final entry = c.book.entries.reduce((a, b) => a.at > b.at ? a : b);
          final budget = c.book.budget(entry.budget);
          expect(
            budget == null
                ? moneyReply(c.personal, entry, hidden: false)
                : replyTo(c.book, budget, entry).text,
            chat.answer,
          );
        }
      }
      await c.saved;
    });
  }

  final key = GlobalKey();

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double text = 1,
    bool still = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    late Controller data;
    await tester.runAsync(() async {
      phoneEmojis = false;
      Future<ByteData> read(String path) async =>
          ByteData.sublistView(await File(path).readAsBytes());
      final onest = FontLoader('Onest');
      for (final w in [400, 500, 600, 700, 800]) {
        onest.addFont(read('assets/fonts/Onest-$w.ttf'));
      }
      await onest.load();
      await (FontLoader(
        'Emoji',
      )..addFont(read('assets/fonts/Emoji.ttf'))).load();
      data = Controller(Store(NativeDatabase.memory()));
      await data.load();
      if (Platform.environment['LANG_MS'] != null) {
        data.set('language', 'ms');
      }
      await data.saved;
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data),
      ),
    );
  }

  /// What stands in the talk, in order.
  List<String> lines(WidgetTester tester) => [
    for (final b in tester.widgetList<Bubble>(find.byType(Bubble)))
      b.title ?? b.text!,
  ];

  for (final (size, text) in const [
    (Size(390, 844), 1.0),
    (Size(320, 568), 1.6),
    (Size(820, 1180), 1.0),
  ]) {
    testWidgets('goes on and on, ${size.width.round()}', (tester) async {
      await open(tester, size: size, text: text);
      final all = [
        for (final c in helloChats) ...[c.title, c.answer],
      ];
      final seen = <String>{};
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 700));
        final now = lines(tester);
        seen.addAll(now);
        expect(now.length, lessThanOrEqualTo(16));
        // Always the same order, and the first one again after the last one.
        for (var n = 1; n < now.length; n++) {
          final before = all.indexOf(now[n - 1]);
          expect(now[n], all[(before + 1) % all.length]);
        }
      }
      expect(seen, {...all});
      expect(lines(tester).length, greaterThan(12));
      // Out of the way as soon as someone goes on.
      await tester.ensureVisible(find.text('Get started'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(find.byType(HelloTalk), findsNothing);
    });
  }

  testWidgets('stands still for someone who wants less motion', (tester) async {
    await open(tester, still: true);
    await tester.pumpAndSettle();
    final before = lines(tester);
    expect(before.length, 4);
    await tester.pump(const Duration(seconds: 20));
    expect(lines(tester), before);
  });

  testWidgets('film', (tester) async {
    await open(tester);
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    for (var i = 0; i < 25 * 34; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      await tester.runAsync(() async {
        final image = await box.toImage(pixelRatio: 2);
        final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        File(
          '$film/film.raw',
        ).writeAsBytesSync(raw!.buffer.asUint8List(), mode: FileMode.append);
        image.dispose();
      });
    }
  }, skip: film == null);
}
