import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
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

/// Set SHOTS to a folder to save pictures.
final shots = Platform.environment['SHOTS'];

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
    final icons = File(
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(read(icons.path))).load();
    }
  });

  Future<void> start() async {
    now = DateTime(2026, 12, 1, 9);
    data = Controller(Store(NativeDatabase.memory()), clock: () => now);
    addTearDown(data.dispose);
    await data.load();
    data
      ..setUpUsual([(name: 'Bank', sen: 320000), (name: 'Cash', sen: 18000)])
      ..set('mode', 'light');
  }

  Wallet wallet(String name) => data.wallets.firstWhere((w) => w.name == name);
  int? on(String name, String day) =>
      data.personal.balanceOn(wallet(name), '2026-12-$day');

  /// Three weeks of a December, up to the 25th.
  void december() {
    void spend(String day, String wallet_, int sen) => data.spend(
      sen: sen,
      name: 'Market',
      budget: 'groceries',
      wallet: wallet(wallet_).id,
      day: '2026-12-$day',
    );
    now = DateTime(2026, 12, 25, 20);
    spend('03', 'Bank', 110000);
    data.income(520000, wallet('Bank').id, day: '2026-12-10');
    data.move(
      20000,
      from: wallet('Bank').id,
      to: wallet('Cash').id,
      day: '2026-12-14',
    );
    spend('14', 'Cash', 6450);
    spend('20', 'Bank', 45000);
    data.saveWallet('E-wallet', opening: 5000);
  }

  test('each day ends with what the records say', () async {
    await start();
    december();
    expect(on('Bank', '01'), 320000);
    expect(on('Bank', '02'), 320000);
    expect(on('Bank', '03'), 210000);
    expect(on('Bank', '13'), 730000);
    expect(on('Bank', '14'), 710000);
    expect(on('Cash', '13'), 18000);
    expect(on('Cash', '14'), 31550);
    for (final w in data.wallets) {
      expect(
        data.personal.balanceOn(w, data.today),
        data.personal.balance(w.id),
      );
    }
    expect(data.personal.balanceOn(wallet('Bank'), '2026-11-30'), isNull);
    expect(on('E-wallet', '24'), isNull);
    expect(on('E-wallet', '25'), 5000);
    expect(data.personal.walletsSince, '2026-12-01');
  });

  test('putting a balance right leaves earlier days alone', () async {
    await start();
    december();
    final cash = wallet('Cash');
    // There is 300 in it, not 315.50.
    final undo = data.saveWallet(
      'Cash',
      opening: cash.opening - 1550,
      edit: cash,
      fix: true,
    );
    expect(on('Cash', '24'), 31550);
    expect(on('Cash', '25'), 30000);
    expect(data.personal.balance(cash.id), 30000);
    now = DateTime(2026, 12, 28);
    data.saveWallet(
      'Cash',
      opening: wallet('Cash').opening + 500,
      edit: wallet('Cash'),
      fix: true,
    );
    expect(
      [on('Cash', '24'), on('Cash', '27'), on('Cash', '28')],
      [31550, 30000, 30500],
    );
    // A backup keeps it.
    final back = decodeBackup(encodeBackup(data.personal.items, now));
    final copy = back.whereType<Wallet>().firstWhere((w) => w.id == cash.id);
    expect(copy.toJson(), wallet('Cash').toJson());
    expect(copy.fixes, {'2026-12-25': -1550, '2026-12-28': 500});
    undo();
    expect(wallet('Cash').fixes, isEmpty);
  });

  test('a wallet from before its first day was kept', () async {
    await start();
    december();
    await data.replaceAll([
      for (final i in data.personal.items)
        i is Wallet ? Wallet(i.id, name: i.savedName, opening: i.opening) : i,
    ]);
    expect(on('Bank', '02'), isNull);
    expect(on('Bank', '03'), 210000);
    expect(on('Cash', '03'), 18000);
  });

  test('a damaged wallet is refused', () {
    for (final bad in <Map<String, Object?>>[
      {'since': 'soon'},
      {'since': 3},
      {
        'fixes': {'2026-12-99': 1},
      },
      {
        'fixes': {'2026-12-09': '1'},
      },
    ]) {
      expect(
        () => itemFromJson('wallet', 'w', {'name': 'W', 'opening': 0, ...bad}),
        throwsFormatException,
        reason: '$bad',
      );
    }
  });

  Future<void> open(
    WidgetTester tester, {
    bool days = true,
    Size size = const Size(390, 844),
    double text = 1,
    Map<String, String> settings = const {},
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(start);
    if (days) december();
    settings.forEach(data.set);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BudgetApp(data: data, files: const BackupFiles()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(settings['language'] == 'ms' ? 'Dompet' : 'Wallets'),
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

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('picking a day shows the wallets on it', (tester) async {
    await open(tester);
    await shot(tester, '1-wallets');
    await tap(tester, 'See another day');
    expect(find.text('at the end of 24 December'), findsOneWidget);
    expect(find.text('Not added yet'), findsOneWidget);
    await tap(tester, '14');
    expect(find.text('at the end of 14 December'), findsOneWidget);
    expect(find.text('RM 7,415.50'), findsOneWidget);
    expect(find.text('7,100'), findsOneWidget);
    // Also today's, on the page behind.
    expect(find.text('315.50'), findsNWidgets(2));
    await shot(tester, '2-day');
    await tap(tester, '25');
    expect(find.text('so far today'), findsOneWidget);
    expect(find.text('Not added yet'), findsNothing);
  });

  testWidgets('hidden amounts stay hidden', (tester) async {
    await open(tester, settings: {'hide': '1', 'mode': 'dark'});
    await tap(tester, 'See another day');
    expect(find.textContaining('7,'), findsNothing);
    expect(find.text('RM ••••'), findsWidgets);
    await shot(tester, '3-hidden-dark');
  });

  testWidgets('in Malay, on a small phone with large text', (tester) async {
    await open(
      tester,
      size: const Size(320, 568),
      text: 1.6,
      settings: {'language': 'ms'},
    );
    await tap(tester, 'Tengok hari lain');
    expect(find.text('pada akhir 24 Disember'), findsOneWidget);
    await shot(tester, '4-small-malay');
  });

  testWidgets('on the first day there is nothing to look back on', (
    tester,
  ) async {
    await open(tester, days: false);
    expect(find.text('See another day'), findsNothing);
  });
}
