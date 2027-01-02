import 'package:budget_tracker/data/book.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// A phone that is out of space now and then.
class FullStore extends Store {
  FullStore() : super(NativeDatabase.memory());

  /// How many of the next saves and reads go wrong, after [fine] good saves.
  int fine = 0, badWrites = 0, badLoads = 0;

  @override
  Future<void> write({
    Iterable<Item> put = const [],
    Iterable<Item> remove = const [],
    bool clear = false,
  }) async {
    if (fine > 0) {
      fine--;
    } else if (badWrites > 0) {
      badWrites--;
      throw StateError('No space');
    }
    await super.write(put: put, remove: remove, clear: clear);
  }

  @override
  Future<List<Item>> load() async {
    if (badLoads > 0) {
      badLoads--;
      throw StateError('No space');
    }
    return super.load();
  }
}

void main() {
  late FullStore store;
  late Controller c;
  late String bank, later;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    store = FullStore();
    c = Controller(store, clock: () => DateTime(2026, 12, 26, 14));
    await c.load();
    c.setUpUsual(
      [(name: 'Bank', sen: 5000)],
      later: [(name: 'Plan', sen: 1000)],
    );
    await c.saved;
    bank = c.wallets.first.id;
    later = c.wallets.last.id;
  });
  tearDown(() => store.close());

  List<int> sums(Book b) => [
    b.balance(bank),
    b.owedLater,
    b.spent('fun', '2026-12'),
  ];
  Future<List<int>> saved() async => sums(Book(await store.load()));

  void payBill() =>
      c.payLater(c.personal.wallet(later)!, 1100, bank, extraBudget: 'fun');

  for (final fine in [0, 1]) {
    test('paying a bill is saved whole or not at all, $fine', () async {
      store
        ..fine = fine
        ..badWrites = 1;
      payBill();
      await c.saved;
      expect(sums(c.personal), await saved());
      expect(await saved(), fine == 0 ? [5000, 1000, 0] : [3900, 0, 100]);
      expect(c.problem, fine == 0 ? isNotNull : isNull);
    });
  }

  test('undoing a paid bill is whole too', () async {
    final undo = c.payLater(
      c.personal.wallet(later)!,
      1100,
      bank,
      extraBudget: 'fun',
    );
    await c.saved;
    expect(await saved(), [3900, 0, 100]);
    store.badWrites = 1;
    undo();
    await c.saved;
    expect(await saved(), [3900, 0, 100]);
    expect(sums(c.personal), await saved());
    undo();
    await c.saved;
    expect(await saved(), [5000, 1000, 0]);
    expect(sums(c.personal), await saved());
  });

  test('a save right after a failed one takes it along', () async {
    store.badWrites = 1;
    c.income(10, bank);
    c.income(20, bank);
    await c.saved;
    expect(c.personal.balance(bank), 5030);
    expect((await saved()).first, 5030);
    expect(c.problem, isNull);
  });

  test('when nothing can be saved, the screen shows what was', () async {
    store.badWrites = 9;
    c.income(10, bank);
    c.income(20, bank);
    await c.saved;
    expect(c.problem, isNotNull);
    expect(c.personal.balance(bank), 5000);
    store.badWrites = 0;
    c.income(40, bank);
    await c.saved;
    expect(c.personal.balance(bank), 5040);
    expect((await saved()).first, 5040);
  });

  test('saving goes on after the records could not be read back', () async {
    store
      ..badWrites = 1
      ..badLoads = 1;
    c.income(10, bank);
    await c.saved.catchError((_) {});
    expect(c.problem, isNotNull);
    c.income(20, bank);
    await c.saved.catchError((_) {});
    expect((await saved()).first, 5020);
    expect(c.personal.balance(bank), 5020);
  });
}
