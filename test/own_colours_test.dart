import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/colour_picker.dart';
import 'package:budget_tracker/ui/palette.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  final shots = Platform.environment['SHOTS'];
  final key = GlobalKey();
  late Controller data;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    Future<ByteData> read(String path) async =>
        ByteData.sublistView(File(path).readAsBytesSync());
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

  Future<void> open(
    WidgetTester tester, {
    Map<String, String> settings = const {},
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    data = Controller(
      Store(NativeDatabase.memory()),
      clock: () => DateTime(2026, 12, 23, 14),
    );
    addTearDown(data.dispose);
    await tester.runAsync(data.load);
    data
      ..setUpUsual([(name: 'Bank', sen: 642000)])
      ..set('mode', 'light')
      ..saveBudgets(const {'eating': 50000, 'groceries': 90000});
    settings.forEach(data.set);
    for (final (name, budget, sen) in [
      ('Market', 'groceries', 14320),
      ('Lunch', 'eating', 1800),
    ]) {
      data.spend(
        sen: sen,
        name: name,
        budget: budget,
        wallet: data.wallets.first.id,
      );
    }
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Object what) async {
    final found = what is Finder ? what : find.text(what as String);
    await tester.ensureVisible(found.first);
    await tester.pumpAndSettle();
    await tester.tap(found.first);
    await tester.pumpAndSettle();
  }

  Future<void> appearance(WidgetTester tester) async {
    await tap(tester, find.bySemanticsLabel('Settings'));
    await tap(tester, 'Appearance');
  }

  Color page(WidgetTester tester) => Theme.of(
    tester.element(find.byType(Scaffold).first),
  ).scaffoldBackgroundColor;

  test('everything can be read, whatever is picked', () {
    final steps = [
      for (final r in [0, 70, 128, 190, 255])
        for (final g in [0, 70, 128, 190, 255])
          for (final b in [0, 70, 128, 190, 255]) Color.fromARGB(255, r, g, b),
    ];
    for (final back in steps) {
      for (final chat in steps) {
        final p = Palette(mine: chat, theirs: back, back: back);
        final why = 'chat $chat on $back';
        for (final text in [p.ink, p.quiet, p.link, p.down, p.up]) {
          expect(
            contrast(text, p.back),
            greaterThanOrEqualTo(4.5),
            reason: why,
          );
          expect(
            contrast(text, p.card),
            greaterThanOrEqualTo(4.5),
            reason: why,
          );
        }
        expect(contrast(p.onMine, p.mine), greaterThanOrEqualTo(4.5));
        expect(contrast(p.onTheirs, p.theirs), greaterThanOrEqualTo(4.5));
        expect(contrast(p.card, p.back), greaterThan(1.02), reason: why);
        expect(p.edgeOf(p.theirs), isNotNull, reason: 'the same as the back');
      }
    }
  });

  test('codes are read in the ways people write them', () {
    expect(readColour('2450E0'), 0x2450E0);
    expect(readColour(' #ff00aa '), 0xFF00AA);
    expect(readColour('#fa0'), 0xFFAA00);
    for (final no in [null, '', '12', 'GGGGGG', '12345', '\ud800', '💥']) {
      expect(readColour(no), isNull);
    }
    expect(writeColour(const Color(0xFF00000A)), '00000A');
  });

  test('earlier choices keep their colours, new people get the usual', () {
    final navy = lookOf({'colour': 'navy'}, dark: false);
    expect(navy.mine, solid(0x1D2C5E));
    expect(navy.theirs, solid(0xFFA9C0));
    expect(navy.back, solid(0xFFEFF3));
    expect(ownColours({'colour': 'navy'}), isTrue);
    for (final s in [
      <String, String>{},
      {'colour': 'blue', 'back': ''},
      {'colour': '💥', 'back': 'x'},
    ]) {
      expect(ownColours(s), isFalse);
      expect(lookOf(s, dark: false).back, solid(0xF4F5F0));
      expect(lookOf(s, dark: true).back, solid(0x0E1730));
      expect(lookOf(s, dark: false).ink, isNot(Colors.black));
    }
  });

  test('a background for light has a matching one for dark', () {
    final s = {'back': 'FFD6E7'};
    final dark = lookOf(s, dark: true);
    expect(dark.dark, isTrue);
    expect(HSLColor.fromColor(dark.back).hue, closeTo(335, 3));
    expect(
      lookOf({...s, 'backDark': '001122'}, dark: true).back,
      solid(0x1122),
    );
    expect(lookOf({'backDark': '001122'}, dark: false).dark, isFalse);
  });

  testWidgets('pick, change your mind, and go back', (tester) async {
    await open(tester);
    await appearance(tester);
    expect(find.text('Grid'), findsNothing);
    expect(find.text('Back to the usual colours'), findsNothing);
    await shot(tester, '1-appearance');

    await tap(tester, 'Your messages');
    await shot(tester, '2-picker');
    // Sliding over the hue and the shade, without closing the sheet.
    final shade = tester.getRect(find.bySemanticsLabel('Shade'));
    final hue = tester.getRect(find.bySemanticsLabel('Hue'));
    await tester.dragFrom(
      hue.centerLeft + const Offset(20, 0),
      Offset(hue.width * 0.85, 0),
    );
    await tester.dragFrom(
      shade.topLeft + const Offset(40, 20),
      Offset(shade.width * 0.7, 30),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ColourSheet), findsOneWidget);
    await shot(tester, '3-picked');
    final code = tester.widget<TextField>(find.byType(TextField)).controller!;
    expect(code.text, isNot('2450E0'));
    // Closing asks first, and nothing is saved yet.
    await tap(tester, find.byTooltip('Close'));
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tap(tester, 'Keep editing');
    expect(data.settings['chat1'], isNull);
    final picked = code.text;
    await tap(tester, 'Use this colour');
    expect(data.settings['chat1'], picked);

    // A typed code, and a wrong one.
    await tap(tester, 'Replies');
    await tester.enterText(find.byType(TextField), 'pink');
    await tester.pumpAndSettle();
    expect(find.textContaining('Type six letters'), findsOneWidget);
    await tap(tester, 'Use this colour');
    expect(data.settings['chat2'], isNull);
    await tester.enterText(find.byType(TextField), '#ffc2d9');
    await tap(tester, 'Use this colour');
    expect(data.settings['chat2'], 'FFC2D9');

    await tap(tester, 'Background in light');
    await tester.enterText(find.byType(TextField), 'FFF3E6');
    await tester.pumpAndSettle();
    await tap(tester, 'Use this colour');
    expect(page(tester), solid(0xFFF3E6));
    await shot(tester, '4-own');
    await tap(tester, 'Dark');
    expect(find.text('Background in dark'), findsOneWidget);
    expect(page(tester).computeLuminance(), lessThan(0.1));
    await shot(tester, '5-own-dark');
    await tap(tester, 'See my budget');
    await shot(tester, '6-chat-dark');
    data.set('mode', 'light');
    await tester.pumpAndSettle();
    await shot(tester, '7-chat');

    await appearance(tester);
    await tap(tester, 'Back to the usual colours');
    expect(page(tester), solid(0xF4F5F0));
    await tap(tester, 'Undo');
    expect(page(tester), solid(0xFFF3E6));
    expect(data.settings['chat2'], 'FFC2D9');
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('a common colour fills in everything above it', (tester) async {
    await open(tester);
    await appearance(tester);
    Finder colour(int n) => find.bySemanticsLabel('Colour $n');
    String code() =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;
    Color sample() => tester
        .widget<ColourSheet>(find.byType(ColourSheet))
        .look(solid(readColour(code())!))
        .mine;
    await tap(tester, 'Your messages');
    for (final (i, c) in chatColours.indexed) {
      await tap(tester, colour(i + 1));
      expect(code(), writeColour(solid(c)));
      expect(sample(), solid(c));
    }
    // Also after something that is not a colour was typed.
    await tester.enterText(find.byType(TextField), 'pink');
    await tap(tester, colour(9));
    expect(find.textContaining('Type six letters'), findsNothing);
    // The hue and the shade have moved along.
    final pink = HSVColor.fromColor(solid(chatColours[8]));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Hue')).value,
      '${pink.hue.round()}°',
    );
    await shot(tester, '9-common');
    await tap(tester, 'Use this colour');
    expect(data.settings['chat1'], writeColour(solid(chatColours[8])));

    await tap(tester, 'Background in light');
    await tap(tester, colour(10));
    await shot(tester, '9-light');
    await tap(tester, 'Use this colour');
    await tap(tester, 'Dark');
    await tap(tester, 'Background in dark');
    await tap(tester, colour(11));
    await shot(tester, '9-dark');
    await tap(tester, 'Use this colour');
    expect(data.settings['back'], writeColour(solid(lightBacks[9])));
    expect(data.settings['backDark'], writeColour(solid(darkBacks[10])));

    await tap(tester, 'Replies');
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    await tester.pumpAndSettle();
    await tap(tester, colour(12));
    await shot(tester, '9-small');
    await tap(tester, 'Use this colour');
    expect(data.settings['chat2'], 'FFFFFF');
  });

  testWidgets('someone who used Grid gets Chat', (tester) async {
    await open(tester, settings: {'layout': 'grid', 'colour': 'lime'});
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Budgets'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(page(tester), solid(0xF2F6EA));
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('messages in the colour of the background have a line', (
    tester,
  ) async {
    await open(
      tester,
      settings: {'chat1': '808080', 'chat2': '000000', 'back': '808080'},
    );
    await shot(tester, '8-same');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 7));
  });
}
