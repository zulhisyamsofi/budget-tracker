import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/recap.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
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

/// Malay is longer than English, so every screen is opened in it. Text that
/// does not fit fails the test.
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

  for (final (size, text) in const [
    (Size(390, 844), 1.0),
    (Size(360, 640), 1.0),
    (Size(360, 640), 1.6),
  ]) {
    testWidgets('Malay fits ${size.width.round()} wide, text $text', (
      tester,
    ) async {
      final key = GlobalKey();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      var today = DateTime(2026, 11, 20, 14);
      final data = Controller(
        Store(NativeDatabase.memory()),
        clock: () => today,
      );
      await tester.runAsync(data.load);
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: BudgetApp(data: data),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> shot(String name) async {
        if (shots == null || size.width != 390) return;
        await tester.runAsync(() async {
          final box =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      Future<void> tap(Object what) async {
        final found = what is Finder ? what : find.text('$what');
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

      Future<void> close() async {
        await tap(find.byTooltip(tr('Close')));
        await tester.pumpAndSettle();
        expect(find.byType(SheetFrame), findsNothing);
      }

      /// Opens [what] in a panel, takes a picture and closes it.
      Future<void> look(Object what, String name) async {
        await tap(what);
        expect(find.byType(SheetFrame), findsOneWidget);
        await shot(name);
        await close();
      }

      // The language can be found before anything else is set up.
      await shot('00-start-english');
      await tap('Bahasa Melayu');
      expect(find.text('English'), findsOneWidget);
      await shot('01-start');
      await tap('Jom mula');
      await shot('01b-who');
      await tap('Saya sahaja');
      await shot('02-wallets');
      await tap('Langkau dulu');
      await shot('02b-ready');
      await tap('Langkau, saya tengok sendiri');
      await shot('02c-again');
      await tap(tr('Got it'));
      expect(find.textContaining('Spend apa hari ni'), findsOneWidget);
      await shot('03-empty');
      await look('Tambah kategori pertama', '04-first-category');
      await look('Semua kategori', '04-none');

      data.saveBudgets(const {
        'groceries': 90000,
        'eating': 20000,
        'transport': 40000,
        'bills': 153000,
        'fun': 15000,
      });
      data.spend(
        sen: 12000,
        name: 'Elektrik',
        budget: 'bills',
        wallet: data.wallets.first.id,
      );
      data.spend(
        sen: 20000,
        name: 'Tesco',
        budget: 'groceries',
        wallet: data.wallets.first.id,
      );
      today = DateTime(2026, 12, 2, 14);
      data.keepPlan();
      await tester.pumpAndSettle();
      await shot('05-recap');
      await tap('Lihat bulan November anda');
      await shot('06-recap-page');
      await tap('Mulakan Disember');

      today = DateTime(2026, 12, 23, 14);
      for (final message in [
        'Nasi lemak 8',
        'Pasar 120 tunai',
        'Minyak kereta 60',
        'Makan malam 160',
        'Wayang 170',
        'Kek 40',
        'Hadiah 20',
      ]) {
        data.say(message);
        today = today.add(const Duration(minutes: 1));
      }
      await tester.pumpAndSettle();
      await shot('07-chat');
      data.say('kasut 90');
      await tester.pumpAndSettle();
      await shot('08-asks');
      data.say('raya');
      await tester.pumpAndSettle();
      await shot('09-unknown');
      data.say('batal');
      data.say('apa khabar');
      await tester.pumpAndSettle();
      await shot('10-not-a-spend');
      data.say('batal');
      await tester.pumpAndSettle();
      await tap('Semua kategori');
      await shot('11-categories');
      await tap(
        find.descendant(
          of: find.byType(SheetFrame),
          matching: find.text('Barang dapur'),
        ),
      );
      await shot('25-budget');
      await tester.enterText(find.byType(TextField).last, '950');
      await tester.pumpAndSettle();
      await tap(find.byTooltip('Tutup'));
      expect(find.text('Buang perubahan anda?'), findsOneWidget);
      await shot('25b-discard');
      await tap(find.widgetWithText(BigButton, 'Buang'));
      await close();
      await look(find.bySemanticsLabel('Tambah dengan butiran'), '12-add');

      await tap('Dompet');
      await shot('13-wallets');
      await look('Tambah duit masuk', '14-money-in');
      await look('Pindahkan duit', '14b-move');
      await look('Tunai', '15-wallet');
      await tap('Hutang');
      await shot('16-owed-empty');
      data.addDebt(
        person: 'Aina',
        sen: 5000,
        owedToMe: true,
        wallet: data.wallets.first.id,
      );
      data.addDebt(
        person: 'Abang Long',
        sen: 12000,
        owedToMe: false,
        wallet: data.wallets.first.id,
      );
      await tester.pumpAndSettle();
      await shot('17-owed');
      await look('Tambah hutang', '18-debt');
      await tap('Tabung');
      await shot('19-savings-empty');
      await look('Mulakan tabung', '20-jar');
      data.income(300000, data.wallets.first.id);
      data.saveJar('Cuti ke Langkawi', 200000);
      data.pour(data.book.jars.single, 80000, data.wallets.first.id);
      await tester.pumpAndSettle();
      await shot('21-savings');
      await look('Keluarkan duit', '22-take-out');

      await tap('Sembang');
      for (final message in [
        'Gaji 5000 maybank',
        'Pinjamkan Ali 50 tunai',
        'Ali bayar balik 20 tunai',
        'keluarkan duit 200 dari maybank',
      ]) {
        data.say(message);
        today = today.add(const Duration(minutes: 1));
      }
      await tester.pumpAndSettle();
      await shot('22b-money-chat');
      data.say('masukkan duit 50 ke tng');
      data.say('pinjam Ali 50');
      await tester.pumpAndSettle();
      await shot('22c-money-asks');
      data.say('batal');
      data.say('batal');
      await tester.pumpAndSettle();

      await tap(find.bySemanticsLabel('Tetapan'));
      await shot('23-settings');
      await look('Bahasa', '24-language');
      await look('Sandaran automatik', '26-backup');
      await look('Pulihkan sandaran', '27-restore');
      await tap('Tentang aplikasi ini');
      await shot('28a-about');
      for (final (name, i) in [
        ('Penafian', 1),
        ('Privasi', 2),
        ('Hak cipta', 3),
      ]) {
        await tap(name);
        await shot('28b-$i');
        await tap(find.byTooltip('Tutup'));
      }
      await close();
      await look('Padam semua', '28-erase');
      await tester.drag(find.byType(ListView), const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tap('Paparan');
      await shot('29-appearance');
      await tap('Grid');
      await tap('Lihat bajet saya');
      await shot('30-grid');
      await tap(find.textContaining('baki untuk'));
      await shot('31-history');
      data.set('layout', 'chat');
      if (data.family.available) {
        data.set('space', 'family');
        await tester.pumpAndSettle();
        await shot('32-family');
        await look('Mulakan keluarga', '33-family-start');
        await look('Saya ada jemputan', '34-family-join');
        await look('Saya ada kod pemulihan', '35-family-recover');
        data.set('space', 'mine');
      }
      await tester.pumpAndSettle();
      // The calendar has its own words, from Flutter.
      await tap('Sembang');
      await tap(find.bySemanticsLabel('Tambah dengan butiran'));
      await tap('Hari lain');
      expect(find.textContaining('Disember'), findsWidgets);
      await shot('36-calendar');
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      await close();

      // Back to English, in place.
      await tap(find.bySemanticsLabel('Tetapan'));
      await tap('Bahasa');
      await tap('English');
      await shot('37-settings-english');
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Tetapan'), findsNothing);
      await tester.pump(const Duration(seconds: 7));
    });
  }
}
