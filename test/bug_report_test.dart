import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder, Endian;
import 'dart:ui' as ui;

import 'package:budget_tracker/data/bug_report.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/backup_files.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/report_bug.dart';
import 'package:budget_tracker/ui/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'family_test.dart' show Line, config;
import 'usual.dart';

/// Set SHOTS to a folder to save pictures.
final shots = Platform.environment['SHOTS'];

class _Pictures extends BackupFiles {
  Uint8List? next;
  @override
  Future<Uint8List?> readPicture() async => next;
}

void main() {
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

  const report = BugReport(
    kind: 'Wrong amount',
    text: ' Lunch & tea = 18 + 2?\nIt says 30% ',
    app: 'Budget Tracker 1.0.0, Android',
  );
  final channel = const MethodChannel('budget_tracker/phone');

  testWidgets('a picture becomes a PNG that fits', (tester) async {
    await tester.runAsync(() async {
      // A plain BMP, so not a PNG already.
      const side = 60;
      final bmp = BytesBuilder()
        ..add([0x42, 0x4D])
        ..add(
          (ByteData(52)
                ..setUint32(0, 54 + side * side * 3, Endian.little)
                ..setUint32(8, 54, Endian.little)
                ..setUint32(12, 40, Endian.little)
                ..setInt32(16, side, Endian.little)
                ..setInt32(20, side, Endian.little)
                ..setUint16(24, 1, Endian.little)
                ..setUint16(26, 24, Endian.little))
              .buffer
              .asUint8List(),
        )
        ..add([for (var i = 0; i < side * side * 3; i++) i * 7919 % 251]);
      final png = await asPng(bmp.toBytes());
      expect(png.sublist(1, 4), 'PNG'.codeUnits);
      await expectLater(asPng(bmp.toBytes(), most: 10), throwsFormatException);
      await expectLater(
        asPng(Uint8List.fromList(utf8.encode('not a picture'))),
        throwsA(anything),
      );
    });
  });

  for (final malay in [false, true]) {
    testWidgets('a bug is reported from Settings${malay ? ', in Malay' : ''}', (
      tester,
    ) async {
      final small = malay;
      tester.view.physicalSize = small
          ? const Size(360, 740)
          : const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final key = GlobalKey();
      final files = _Pictures();
      final sent = <Map<String, Object?>>[];
      var status = 200;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        return 'Samsung SM-S911B, Android 16';
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final data = Controller(
        Store(NativeDatabase.memory()),
        config: config,
        analyticsConfig: config,
        clock: () => DateTime(2026, 12, 23, 14),
        client: MockClient((request) async {
          if (!request.body.contains('/reports/')) {
            return http.Response('{}', 404);
          }
          sent.add(jsonDecode(request.body) as Map<String, Object?>);
          return http.Response('{}', status);
        }),
      );
      await tester.runAsync(() async {
        await data.load();
        data.setUpUsual([
          (name: 'Bank', sen: 642000),
          (name: 'Cash', sen: 18000),
        ]);
        data.saveBudgets(const {'eating': 50000, 'groceries': 90000});
        data.say('Lunch 18');
      });
      if (malay) data.set('language', 'ms');
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: BudgetApp(data: data, files: files),
        ),
      );
      await tester.pumpAndSettle();

      Future<Uint8List> picture() async {
        final box =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await box.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        return png!.buffer.asUint8List();
      }

      Future<void> shot(String name) async {
        if (shots == null) return;
        await tester.runAsync(() async {
          File(
            '$shots/${malay ? 'ms' : 'en'}-$name.png',
          ).writeAsBytesSync(await picture());
        });
      }

      Future<void> tap(Object what) async {
        final found = what is Finder ? what : find.text(tr('$what'));
        if (found.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            found,
            120,
            scrollable: find.byType(Scrollable).last,
          );
        }
        await tester.ensureVisible(found.last);
        await tester.pumpAndSettle();
        await tester.tap(found.last);
        await tester.pumpAndSettle();
      }

      // The app's own chat is the screenshot.
      files.next = await tester.runAsync(picture);
      await tap(find.bySemanticsLabel(tr('Settings')));
      await tap('Report a bug');
      await shot('1-empty');
      final send = find.widgetWithText(BigButton, tr('Send'));
      expect(tester.widget<BigButton>(send).onTap, isNull);
      await tap('Wrong amount');
      expect(tester.widget<BigButton>(send).onTap, isNull);
      await tester.enterText(
        find.byType(TextField).last,
        malay
            ? 'Saya tulis Lunch 18, tapi baki jadi\nRM 462.'
            : 'I wrote Lunch 18, but what is left went down\nby 28.',
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        tester
            .widget<RowCard>(
              find.widgetWithText(RowCard, tr('Add a screenshot')),
            )
            .onTap!();
        for (var i = 0; i < 100; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          if (find.byType(Image).evaluate().isNotEmpty) break;
        }
        await precacheImage(
          tester.widget<Image>(find.byType(Image)).image,
          tester.element(find.byType(Image)),
        );
      });
      await tester.pumpAndSettle();
      await shot('2-filled');

      // Closing asks first.
      await tap(find.byTooltip(tr('Close')));
      expect(find.text(tr('Discard your changes?')), findsOneWidget);
      await tap('Keep editing');

      // It does not get through: nothing is lost.
      status = 503;
      await tap(send);
      expect(
        find.text(
          tr(
            'That did not get through. Check your connection, or try again later.',
          ),
        ),
        findsOneWidget,
      );
      expect(find.byType(Image), findsOneWidget);
      expect(sent, hasLength(1));
      await shot('4-failed');

      status = 200;
      await tap(send);
      expect(find.text(tr('Your report has arrived.')), findsOneWidget);
      expect(sent, hasLength(2));
      await shot('3-sent');
      await tap('Done');
      expect(find.byType(SheetFrame), findsNothing);

      // Without a picture.
      await tap('Report a bug');
      await tap('Something else');
      await tester.enterText(find.byType(TextField).last, 'Hello');
      await tester.pumpAndSettle();
      await tap(send);
      await tap('Done');

      final fields =
          ((sent.first['writes']! as List).first as Map)['update']['fields']
              as Map;
      expect(fields.keys, ['kind', 'text', 'app', 'picture']);
      expect(jsonEncode(fields), contains('Samsung SM-S911B, Android 16'));
      expect(jsonEncode(sent.last), isNot(contains('picture')));
      await tester.pump(const Duration(seconds: 7));
    });
  }

  group('with the real rules', () {
    if (Platform.environment['FIRESTORE_EMULATOR_HOST'] == null) {
      test('reports', () {}, skip: 'Needs the Firebase emulators');
      return;
    }
    // The other tests have put a stand-in for the network in place.
    setUp(() => HttpOverrides.global = null);
    final root = '${config.firestore}/v1';
    final documents =
        'projects/${config.project}/databases/(default)/documents';
    Future<http.Response> ask(
      String method,
      String path, {
      Object? body,
      String? token,
    }) async {
      final request = http.Request(method, Uri.parse('$root/$path'));
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      if (body != null) request.body = jsonEncode(body);
      return http.Response.fromStream(await Line().send(request));
    }

    Future<void> empty() async {
      for (var i = 0; i < BugBox.places; i++) {
        await ask(
          'DELETE',
          '$documents/reports/${'$i'.padLeft(2, '0')}',
          token: 'owner',
        );
      }
    }

    test('takes reports, hides them, and is never more than full', () async {
      await empty();
      final box = BugBox(config, client: Line());
      expect(await box.put(report, Uint8List(largestPicture)), isTrue);
      for (final kind in bugKinds) {
        expect(
          await box.put(BugReport(kind: kind, text: '😬' * 350, app: 'a')),
          isTrue,
          reason: kind,
        );
      }
      expect((await ask('GET', '$documents/reports')).statusCode, 403);
      final all =
          jsonDecode(
                (await ask('GET', '$documents/reports', token: 'owner')).body,
              )
              as Map;
      expect(all['documents'], hasLength(7));
      final one = ((all['documents'] as List).first as Map)['name'] as String;
      expect((await ask('GET', one)).statusCode, 403);
      expect((await ask('DELETE', one)).statusCode, 403);
      expect((await ask('PATCH', one, body: {'fields': {}})).statusCode, 403);

      Future<int> write(String id, Map<String, Object> change) async =>
          (await ask(
            'POST',
            '$documents:commit',
            body: {
              'writes': [
                {
                  'update': {
                    'name': '$documents/reports/$id',
                    'fields': {
                      'kind': {'stringValue': 'Looks wrong'},
                      'text': {'stringValue': 'x'},
                      'app': {'stringValue': 'x'},
                      ...change,
                    },
                  },
                  'updateTransforms': [
                    {'fieldPath': 't', 'setToServerValue': 'REQUEST_TIME'},
                  ],
                },
              ],
            },
          )).statusCode;
      for (final id in ['100', 'abc', '1']) {
        expect(await write(id, {}), 403, reason: id);
      }
      await empty();
      for (final bad in <Map<String, Object>>[
        {
          'kind': {'stringValue': 'Buy now'},
        },
        {
          'text': {'stringValue': 'x' * 701},
        },
        {
          'text': {'stringValue': ''},
        },
        {
          'app': {'stringValue': 'x' * 201},
        },
        {
          'picture': {'stringValue': 'x' * 600001},
        },
        {
          'picture': {'integerValue': '1'},
        },
        {
          'extra': {'stringValue': 'x'},
        },
      ]) {
        expect(await write('00', bad), 403, reason: '${bad.keys}');
      }
      for (var i = 0; i < BugBox.places; i++) {
        expect(await write('$i'.padLeft(2, '0'), {}), 200);
      }
      expect(await box.put(report), isFalse);
      await empty();
    });
  });
}
