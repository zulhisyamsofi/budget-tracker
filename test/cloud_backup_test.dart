import 'dart:convert';
import 'dart:io';

import 'package:budget_tracker/data/cloud_backup.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/family/service.dart';
import 'package:budget_tracker/data/family/vault.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/nudges.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'family_test.dart' show Line, config;
import 'usual.dart';

/// The automatic backup, against the Firebase emulators with the real rules.
class Phone {
  Phone([Store? store]) : store = store ?? Store(NativeDatabase.memory()) {
    data = Controller(
      this.store,
      clock: () => time,
      config: config,
      client: line,
    );
  }
  final Store store;
  final line = Line();
  late final Controller data;
  var time = DateTime(2026, 12, 23, 14);

  String get bank => data.wallets.first.id;
  void lunch(int sen) =>
      data.spend(sen: sen, name: 'Lunch', budget: 'eating', wallet: bank);
}

Matcher problem(String text) => throwsA(
  isA<BackupProblem>().having((p) => p.message, 'message', contains(text)),
);

Matcher refused = throwsA(
  isA<ServiceError>().having((e) => e.trouble, 'trouble', Trouble.denied),
);

void main() {
  if (Platform.environment['FIRESTORE_EMULATOR_HOST'] == null) {
    test('automatic backup', () {}, skip: 'Needs the Firebase emulators');
    return;
  }
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<Phone> phone({bool set = true, Store? store}) async {
    final p = Phone(store);
    addTearDown(p.data.dispose);
    await p.data.load();
    if (set) p.data.setUpUsual([(name: 'Bank', sen: 100000)]);
    return p;
  }

  /// Finds the newest copy, or the one at [index], and restores it.
  Future<bool> restore(Phone p, String code, [int index = 0]) async {
    final found = await p.data.backup.find(code);
    final copy = await p.data.backup.open(found, found.copies[index]);
    return p.data.restore(found, copy);
  }

  List<Object?> records(Phone p) => [
    for (final i in p.data.personal.items) [i.table, i.id, i.toJson()],
  ];

  test('a new phone gets everything back with only the code', () async {
    final a = await phone();
    a.lunch(1234);
    await a.data.backup.turnOn();
    expect(a.data.backup.on, isTrue);
    expect(a.data.backup.behind, isFalse);
    expect(a.line.sent.join(), isNot(contains('Lunch')));
    a.lunch(777);
    expect(a.data.backup.behind, isTrue);
    await a.data.backup.send();
    expect(a.data.backup.behind, isFalse);

    final code = (await a.data.backup.code())!;
    final b = await phone(set: false);
    expect(await restore(b, 'Budget Tracker backup code: $code'), isTrue);
    expect(records(b), records(a));
    expect(b.data.ready, isTrue);
    expect(b.data.backup.codeKept, isTrue);
    await b.data.backup.send();

    // The old phone is told once, and can't touch the copies any more.
    a.lunch(1);
    await a.data.backup.send();
    expect(a.data.backup.on, isFalse);
    expect(a.data.problem, contains('another phone'));
    // The new one goes on.
    b.lunch(500);
    await b.data.backup.send();
    expect(b.data.backup.trouble, isNull);
    expect(b.data.backup.behind, isFalse);
  });

  test('keeps the last seven days with changes', () async {
    final a = await phone();
    await a.data.backup.turnOn();
    for (var day = 1; day <= 9; day++) {
      a.time = DateTime(2027, 1, day * 2);
      a.lunch(day);
      await a.data.backup.send();
      a.lunch(day * 100);
      await a.data.backup.send();
      expect(a.data.backup.trouble, isNull);
    }
    final b = await phone(set: false);
    final found = await b.data.backup.find((await a.data.backup.code())!);
    expect(found.copies, hasLength(7));
    // Three days back: days 1 to 6, two spends each.
    final copy = await b.data.backup.open(found, found.copies[3]);
    expect(copy.items.whereType<Entry>(), hasLength(12));
    await b.data.restore(found, copy);
    await b.data.backup.send();
    // The newer copies are still there, except the oldest.
    final after = await b.data.backup.find((await a.data.backup.code())!);
    expect(after.copies, hasLength(7));
    expect(after.copies[1].slot, found.copies.first.slot);
  });

  test(
    'a long history goes in parts and comes back whole',
    () async {
      final a = await phone();
      await a.data.replaceAll([
        ...a.data.personal.items,
        for (var i = 0; i < 26000; i++)
          Entry(
            Vault.hex(Vault.random(8)),
            kind: Kind.spend,
            sen: i,
            day: '2026-12-01',
            at: i * 7919,
            wallet: a.bank,
            label: 'Lunch ${Vault.hex(Vault.random(16))}',
            budget: 'eating',
          ),
      ]);
      await a.data.backup.turnOn();
      final b = await phone(set: false);
      final found = await b.data.backup.find((await a.data.backup.code())!);
      expect(found.copies.single.parts, greaterThan(1));
      await b.data.restore(
        found,
        await b.data.backup.open(found, found.copies.single),
      );
      expect(records(b), records(a));
      await b.data.backup.send();
      await b.data.backup.turnOff();
      await expectLater(
        a.data.backup.find((await a.data.backup.code())!),
        problem('no backup for this code'),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('offline: turning on fails cleanly, a later copy waits', () async {
    final a = await phone();
    a.line.cut = true;
    await expectLater(a.data.backup.turnOn(), problem('no connection'));
    expect(a.data.backup.on, isFalse);
    a.line.cut = false;
    await a.data.backup.turnOn();
    a.line.cut = true;
    a.lunch(500);
    await a.data.backup.send();
    expect(a.data.backup.trouble, Trouble.offline);
    await a.data.saved;

    // Still waiting after the app was closed.
    final again = await phone(set: false, store: a.store);
    expect(again.data.backup.behind, isTrue);
    await again.data.backup.send();
    expect(again.data.backup.behind, isFalse);
    final b = await phone(set: false);
    await restore(b, (await again.data.backup.code())!);
    expect(b.data.personal.entries.single.sen, 500);
  });

  test('turning off deletes the copies, erasing the phone does not', () async {
    final a = await phone();
    await a.data.backup.turnOn();
    final kept = (await a.data.backup.code())!;
    await a.data.eraseAll();
    expect(a.data.backup.on, isFalse);
    await restore(a, kept);
    expect(a.data.ready, isTrue);
    await a.data.backup.send();
    await a.data.backup.turnOff();
    expect(a.data.backup.on, isFalse);
    expect(a.data.ready, isTrue);
    await expectLater(a.data.backup.find(kept), problem('no backup'));
  });

  test('an owner comes back to the family with the same code', () async {
    final a = await phone();
    await a.data.backup.turnOn();
    await a.data.startFamily('Aisyah');
    expect(a.data.backup.behind, isTrue);
    await a.data.family.sync();
    a.data.shareBudget(a.data.book.budget('eating')!);
    a.lunch(4200);
    await a.data.family.sync();
    await a.data.backup.send();
    final b = await phone(set: false);
    expect(await restore(b, (await a.data.backup.code())!), isTrue);
    expect(b.data.family.inside, isTrue);
    expect(b.data.family.book.entries.single.sen, 4200);
    expect(b.data.book.entries.single.wallet, isNotEmpty);

    // Without a connection, nothing here changes before the family is back.
    final c = await phone();
    final found = await c.data.backup.find((await a.data.backup.code())!);
    final copy = await c.data.backup.open(found, found.copies.first);
    final before = records(c);
    c.line.cut = true;
    await expectLater(c.data.restore(found, copy), throwsException);
    expect(records(c), before);
  });

  test('wrong codes are explained', () async {
    final a = await phone();
    await expectLater(a.data.backup.find('hello'), problem('Check each'));
    await a.data.startFamily('Ben');
    await expectLater(
      a.data.backup.find((await a.data.family.recoveryCode())!),
      problem('family budget'),
    );
    await expectLater(
      a.data.backup.find(await Code.write(CodeType.backup, Vault.random(16))),
      problem('no backup for this code'),
    );
  });

  test(
    'the key is not in a backup file, and the offer can be declined',
    () async {
      final a = await phone();
      expect(a.data.asksForBackup, isFalse);
      for (var i = 0; i < 5; i++) {
        a.lunch(100);
      }
      expect(a.data.asksForBackup, isTrue);
      a.data.dontAskForBackup();
      expect(a.data.asksForBackup, isFalse);
      await a.data.backup.turnOn();
      expect(a.data.asksForBackup, isTrue); // Until the code is kept.
      await a.data.backup.keptCode();
      expect(a.data.asksForBackup, isFalse);
      final secret = (await a.store.loadBackup())['secret']! as String;
      expect(jsonEncode(records(a)), isNot(contains(secret)));
    },
  );

  test('the access rules refuse everything else', () async {
    final s = Service(config, client: Line(), onSignIn: (_, _) async {});
    final b = Vault.hex(Vault.random(16)), d = Vault.hex(Vault.random(16));
    Write copy(String slot, {String? by, String c = 'x', int n = 1}) =>
        Write.set('backups/$b/copies/$slot', {
          'c': c,
          'd': by ?? d,
          'n': n,
        }, stamp: 't');
    await expectLater(s.commit([copy('1')]), refused); // No owner yet.
    await s.commit([
      Write.set('backups/$b', {'d': d}),
      copy('1'),
      copy('7-9'),
    ]);
    await expectLater(s.commit([copy('8')]), refused);
    await expectLater(s.commit([copy('1-0')]), refused);
    await expectLater(s.commit([copy('1', by: 'z' * 32)]), refused);
    await expectLater(s.commit([copy('1', c: 'x' * 900001)]), refused);
    await expectLater(s.list('backups'), refused);
    await expectLater(
      s.commit([
        Write.set('backups/short', {'d': d}),
      ]),
      refused,
    );
  });
}
