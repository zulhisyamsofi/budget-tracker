import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/family/config.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/ui/app.dart';
import 'package:budget_tracker/ui/emoji_text.dart';
import 'package:budget_tracker/ui/home.dart';
import 'package:budget_tracker/ui/money_text.dart';
import 'package:budget_tracker/ui/sides.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'one_book_test.dart' show NoLine, paid;

/// The screens for someone who had a Personal and a Family side until 0.33.0.
/// `SHOTS=folder flutter test test/one_book_app_test.dart` also takes pictures.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final key = GlobalKey();
  late Controller data;
  final shots = Platform.environment['SHOTS'];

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

  Future<void> open(
    WidgetTester tester, {
    List<Item> settings = const [],
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final store = Store(NativeDatabase.memory());
    var now = DateTime(2026, 12, 23, 14);
    data = Controller(
      store,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
      config: const ServiceConfig(project: 'demo', apiKey: 'x'),
      client: NoLine(),
    );
    await tester.runAsync(() async {
      await store.write(
        put: [
          const Wallet(
            'w',
            name: 'Maybank',
            opening: 420000,
            since: '2026-12-01',
          ),
          const Wallet(
            'cash',
            name: 'Cash',
            opening: 20000,
            since: '2026-12-01',
          ),
          for (final MapEntry(:key, :value) in const {
            'ready': '1',
            'language': 'en',
            'space': 'family',
            'noBackup': '1',
          }.entries)
            Setting(key, value),
          ...settings,
          const Budget('groceries', name: 'Groceries', monthly: 30000),
          const Budget('eating', name: 'Eating out', monthly: 40000),
          const Budget('fun', name: 'Fun', monthly: 20000),
          const Jar('phone', name: 'New phone', target: 300000),
          paid(
            'p1',
            2150,
            label: 'Coffee beans',
            wallet: 'w',
            day: '2026-12-22',
          ),
          paid(
            'p2',
            4200,
            budget: 'fun',
            label: 'Movie',
            wallet: 'w',
            day: '2026-12-22',
          ),
          paid(
            'j1',
            60000,
            kind: Kind.save,
            budget: null,
            jar: 'phone',
            label: '',
            wallet: 'w',
          ),
        ],
      );
      await store.writeFamily(
        rows: [
          for (final i in [
            const Member('me', name: 'Hisyam'),
            const Member('her', name: 'Aina'),
            const Budget('groceries', name: 'Groceries', monthly: 90000),
            const Budget('bills', name: 'Bills', monthly: 60000),
            const Budget('pets', name: 'Pets', monthly: 15000),
            const Jar('trip', name: 'Langkawi trip', target: 200000),
            paid('f1', 8000, label: 'Market', by: 'her', day: '2026-12-22'),
            paid(
              'j2',
              50000,
              kind: Kind.save,
              budget: null,
              jar: 'trip',
              label: '',
              by: 'her',
            ),
          ])
            FamilyRow(
              i,
              by: switch (i) {
                Entry(:final by?) => by,
                Member(:final id) => id,
                _ => 'me',
              },
            ),
        ],
        link: {
          'uid': 'u',
          'refresh': 'r',
          'fid': 'f',
          'key': base64Encode(List.filled(32, 7)),
          'me': 'me',
          'owner': true,
        },
      );
      await data.load();
    });
    addTearDown(data.dispose);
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
      final png = await (await box.toImage(
        pixelRatio: 2,
      )).toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> tap(WidgetTester tester, Object what) async {
    final found = what is Finder ? what : find.text('$what');
    await tester.ensureVisible(found.last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(found.last);
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  }

  testWidgets('says once that both are one, and can join what is twice', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Personal and Family are one now'), findsOneWidget);
    await shot(tester, 'o1-one-now');
    await tap(tester, 'Only the shared one');
    await tap(tester, 'OK');
    expect(find.text('Personal and Family are one now'), findsNothing);
    expect(find.text('Personal'), findsNothing);
    expect(find.text('Family'), findsNothing);
    expect(
      data.book.budgets.where((b) => b.plainName == 'Groceries').single.shared,
      isTrue,
    );
    // What was spent before is still only here.
    expect(data.family.book.entries, hasLength(2));
    data
      ..say('Lunch 18 Maybank')
      ..say('Rice 30 Maybank');
    await tester.pumpAndSettle();
    expect(data.family.book.entries, hasLength(3));
    await shot(tester, 'o2-chat');
    // What is in the big number, a tap away. Around it is still the history.
    await tap(tester, find.byTooltip('Private and shared'));
    expect(find.text('RM 518.50'), findsOneWidget);
    expect(find.text('RM 1,540'), findsOneWidget);
    await shot(tester, 'o2-parts');
    await tap(tester, find.byTooltip('Close'));
    await tap(tester, find.byType(MoneyText));
    expect(find.text('December'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    await tap(tester, 'All categories');
    await shot(tester, 'o3-categories');
    await tap(tester, 'Fun');
    await tap(tester, 'Shared');
    expect(find.text('What you spent before stays private.'), findsOneWidget);
    await shot(tester, 'o4-share');
    await tap(tester, 'My past one too');
    await tap(tester, 'Save budget');
    expect(find.text('Fun is shared now'), findsWidgets);
    expect(data.family.book.entries, hasLength(4));
    await tap(tester, 'Undo');
    expect(data.family.book.entries, hasLength(3));

    // Hers is in it, so it can't be taken from her.
    await tap(tester, 'Groceries');
    expect(find.textContaining('Aina has spends in it too'), findsOneWidget);
    await shot(tester, 'o5-stays-shared');
    await tap(tester, 'Private');
    await tap(tester, 'Save budget');
    expect(data.family.book.budget('groceries'), isNotNull);
    await tap(tester, find.byTooltip('Close'));

    await tap(tester, 'Savings');
    await shot(tester, 'o6-savings');
    await tap(tester, 'New phone');
    await tap(tester, 'Edit goal');
    await shot(tester, 'o7-jar');
    await tap(tester, 'Shared');
    await tap(tester, 'Save goal');
    expect(data.family.book.jars, hasLength(2));
    expect(
      data.book.saved(data.book.jars.firstWhere((j) => j.id == 'phone')),
      60000,
    );
    await close(tester);
  });

  testWidgets('a held category shows its mark beside the delete button', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'OK');
    data.addBudget('Transport and parking', sen: 20000, share: true);
    await tap(tester, 'All categories');
    await shot(tester, 'h0-rest');
    for (final name in ['Bills', 'Groceries', 'Transport and parking']) {
      final card = find
          .ancestor(of: find.text(name).first, matching: find.byType(Stack))
          .last;
      final height = tester.getSize(card).height;
      await tester.longPress(find.text(name).first);
      await tester.pumpAndSettle();
      await shot(tester, 'h-$name');
      final cross = find
          .descendant(
            of: find.byType(BudgetTiles),
            matching: find.byIcon(Icons.close_rounded),
          )
          .hitTestable();
      final dot = tester.getRect(cross).inflate(3);
      final mark = find.descendant(
        of: find
            .ancestor(of: find.text(name).first, matching: find.byType(Row))
            .first,
        matching: find.byType(SharedMark),
      );
      expect(tester.getRect(mark).overlaps(dot), isFalse, reason: name);
      expect(tester.getSize(card).height, height);
      // The first tap only lets go.
      await tap(tester, name);
      expect(cross, findsNothing);
    }
    await close(tester);
  });

  testWidgets('Settings has a name for each group', (tester) async {
    await open(tester);
    await tap(tester, 'OK');
    await tap(tester, find.bySemanticsLabel('Settings'));
    for (final name in ['General', 'Family', 'Backup', 'Help']) {
      expect(find.text(name), findsOneWidget);
    }
    await shot(tester, 's1-settings');
    await tap(tester, 'Your family');
    for (final name in ['Sharing', 'Members', 'Recovery']) {
      expect(find.text(name), findsOneWidget);
    }
    await close(tester);
  });

  testWidgets('the same in Malay, and dark', (tester) async {
    await open(
      tester,
      settings: const [Setting('language', 'ms'), Setting('mode', 'dark')],
    );
    expect(tester.takeException(), isNull);
    await shot(tester, 'o8-malay');
    await tap(tester, 'OK');
    await tap(tester, 'Semua kategori');
    await shot(tester, 'o9-malay');
    await close(tester);
  });
}
