import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/guide.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/tour.dart';
import 'package:budget_tracker/ui/aim.dart';
import 'package:budget_tracker/ui/tour.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/home.dart';
import 'package:budget_tracker/ui/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Set SHOTS to a folder to save a picture of each screen.
final shots = Platform.environment['SHOTS'];

/// Set FILM to a file, such as /tmp/walk.mp4, to film the walkthrough.
final film = Platform.environment['FILM'];

/// The welcome, and the guide in the chat. Text that does not fit fails.
void main() {
  final key = GlobalKey();
  late Controller data;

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
        FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() async {
      data = Controller(
        Store(NativeDatabase.memory()),
        clock: () => DateTime(2026, 12, 23, 14),
      );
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
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pumpAndSettle();
    await tap(tester, find.bySemanticsLabel(tr('Send')));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  Finder says(String text) => find.textContaining(text);

  /// Everything that moves has come to rest.
  Future<void> rest(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  WalkCard card(WidgetTester tester) =>
      tester.widget<WalkCard>(find.byType(WalkCard));

  Future<void> next(WidgetTester tester) async {
    final button = find.descendant(
      of: find.byType(WalkCard),
      matching: find.byType(BigButton),
    );
    await tester.tap(button);
    await rest(tester);
  }

  for (final (size, text, lang, name) in const [
    (Size(390, 844), 1.0, Language.en, 'en'),
    (Size(390, 844), 1.0, Language.ms, 'ms'),
    (Size(320, 568), 1.0, Language.en, 'small'),
    (Size(320, 568), 1.6, Language.ms, 'small-big-ms'),
    (Size(1100, 800), 1.0, Language.en, 'wide'),
  ]) {
    testWidgets('from hello through every step, $name', (tester) async {
      await open(tester, size: size, text: text);
      if (lang == Language.ms) await tap(tester, 'Bahasa Melayu');
      await tap(tester, 'Get started');
      // The choices keep their words, however small the phone.
      final choice = find.ancestor(
        of: find.text(tr('Just me')),
        matching: find.byType(Tap),
      );
      expect(tester.getSize(choice.first).height, greaterThan(100 * text));
      await tap(tester, 'Just me');
      await tap(tester, 'Skip for now');
      expect(data.tour, Tour.ready);
      await shot(tester, '$name-00-ready');
      final before = encodeBackup(data.personal.items, data.now);
      await tap(tester, 'Show me around');
      await rest(tester);

      final steps = walkSteps(family: data.family.available);
      for (final (i, step) in steps.indexed) {
        final now = card(tester);
        expect(now.title, step.title, reason: 'step $i was passed over');
        // It is on the screen, and there is something in the light.
        final screen = Offset.zero & size;
        final at = tester.getRect(find.byType(WalkCard));
        expect(screen.contains(at.topLeft), isTrue, reason: step.title);
        expect(screen.contains(at.bottomRight), isTrue, reason: step.title);
        if (step.aim case final aim?) {
          final lit = tester.getRect(
            find.byWidgetPredicate((w) => w is Aimed && w.aim == aim).last,
          );
          expect(lit.overlaps(screen), isTrue, reason: step.title);
          if (text == 1 && size.height > 600) {
            expect(at.overlaps(lit), isFalse, reason: step.title);
          }
        }
        await shot(tester, '$name-${'${i + 1}'.padLeft(2, '0')}');
        await next(tester);
      }
      expect(card(tester).title, tr('That’s everything!'));
      await shot(tester, '$name-99-end');
      expect(encodeBackup(data.personal.items, data.now), before);
      await next(tester);
      expect(find.byType(WalkCard), findsNothing);
      expect(data.tour, isNull);
      expect(data.book.entries, isEmpty);
      expect(find.text(tr('Tell me what you spend')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('everything moves, and it still finds its way', (tester) async {
    await open(tester, still: false);
    data.setUp([(name: 'Bank', sen: 100000)], tour: true);
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text('Show me around'));
    for (final step in walkSteps(family: data.family.available)) {
      for (var i = 0; i < 60 && find.byType(WalkCard).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 600));
      expect(card(tester).title, step.title);
      await tester.tap(
        find.descendant(
          of: find.byType(WalkCard),
          matching: find.byType(BigButton),
        ),
      );
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    expect(card(tester).title, 'That’s everything!');
    await tester.tap(find.text('Let’s go'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(data.tour, isNull);
  });

  for (final lang in Language.values) {
    test('the chat does what the walkthrough says, ${lang.name}', () async {
      var now = DateTime(2026, 12, 23, 14);
      final real = Controller(
        Store(NativeDatabase.memory()),
        clock: () => now = now.add(const Duration(milliseconds: 1)),
      );
      await real.load();
      language = lang;
      real.setUp([(name: 'Bank', sen: 100000)]);
      final c = real.practice();
      void say(String text) {
        now = now.add(const Duration(seconds: 2));
        c.say(text);
      }

      Entry last() => c.book.entries.last;
      String from() => c.personal.wallet(last().wallet)!.name;
      final maybank = c.personal.balance(c.wallets.first.id);
      final count = c.book.entries.length;

      say(tr('Eat 20 Maybank'));
      expect(c.waiting, isEmpty, reason: 'nothing to ask');
      expect(c.book.entries, hasLength(count + 1));
      expect(last().sen, 2000);
      expect(last().budget, 'eating');
      expect(from(), 'Maybank');
      say(tr('It was Maybank CC'));
      expect(from(), 'Maybank CC');
      expect(c.personal.balance(c.wallets.first.id), maybank);
      final said = RegExp('“([^”]+)”');
      List<String> examples(String start) => [
        for (final m in said.allMatches(
          walkSteps(family: true).firstWhere((s) => s.title == tr(start)).text,
        ))
          m[1]!,
      ];
      final [undo, change, delete] = examples('Or type it');
      say(change);
      expect(last().sen, 2500);
      say(undo);
      expect(last().sen, 2000);
      say(tr('How much is left for food?'));
      expect(c.notes.last.reply, contains('RM 480'));
      final [afford, help] = examples('There you go');
      say(afford);
      say(help);
      expect(c.notes, hasLength(6));
      final [salary, lent, save] = examples('Not only spending');
      say(lent);
      expect(last().kind, Kind.lend);
      say(save);
      expect(last().kind, Kind.save);
      say(salary);
      expect(
        last().kind == Kind.income || c.waiting.isNotEmpty,
        isTrue,
        reason: 'it may ask for the wallet',
      );
      if (c.waiting.isNotEmpty) say('Maybank');
      expect(c.book.entries.any((e) => e.kind == Kind.income), isTrue);
      say(delete);
      expect(c.book.entries.where((e) => e.kind == Kind.spend), isEmpty);
      say(examples('See this again').single);
      expect(
        c.placeOf(c.tries(c.notes.last).first.facts),
        Spot.tour,
        reason: '${c.notes.last.reply} ${c.waiting}',
      );
      expect(real.book.entries, isEmpty);
      await real.saved;
    });
  }

  testWidgets('skipping at once says where it is', (tester) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Skip for now');
    await tap(tester, 'Skip, I’ll look around myself');
    expect(data.tour, Tour.hint);
    expect(card(tester).title, 'Whenever you want it');
    expect(says('It’s in Settings'), findsOneWidget);
    await shot(tester, 'hint');
    await tap(tester, 'Got it');
    expect(data.tour, isNull);
    expect(find.byType(WalkCard), findsNothing);
    expect(find.text('Set your budgets'), findsOneWidget);
    expect(find.text('Tell me what you spend'), findsOneWidget);
  });

  testWidgets('skipping a page, or the rest', (tester) async {
    await open(tester);
    data.setUp([(name: 'Bank', sen: 100000)], tour: true);
    await tester.pumpAndSettle();
    await tap(tester, 'Show me around');
    await rest(tester);
    await next(tester);
    await tap(tester, 'Skip');
    expect(says('You can play this again any time'), findsOneWidget);
    await shot(tester, 'skip');
    await tap(tester, 'Keep going');
    expect(card(tester).title, 'Write what you spend');
    await tap(tester, 'Skip');
    await tap(tester, 'Go on with Wallets');
    await rest(tester);
    expect(card(tester).title, 'Your wallets');
    // And back into the chat, where nothing was sent.
    await tap(tester, 'Back');
    await rest(tester);
    expect(card(tester).title, 'Make your own');
    await tap(tester, 'Skip');
    await tap(tester, 'Skip everything');
    expect(find.byType(WalkCard), findsNothing);
    expect(data.tour, isNull);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('going back sends nothing twice', (tester) async {
    await open(tester, before: (c) => c.setUp([(name: 'Bank', sen: 100000)]));
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Show me around');
    await rest(tester);
    await next(tester);
    await next(tester);
    expect(card(tester).title, 'I read all three');
    await tester.binding.handlePopRoute();
    await rest(tester);
    expect(card(tester).title, 'Write what you spend');
    expect(card(tester).button, 'Next');
    // The lit place itself goes on too.
    await tester.tapAt(tester.getCenter(find.byType(TextField).last));
    await rest(tester);
    expect(card(tester).title, 'I read all three');
    expect(find.text('Eat'), findsOneWidget);
    // A tap in the dark does nothing.
    await tester.tapAt(const Offset(200, 30));
    await rest(tester);
    expect(card(tester).title, 'I read all three');
  });

  testWidgets('an old guide that was not finished is over', (tester) async {
    await open(
      tester,
      before: (c) => c
        ..setUp([(name: 'Bank', sen: 100000)])
        ..set('tour', 'chat'),
    );
    expect(data.tour, isNull);
    expect(find.byType(WalkCard), findsNothing);
    expect(find.text('Tell me what you spend'), findsOneWidget);
  });

  testWidgets('changing and removing a first wallet', (tester) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Bank');
    await tester.enterText(find.byType(TextField).last, '10');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    // Another one can't have the same name.
    await tap(tester, 'Another bank');
    expect(find.text('You already have Bank.'), findsOneWidget);
    await tap(tester, 'CIMB');
    await tester.enterText(find.byType(TextField).last, '20');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    expect(find.text('RM 30'), findsOneWidget);
    await tap(tester, 'CIMB');
    await tap(tester, 'Remove this wallet');
    expect(find.text('CIMB'), findsNothing);
    await tap(tester, find.text('10'));
    await tester.enterText(find.byType(TextField).last, '15');
    await tester.pumpAndSettle();
    await tap(tester, 'Save');
    await tap(tester, 'Next');
    expect(data.wallets.single.name, 'Bank');
    expect(data.book.allWallets, 1500);
  });

  testWidgets('harmful names and settings do nothing', (tester) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Bank');
    final name = find.byType(TextField).first;
    // Nothing that can be seen, so it is just "Bank".
    await tester.enterText(name, '\u200B\u202E');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    await tap(tester, 'E-wallet');
    await tester.enterText(name, "'; DROP TABLE items; <script>\u202E");
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    await tap(tester, 'Next');
    expect(
      [for (final w in data.wallets) w.name],
      ['Bank', "'; DROP TABLE items; <script>"],
    );
    // As they could come back from a changed backup file.
    data
      ..set('tour', '<b>')
      ..set('ideas', '::,,split,savings:x:y,\u0000')
      ..set('ideaDay', '9999999');
    await tester.pumpAndSettle();
    for (final said in ['Lunch 1', 'Dinner 90', 'Petrol 5', 'Groceries 9']) {
      await say(tester, said);
    }
    expect(data.book.entries, hasLength(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('only pay later still gets a wallet for own money', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Just me');
    await tap(tester, 'Pay later');
    await tap(tester, 'Atome');
    await tap(tester, 'Add');
    await tap(tester, 'Next');
    expect([for (final w in data.wallets) w.name], ['Cash', 'Atome']);
  });

  testWidgets('people who used the app before see nothing new', (tester) async {
    await open(tester, before: (c) => c.setUp([(name: 'Bank', sen: 100000)]));
    expect(find.text('Set your budgets'), findsOneWidget);
    expect(find.text('Get started'), findsNothing);
    expect(says('all set'), findsNothing);
    expect(data.tour, isNull);
  });

  testWidgets('a restored backup goes straight in', (tester) async {
    late String file;
    await open(
      tester,
      before: (c) {
        c.setUp([(name: 'Maybank', sen: 100000)], tour: true);
        file = encodeBackup(c.personal.items, c.now);
      },
    );
    expect(find.text('You’re all set! 🎉'), findsOneWidget);
    await tester.runAsync(() => data.replaceAll(decodeBackup(file)));
    await tester.pumpAndSettle();
    expect(data.wallets.single.name, 'Maybank');
    expect(find.text('You’re all set! 🎉'), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a family is all set once there is one', (tester) async {
    await open(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Me and my family');
    await tap(tester, 'Skip for now');
    expect(find.text('Start a family'), findsOneWidget);
    expect(find.text('You’re all set! 🎉'), findsNothing);
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('You’re all set! 🎉'), findsOneWidget);
  });

  testWidgets('shown again, and nothing of it stays', (tester) async {
    await open(
      tester,
      before: (c) => c
        ..setUp([(name: 'Maybank', sen: 100000)])
        ..spend(
          sen: 500,
          name: 'Kopi',
          budget: 'eating',
          wallet: c.wallets.first.id,
        ),
    );
    final before = encodeBackup(data.personal.items, data.now);
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Show me around');
    await rest(tester);
    for (var i = walkSteps(family: data.family.available).length; i > 0; i--) {
      await next(tester);
    }
    expect(says('just as you left them'), findsOneWidget);
    await tap(tester, 'Done');
    expect(find.byType(WalkCard), findsNothing);
    expect(encodeBackup(data.personal.items, data.now), before);
    expect(data.settings['tour'], isNull);
  });

  testWidgets(
    'film',
    (tester) async {
      await open(tester, still: false);
      data.setUp([(name: 'Bank', sen: 100000)], tour: true);
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      late Process ffmpeg;
      await tester.runAsync(
        () async => ffmpeg = await Process.start('ffmpeg', [
          ...'-y -loglevel error -f rawvideo -pix_fmt rgba -s 780x1688'.split(
            ' ',
          ),
          ...'-r 25 -i - -c:v libx264 -crf 24 -pix_fmt yuv420p'.split(' '),
          ...['-movflags', '+faststart', film!],
        ]),
      );
      Future<void> roll(num seconds) async {
        for (var i = 0; i < seconds * 25; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          await tester.runAsync(() async {
            final image = await box.toImage(pixelRatio: 2);
            final raw = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            ffmpeg.stdin.add(raw!.buffer.asUint8List());
            await ffmpeg.stdin.flush();
            image.dispose();
          });
        }
      }

      Future<void> press(Finder button) async {
        final finger = await tester.startGesture(tester.getCenter(button));
        await roll(0.2);
        await finger.up();
      }

      await roll(3.5);
      await press(find.text('Show me around'));
      await roll(1);
      for (var i = walkSteps(family: true).length; i >= 0; i--) {
        final now = card(tester);
        await roll(0.7 + (now.title.length + now.text.length) / 65);
        await press(
          find.descendant(
            of: find.byType(WalkCard),
            matching: find.byType(BigButton),
          ),
        );
        await roll(now.button.startsWith('Send') ? 1.6 : 0.6);
      }
      await roll(2);
      await tester.runAsync(() async {
        await ffmpeg.stdin.close();
        expect(await ffmpeg.exitCode, 0);
      });
    },
    skip: film == null,
    timeout: const Timeout(Duration(minutes: 25)),
  );
}
