import 'dart:convert';

import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// A file that opens but doesn't add up must not take the place of good
/// records, and every file the app can make must come back.
void main() {
  late Controller c;
  late Store store;
  late String bank, later;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    store = Store(NativeDatabase.memory());
    c = Controller(store, clock: () => DateTime(2026, 12, 26, 14));
    await c.load();
    c.setUpUsual(
      [(name: 'Bank', sen: 500000)],
      later: [(name: 'Plan', sen: 1000)],
    );
    bank = c.wallets.first.id;
    later = c.wallets.last.id;
    c.spend(sen: 100, name: 'Cinema', budget: 'fun', wallet: bank);
    c.addDebt(person: 'Ali', sen: 400, owedToMe: true, wallet: bank);
    c.payDebt(c.personal.debts.first, 100, bank);
    c.addDebt(person: 'Abu', sen: 300, owedToMe: false, wallet: bank);
    c.payDebt(c.personal.debts.last, 50, bank);
    c.saveJar('Trip', 5000);
    c.pour(c.personal.jars.single, 700, bank);
    c.takeOut(c.personal.jars.single, 200, bank);
    // 1 of these 11 ringgit is above what is owed.
    c.payLater(c.personal.wallet(later)!, 1100, bank);
    await c.saved;
  });
  tearDown(() => store.close());

  String file() => encodeBackup(c.personal.items, c.now);
  String changed(String kind, void Function(Map<String, Object?>) change) {
    final root = jsonDecode(file()) as Map<String, Object?>;
    final rows = (root['items']! as List).cast<Map<String, Object?>>();
    final data = [for (final r in rows) r['data']! as Map<String, Object?>];
    change(data.firstWhere((d) => d['kind'] == kind));
    return jsonEncode(root);
  }

  test('each kind of record needs what it is about', () {
    for (final (kind, key) in [
      (Kind.spend, 'budget'),
      (Kind.lend, 'debt'),
      (Kind.borrow, 'debt'),
      (Kind.paidBack, 'debt'),
      (Kind.payBack, 'debt'),
      (Kind.save, 'jar'),
      (Kind.unsave, 'jar'),
      (Kind.move, 'to'),
    ]) {
      expect(
        () => decodeBackup(changed(kind.name, (d) => d.remove(key))),
        throwsFormatException,
        reason: kind.name,
      );
    }
  });

  test('an extra is part of a payment', () {
    String extra(int sen, {String kind = 'move'}) =>
        changed(kind, (d) => d['extra'] = sen);
    for (final sen in [0, 100, 1100]) {
      expect(decodeBackup(extra(sen)), isNotEmpty, reason: '$sen');
    }
    for (final file in [extra(-1), extra(1101), extra(10, kind: 'spend')]) {
      expect(() => decodeBackup(file), throwsFormatException);
    }
  });

  test('a wallet that is no longer pay later comes back', () {
    c.saveWallet('Plan', edit: c.personal.wallet(later), later: false);
    expect(c.personal.wallet(later)!.later, isFalse);
    expect(decodeBackup(file()), hasLength(c.personal.items.length));
  });

  test('a file without the setup mark still opens the records', () async {
    final root = jsonDecode(file()) as Map<String, Object?>;
    (root['items']! as List).removeWhere((r) => (r as Map)['id'] == 'ready');
    final before = c.personal.balance(bank);
    await c.replaceAll(decodeBackup(jsonEncode(root)));
    expect(c.ready, isTrue);
    final again = Controller(store);
    await again.load();
    expect(again.ready, isTrue);
    expect(again.personal.balance(bank), before);

    await c.eraseAll();
    expect(c.ready, isFalse);
  });
}
