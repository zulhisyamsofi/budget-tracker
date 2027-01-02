import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/family/config.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/usage.dart';
import 'package:budget_tracker/data/version.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'family_test.dart' show config;
import 'usual.dart';

/// Set SHOTS to a folder to save a picture of the switch.
final shots = Platform.environment['SHOTS'];

void main() {
  setUpAll(() async {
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
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  var now = DateTime(2026, 12, 25, 9);
  var offline = false;
  var ready = true;
  late List<Map<String, Object?>> sent;
  late Store store;

  Usage usage([ServiceConfig to = config]) => Usage(
    store,
    to,
    now: () => now,
    ready: () => ready,
    about: () => (language: 'ms', family: true, backup: false),
    client: MockClient((request) async {
      if (offline) throw const SocketException('No connection');
      // Nothing that leads to the hidden ID.
      expect(request.headers.keys, isNot(contains('Authorization')));
      sent.add(
        ((jsonDecode(request.body) as Map)['writes'] as List).single
            as Map<String, Object?>,
      );
      return http.Response('{}', 200);
    }),
  );

  Map<String, Object?> fields(int i) => {
    for (final MapEntry(:key, :value)
        in ((sent[i]['update']! as Map)['fields'] as Map<String, Object?>)
            .entries)
      key: (value! as Map).values.single,
  };

  setUp(() {
    now = DateTime(2026, 12, 25, 9);
    offline = false;
    ready = true;
    sent = [];
    store = Store(NativeDatabase.memory());
  });

  test('sends nothing before the app is set up, then once a day', () async {
    var u = usage();
    await u.load();
    ready = false;
    await u.check();
    expect(sent, isEmpty);
    ready = true;
    await u.check();
    await u.check();
    expect(sent, hasLength(1));
    expect(fields(0), {
      'since': '2026-12-25',
      'days': '2026-12-25',
      'version': appVersion,
      'kind': 'android',
      'language': 'ms',
      'family': true,
      'backup': false,
      'errors': '0',
    });

    // Opened again on another day, first without a connection.
    now = DateTime(2026, 12, 27, 9);
    u = usage();
    await u.load();
    offline = true;
    await u.check();
    now = DateTime(2026, 12, 28, 9);
    await u.check();
    offline = false;
    await u.check();
    expect(sent, hasLength(2));
    expect(fields(1)['since'], '2026-12-25');
    expect(fields(1)['days'], '2026-12-25,2026-12-27,2026-12-28');
    expect(
      (sent[1]['update']! as Map)['name'],
      (sent[0]['update']! as Map)['name'],
    );
  });

  test('turning it off deletes what was sent, also later', () async {
    var u = usage();
    await u.load();
    await u.check();
    final name = (sent[0]['update']! as Map)['name'];
    offline = true;
    await u.turnOff();
    expect(u.on, isFalse);
    u = usage();
    await u.load();
    offline = false;
    await u.check();
    expect(sent, hasLength(2));
    expect(sent[1], {'delete': name});
    now = DateTime(2026, 12, 26);
    u.failed('x');
    await u.check();
    expect(sent, hasLength(2));
    // A new start has a new number, and nothing from before.
    await u.turnOn();
    expect((sent[2]['update']! as Map)['name'], isNot(name));
    expect(fields(2)['since'], '2026-12-26');
    expect(fields(2)['days'], '2026-12-26');
  });

  test(
    'turned off offline before anything was sent, it sends nothing',
    () async {
      final u = usage();
      await u.load();
      await u.turnOff();
      await u.check();
      expect(sent, isEmpty);
    },
  );

  test('counts errors without what they were', () async {
    final u = usage();
    await u.load();
    u.failed('Lunch 18 broke');
    u.failed('Lunch 18 broke');
    u.failed('Other');
    await u.check();
    expect(fields(0)['errors'], '2');
    expect(jsonEncode(sent), isNot(contains('Lunch')));
  });

  test('keeps to the most days', () async {
    await store.writeUsage({
      'id': '0' * 32,
      'since': '2026-01-01',
      'days': [
        for (var i = 0; i < Usage.most; i++) dayKey(DateTime(2026, 1, 1 + i)),
      ].join(','),
    });
    final u = usage();
    await u.load();
    await u.check();
    final days = '${fields(0)['days']}'.split(',');
    expect(days, hasLength(Usage.most));
    expect(days.first, '2026-01-02');
    expect(days.last, '2026-12-25');
  });

  test('a build for trying things out never counts', () async {
    final u = usage(usageConfig);
    await u.load();
    await u.check();
    expect(u.available, isFalse);
    expect(sent, isEmpty);
  });

  for (final (l, size, text) in const [
    (Language.en, Size(390, 844), 1.0),
    (Language.ms, Size(390, 844), 1.0),
    (Language.en, Size(360, 640), 1.6),
    (Language.ms, Size(360, 640), 1.6),
  ]) {
    testWidgets('is on, and Settings turns it off, ${l.name} $text', (
      tester,
    ) async {
      addTearDown(() => language = Language.en);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final bodies = <String>[];
      late final Controller data;
      await tester.runAsync(() async {
        data = Controller(
          store,
          config: config,
          analyticsConfig: config,
          clock: () => now,
          client: MockClient((r) async {
            bodies.add(r.body);
            return http.Response('{}', 200);
          }),
        );
        await data.load();
        data
          ..setUpUsual([(name: 'Bank', sen: 100000)])
          ..set('language', l.name);
        await data.saved;
        // Joins the one that the setting up began.
        await data.usage.check();
      });
      final key = GlobalKey();
      Future<void> shot(String name) async {
        if (shots == null) return;
        await tester.runAsync(() async {
          final box =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$shots/usage-$name-${l.name}-$text.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      Future<void> tap(Finder what) async {
        if (what.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            what,
            120,
            scrollable: find.byType(Scrollable).last,
          );
        }
        await tester.ensureVisible(what);
        await tester.pumpAndSettle();
        await tester.tap(what);
        // Saving and sending take turns with the screen.
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pumpAndSettle();
        }
      }

      List<String> counted() => [
        for (final b in bodies)
          if (b.contains('/phones/')) b,
      ];
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: BudgetApp(data: data),
        ),
      );
      await tester.pumpAndSettle();
      // On by default, and nothing on the home screen says so.
      expect(counted().single, contains('"${l.name}"'));
      expect(find.textContaining(tr('Analytics')), findsNothing);
      await tap(find.bySemanticsLabel(tr('Settings')));
      await tap(find.text(tr('Analytics')));
      await shot('sheet');
      await tap(find.text(tr('Turn off')));
      await shot('off');
      expect(find.text(tr('Analytics is off')), findsOneWidget);
      expect(counted().last, contains('delete'));
      expect(data.usage.on, isFalse);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
