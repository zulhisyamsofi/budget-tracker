import 'package:flutter/foundation.dart';

import 'book.dart';
import 'models.dart';
import 'spend_parser.dart';
import 'store.dart';

typedef Undo = void Function();

const starterBudgets = {
  'groceries': 'Groceries',
  'eating': 'Eating out',
  'transport': 'Transport',
  billsBudget: 'Bills',
  'fun': 'Fun',
  'health': 'Health',
};

/// Changes the [Book] and saves each change.
class Controller extends ChangeNotifier {
  Controller(this._store, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Store _store;
  final DateTime Function() _clock;
  Future<void> _saving = Future.value();
  Book book = Book(const []);

  /// Set when a save failed. The screen shows it until it is read.
  String? problem;

  DateTime get now => _clock();
  String get today => dayKey(now);
  String get month => Book.monthOf(now);
  bool get ready => book.settings['ready'] == '1' && book.wallets.isNotEmpty;

  /// Completes once everything so far is saved.
  Future<void> get saved => _saving;

  Future<void> load() async {
    book = Book(await _store.load());
    notifyListeners();
  }

  Undo _commit({List<Item> put = const [], List<Item> remove = const []}) {
    String key(Item i) => '${i.table} ${i.id}';
    final all = {for (final i in book.items) key(i): i};
    final before = [
      for (final i in [...put, ...remove]) ?all[key(i)],
    ];
    final added = [
      for (final i in put)
        if (!all.containsKey(key(i))) i,
    ];
    for (final i in remove) {
      all.remove(key(i));
    }
    for (final i in put) {
      all[key(i)] = i;
    }
    book = Book(all.values);
    _save(() => _store.write(put: put, remove: remove));
    notifyListeners();
    return () => _commit(put: before, remove: added);
  }

  void _save(Future<void> Function() write) {
    _saving = _saving.then((_) async {
      try {
        await write();
      } catch (_) {
        problem = 'That could not be saved. Check your free space.';
        book = Book(await _store.load());
        notifyListeners();
      }
    });
  }

  void setUp(List<({String name, int sen})> wallets) => _commit(
    put: [
      for (final w in wallets) Wallet(newId(), name: w.name, opening: w.sen),
      for (final MapEntry(:key, :value) in starterBudgets.entries)
        Budget(key, name: value),
      const Setting('ready', '1'),
    ],
  );

  void set(String key, String value) => _commit(put: [Setting(key, value)]);

  /// Adds a spend, or replaces [edit]. A new bill name is remembered.
  Undo spend({
    required int sen,
    required String name,
    required String budget,
    required String wallet,
    String? day,
    Entry? edit,
  }) {
    var label = name.trim();
    Bill? bill;
    final put = <Item>[];
    if (budget == billsBudget) {
      bill = book.bills
          .where((b) => b.name.toLowerCase() == label.toLowerCase())
          .firstOrNull;
      if (bill == null) put.add(bill = Bill(newId(), name: label));
      label = bill.name;
    }
    put.add(
      Entry(
        edit?.id ?? newId(),
        kind: Kind.spend,
        sen: sen,
        day: day ?? edit?.day ?? today,
        at: edit?.at ?? now.millisecondsSinceEpoch,
        wallet: wallet,
        label: label,
        budget: budget,
        bill: bill?.id,
      ),
    );
    return _commit(put: put);
  }

  Entry _entry(
    Kind kind,
    int sen,
    String wallet, {
    String? debt,
    String? jar,
  }) => Entry(
    newId(),
    kind: kind,
    sen: sen,
    day: today,
    at: now.millisecondsSinceEpoch,
    wallet: wallet,
    debt: debt,
    jar: jar,
  );

  Undo income(int sen, String wallet) =>
      _commit(put: [_entry(Kind.income, sen, wallet)]);

  Undo saveWallet(String name, {int? opening, Wallet? edit}) => _commit(
    put: [
      Wallet(
        edit?.id ?? newId(),
        name: name.trim(),
        opening: opening ?? edit?.opening ?? 0,
      ),
    ],
  );

  bool canRemove(Wallet wallet) =>
      book.wallets.length > 1 &&
      !book.entries.any((e) => e.wallet == wallet.id);

  Undo removeWallet(Wallet wallet) => _commit(remove: [wallet]);

  Undo addDebt({
    required String person,
    required int sen,
    required bool owedToMe,
    required String wallet,
  }) {
    final debt = Debt(newId(), person: person.trim(), owedToMe: owedToMe);
    return _commit(
      put: [
        debt,
        _entry(owedToMe ? Kind.lend : Kind.borrow, sen, wallet, debt: debt.id),
      ],
    );
  }

  Undo payDebt(Debt debt, int sen, String wallet) => _commit(
    put: [
      _entry(
        debt.owedToMe ? Kind.paidBack : Kind.payBack,
        sen,
        wallet,
        debt: debt.id,
      ),
    ],
  );

  /// Takes back an entry. Removing the start of a debt removes the whole debt.
  Undo removeEntry(Entry entry) {
    if (entry.kind == Kind.lend || entry.kind == Kind.borrow) {
      return _commit(
        remove: [
          ...book.debts.where((d) => d.id == entry.debt),
          ...book.entries.where((e) => e.debt == entry.debt),
        ],
      );
    }
    return _commit(remove: [entry]);
  }

  /// Adds a jar, or changes [edit].
  Undo saveJar(String name, int target, {Jar? edit}) => _commit(
    put: [Jar(edit?.id ?? newId(), name: name.trim(), target: target)],
  );

  Undo finishJar(Jar jar) => _commit(
    put: [Jar(jar.id, name: jar.name, target: jar.target, done: true)],
  );

  Undo pour(Jar jar, int sen, String wallet) =>
      _commit(put: [_entry(Kind.save, sen, wallet, jar: jar.id)]);
  Undo takeOut(Jar jar, int sen, String wallet) =>
      _commit(put: [_entry(Kind.unsave, sen, wallet, jar: jar.id)]);

  Undo saveBudget(Budget budget, {required String name, required int sen}) =>
      _commit(
        put: [Budget(budget.id, name: name.trim(), monthly: sen)],
      );

  Undo saveBudgets(Map<String, int> amounts) => _commit(
    put: [
      for (final b in book.budgets)
        if (amounts[b.id] case final sen?)
          Budget(b.id, name: b.name, monthly: sen),
    ],
  );

  /// Forgets the name only. What was spent on it stays.
  Undo forgetBill(Bill bill) => _commit(
    put: [
      for (final e in book.entries)
        if (e.bill == bill.id)
          Entry(
            e.id,
            kind: e.kind,
            sen: e.sen,
            day: e.day,
            at: e.at,
            wallet: e.wallet,
            label: e.label,
            budget: e.budget,
          ),
    ],
    remove: [bill],
  );

  /// Swaps everything for a checked backup.
  Future<void> replaceAll(List<Item> items) async {
    await _saving;
    await _store.write(put: items, clear: true);
    book = Book(items);
    notifyListeners();
  }

  Future<void> eraseAll() => replaceAll(const []);
}
