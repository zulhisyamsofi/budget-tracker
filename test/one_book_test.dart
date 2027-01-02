import 'dart:convert';
import 'dart:io';

import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/bills.dart';
import 'package:budget_tracker/data/book.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/colours.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/family/config.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/recap.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Private and shared records on one screen. These phones are in a family and
/// offline, so nothing here needs the emulators.
class NoLine extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      throw const SocketException('No connection');
}

Entry paid(
  String id,
  int sen, {
  String label = 'Rice',
  String? budget = 'groceries',
  String wallet = '',
  String day = '2026-12-20',
  String? by,
  String? bill,
  String? jar,
  Kind kind = Kind.spend,
}) => Entry(
  id,
  kind: kind,
  sen: sen,
  day: day,
  at: parseDay(day).millisecondsSinceEpoch + id.hashCode % 1000,
  wallet: wallet,
  label: label,
  budget: budget,
  by: by,
  bill: bill,
  jar: jar,
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Store store;
  late Controller c;
  var now = DateTime(2026, 12, 23, 14);

  Future<Controller> open() async {
    c = Controller(
      store,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
      config: const ServiceConfig(project: 'demo', apiKey: 'x'),
      client: NoLine(),
    );
    addTearDown(c.dispose);
    await c.load();
    return c;
  }

  /// A phone as 0.33.0 left it, with these records on its two sides.
  Future<Controller> phone({
    List<Item> own = const [],
    List<Item> ours = const [],
    bool starters = true,
  }) async {
    now = DateTime(2026, 12, 23, 14);
    store = Store(NativeDatabase.memory());
    final start = starters
        ? [
            for (final MapEntry(:key, :value) in starterBudgets.entries)
              Budget(key, name: value),
          ]
        : <Budget>[];
    List<Item> merged(List<Item> over) => [
      for (final b in start)
        over.whereType<Budget>().where((i) => i.id == b.id).firstOrNull ?? b,
      for (final i in over)
        if (i is! Budget || !start.any((b) => b.id == i.id)) i,
    ];
    await store.write(
      put: [
        const Wallet(
          'w',
          name: 'Maybank',
          opening: 100000,
          since: '2026-12-01',
        ),
        const Wallet('cash', name: 'Cash', opening: 5000, since: '2026-12-01'),
        const Setting('ready', '1'),
        const Setting('language', 'en'),
        const Setting('space', 'family'),
        ...merged(own),
      ],
    );
    await store.writeFamily(
      rows: [
        for (final i in [
          const Member('me', name: 'Hisyam'),
          const Member('her', name: 'Aina'),
          ...merged(ours),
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
    return open();
  }

  /// What the family gets, by record, as text.
  Map<String, String> sent() => {
    for (final i in c.family.book.items)
      '${i.table} ${i.id}': jsonEncode(i.toJson()),
  };

  String view() =>
      c.book.budgets.map((b) => '${b.name}${b.shared ? '*' : ''}').join(', ');

  /// Everything on screen is the same after opening the app again, and the
  /// backup of it is a good one.
  Future<void> check() async {
    await c.saved;
    String all(Book b) => ([
      for (final i in b.items)
        if (i is! Setting) '${i.table} ${i.id} ${jsonEncode(i.toJson())}',
      for (final h in b.hidden) 'hidden ${h.id}',
    ]..sort()).join('\n');
    final before = all(c.book), shown = view();
    expect(decodeBackup(encodeBackup(c.personal.items, now)), isNotEmpty);
    expect(c.family.book.entries.every((e) => e.wallet.isEmpty), isTrue);
    for (final text in sent().values) {
      expect(text, isNot(contains('wallet')));
      expect(text.toLowerCase(), isNot(contains('maybank')));
      expect(text, isNot(contains('"past"')));
      expect(text, isNot(contains('~')));
    }
    await open();
    expect(all(c.book), before);
    expect(view(), shown);
  }

  test('both sides of an old phone come together, with nothing lost', () async {
    await phone(
      own: [
        const Budget('groceries', name: 'Groceries', monthly: 30000),
        const Budget('fun', name: 'Fun', monthly: 10000),
        paid('p1', 1000, wallet: 'w'),
        paid('p2', 2000, budget: 'fun', label: 'Movie', wallet: 'w'),
        const Entry(
          'f1',
          kind: Kind.toFamily,
          sen: 4000,
          day: '2026-12-21',
          at: 5,
          wallet: 'w',
          label: 'Fish',
        ),
        const Setting(
          'waiting',
          '[{"text":"Blah 5","day":"2026-12-22","at":20}]',
        ),
        const Setting(
          'waitingFamily',
          '[{"text":"Foo 6","day":"2026-12-22","at":10}]',
        ),
      ],
      ours: [
        const Budget('groceries', name: 'Groceries', monthly: 90000),
        const Budget('health', name: 'Health', monthly: 5000),
        paid('f1', 4000, label: 'Fish', by: 'me'),
        paid('f2', 500, label: 'Milk', by: 'her'),
      ],
    );
    expect(
      view(),
      'Groceries (Shared)*, Groceries (Private), Eating out, Transport, '
      'Bills, Fun, Health*',
    );
    expect(c.book.entries.map((e) => e.id).toSet(), {'p1', 'p2', 'f1', 'f2'});
    expect(c.book.entries.firstWhere((e) => e.id == 'f1').wallet, 'w');
    expect(c.book.balance('w'), c.personal.balance('w'));
    expect(c.personal.balance('w'), 100000 - 7000);
    expect(c.book.spent('groceries', '2026-12'), 4500);
    expect(c.book.spent('~groceries', '2026-12'), 1000);
    // The big number counts both.
    expect(c.book.leftTotal('2026-12'), 90000 + 30000 + 10000 + 5000 - 7500);
    expect(c.waiting.map((w) => w.text), ['Foo 6', 'Blah 5']);
    expect(c.settings.containsKey('waitingFamily'), isFalse);
    expect(c.newlyOne, isTrue);
    expect(c.joining, isFalse);
    expect(coloursOf(c.book.budgets).values.toSet(), hasLength(7));
    // Nothing private was shared by opening the app.
    expect(c.family.unsent, isFalse);
    c.sawOne();
    await check();
    expect(c.newlyOne, isFalse);
  });

  test('the family never gets the wallet', () async {
    await phone(
      ours: const [Budget('groceries', name: 'Groceries', monthly: 90000)],
    );
    c.saveWallet('Maybank Savings');
    final bank = c.wallets.last.id;
    for (final (text, name, wallet) in [
      ('rice 18 cash', 'Rice', 'cash'),
      ('cash rice 18', 'Rice', 'cash'),
      ('Rice 18 Maybank', 'Rice', 'w'),
      ('rice maybank savings 18', 'Rice', bank),
      ('rice 18 paid with my Maybank yesterday', 'Rice', 'w'),
      ('Groceries 18 CIMB', 'Groceries', null),
    ]) {
      c.say(text);
      final e = c.book.entries.reduce((a, b) => a.at > b.at ? a : b);
      expect(c.family.book.budget(e.budget!), isNotNull, reason: text);
      if (wallet != null) expect((e.label, e.wallet), (name, wallet));
      final sent = jsonEncode(c.family.find(e)!.toJson()).toLowerCase();
      for (final word in ['cash', 'maybank', 'cimb', 'savings', bank]) {
        expect(sent, isNot(contains(word)), reason: text);
      }
    }
  });

  test('a spend goes where its category is', () async {
    await phone(
      own: const [Budget('fun', name: 'Fun', monthly: 10000)],
      ours: const [Budget('groceries', name: 'Groceries', monthly: 90000)],
    );
    c.say('Movie 20 maybank');
    c.say('Rice 30 maybank');
    c.say('Salary 500 maybank');
    expect(c.family.book.entries.single.label, 'Rice');
    expect(c.personal.entries.map((e) => e.kind), [
      Kind.spend,
      Kind.toFamily,
      Kind.income,
    ]);
    // The name of a wallet stays out of what is shared, wherever it is.
    c.spend(
      sen: 100,
      name: 'Maybank sugar',
      budget: 'groceries',
      wallet: 'cash',
    );
    expect(c.family.book.entries.last.label, 'Sugar');
    await check();
  });

  test('two with one name: it asks, and then remembers', () async {
    await phone(
      own: const [Budget('fun', name: 'Fun', monthly: 10000)],
      ours: const [Budget('fun', name: 'Fun', monthly: 20000)],
    );
    c.say('Movie 20');
    expect(c.book.entries, isEmpty);
    expect(c.readWaiting(c.waiting.single).either, ['fun', '~fun']);
    c.answer(0, '~fun');
    expect(c.personal.entries.single.budget, 'fun');
    expect(c.family.book.entries, isEmpty);
    c.say('Movie 5');
    expect(c.personal.entries, hasLength(2));
    await check();
  });

  test('a category moves over and back, with Undo', () async {
    await phone(
      own: [
        const Budget('pets', name: 'Pets', monthly: 10000),
        paid('p1', 1000, budget: 'pets', wallet: 'w', label: 'Cat food'),
        paid('p2', 300, budget: 'pets', wallet: 'cash', label: 'Maybank toy'),
      ],
    );
    final pets = c.book.budget('pets')!;
    final wallets = [for (final w in c.wallets) c.personal.balance(w.id)];
    void same() =>
        expect([for (final w in c.wallets) c.personal.balance(w.id)], wallets);

    // Only what is new.
    var moved = c.shareBudget(pets);
    expect(moved.id, 'pets');
    expect(c.family.book.entries, isEmpty);
    expect(c.family.book.budget('pets')!.monthly, 10000);
    expect(c.book.budgets.where((b) => b.plainName == 'Pets'), hasLength(1));
    expect(c.book.spent('pets', '2026-12'), 0);
    expect(c.book.entries, hasLength(2));
    expect(c.book.budget(c.book.entries.first.budget)!.name, 'Pets');
    same();
    await check();
    c.say('Cat food 7');
    expect(c.family.book.entries.single.sen, 700);
    c.say('undo');

    // Back, and the spends are together again.
    c.keepBudget(c.book.budget('pets')!);
    expect(c.family.book.budget('pets'), isNull);
    expect(c.book.spent('pets', '2026-12'), 1300);
    same();
    await check();

    // All of it, without the wallets.
    moved = c.shareBudget(c.book.budget('pets')!, past: true);
    expect(c.family.book.entries.map((e) => e.label).toSet(), {
      'Cat food',
      'Toy',
    });
    expect(c.personal.budget('pets'), isNull);
    expect(c.book.spent('pets', '2026-12'), 1300);
    same();
    final undo = moved.undo;
    undo();
    expect(c.family.book.entries, isEmpty);
    expect(c.personal.entries.map((e) => e.kind).toSet(), {Kind.spend});
    same();
    c.shareBudget(c.book.budget('pets')!, past: true);
    await check();
    c.keepBudget(c.book.budget('pets')!);
    expect(c.personal.entries.map((e) => e.label).toSet(), {
      'Cat food',
      'Maybank toy',
    });
    same();
    await check();
  });

  test('one that someone else uses can’t be taken away', () async {
    await phone(
      ours: [
        paid('f1', 100, by: 'her'),
        const Jar('j', name: 'Trip', target: 5),
      ],
    );
    expect(c.alsoUsedBy(c.book.budget('groceries')!), 'her');
    expect(c.alsoUsedBy(c.book.jars.single), isNull);
  });

  test('a private one joins the shared one of the same name', () async {
    await phone(
      own: [
        const Budget('mine', name: 'Pets', monthly: 10000),
        paid('p1', 1000, budget: 'mine', wallet: 'w'),
        // This has the id that the shared one has.
        const Budget('pets', name: 'Games', monthly: 700),
        paid('p2', 200, budget: 'pets', wallet: 'w', label: 'Chess'),
      ],
      ours: const [Budget('pets', name: 'Pets', monthly: 20000)],
    );
    final own = c.book.budgets.firstWhere((b) => b.name == 'Pets (Private)');
    c.shareBudget(own);
    expect(view(), contains('Pets*'));
    expect(view(), contains('Games'));
    expect(view(), isNot(contains('(')));
    expect(c.family.book.budget('pets')!.monthly, 20000);
    expect(c.family.book.entries, isEmpty);
    final games = c.book.budgets.firstWhere((b) => b.name == 'Games');
    expect(c.book.spent(games.id, '2026-12'), 200);
    expect(c.book.entries, hasLength(2));
    await check();
  });

  test('bills keep their name and stay paid', () async {
    await phone(
      own: [
        const Budget('bills', name: 'Bills', monthly: 20000),
        const Bill('b1', name: 'TNB'),
        paid(
          'p1',
          9000,
          budget: 'bills',
          bill: 'b1',
          label: 'TNB',
          wallet: 'w',
          day: '2026-11-20',
        ),
      ],
    );
    expect(c.billsToPay.single.bill.name, 'TNB');
    c.shareBudget(c.book.budgets.firstWhere((b) => b.name == 'Bills'));
    // A name that was never shared stays private until it is paid there.
    expect(c.family.book.bills, isEmpty);
    expect(c.billsToPay.single.bill.name, 'TNB');
    c.payBill(c.billsToPay.single.bill);
    expect(c.family.book.entries.single.bill, 'b1');
    expect(c.billsToPay, isEmpty);
    await check();
    c.keepBudget(c.book.budget('bills')!);
    expect(c.family.book.bills, isEmpty);
    expect(c.personal.entries.map((e) => e.bill), ['b1', 'b1']);
    await check();
  });

  test('a jar moves with all that is in it', () async {
    await phone(own: const [Jar('j', name: 'Trip', target: 50000)]);
    c.pour(c.book.jars.single, 3000, 'w');
    c.shareJar(c.book.jars.single);
    expect(c.family.book.saved(c.family.book.jars.single), 3000);
    expect(c.personal.jars, isEmpty);
    expect(c.personal.balance('w'), 97000);
    await check();
    c.pour(c.book.jars.single, 500, 'cash');
    c.keepJar(c.book.jars.single);
    expect(c.family.book.jars, isEmpty);
    expect(c.family.book.entries, isEmpty);
    expect(c.book.saved(c.book.jars.single), 3500);
    expect(c.personal.balance('cash'), 4500);
    await check();
  });

  test('moving one spend moves it between private and shared', () async {
    await phone(
      own: const [Budget('fun', name: 'Fun', monthly: 10000)],
      ours: [
        const Budget('groceries', name: 'Groceries', monthly: 90000),
        // From before this phone was lost: no wallet here paid for it.
        paid('old', 2000, by: 'me', label: 'Old rice', day: '2026-12-10'),
      ],
    );
    c.say('Rice 30');
    final rice = c.mySpends.first;
    c.recategorise(rice, 'fun');
    expect(c.family.book.entries.map((e) => e.id), ['old']);
    expect(c.personal.entries.single.kind, Kind.spend);
    c.say('undo');
    expect(c.family.book.entries, hasLength(2));
    expect(c.personal.entries.single.kind, Kind.toFamily);
    final before = [
      for (final d in ['2026-12-05', '2026-12-10', '2026-12-22'])
        c.personal.balanceOn(c.wallets.first, d),
    ];
    c.recategorise(c.book.entries.firstWhere((e) => e.id == 'old'), 'fun');
    expect(c.personal.entries.any((e) => e.id == 'old'), isTrue);
    // The wallet never paid for it, and doesn't now.
    expect([
      for (final d in ['2026-12-05', '2026-12-10', '2026-12-22'])
        c.personal.balanceOn(c.wallets.first, d),
    ], before);
    await check();
  });

  test('deleting on either side leaves the other one alone', () async {
    await phone(
      own: [
        const Budget('fun', name: 'Fun', monthly: 10000),
        paid('p1', 1000, budget: 'fun', wallet: 'w', label: 'Movie'),
      ],
      ours: [
        const Budget('pets', name: 'Pets', monthly: 20000),
        const Budget('groceries', name: 'Groceries', monthly: 90000),
        paid('f1', 4000, budget: 'pets', label: 'Fish', by: 'me'),
        paid('f2', 700, budget: 'pets', label: 'Shoes', by: 'her'),
      ],
    );
    String? named(String label) => c.book
        .budget(c.book.entries.firstWhere((e) => e.label == label).budget)
        ?.name;
    final own = jsonEncode([for (final i in c.personal.entries) i.toJson()]);

    // A shared one: everyone's records keep its name, and nothing comes home.
    final undo = c.removeBudget(c.book.budget('pets')!);
    expect(view(), isNot(contains('Pets')));
    expect((named('Fish'), named('Shoes')), ('Pets', 'Pets'));
    expect(c.family.book.budget('pets')!.gone, isTrue);
    expect(c.family.book.entries, hasLength(2));
    expect(jsonEncode([for (final i in c.personal.entries) i.toJson()]), own);
    undo();
    expect(view(), contains('Pets'));
    await check();
    c.removeBudget(c.book.budget('pets')!);

    // The same name again is private until it is set to Shared.
    final again = c.addBudget('Pets');
    expect(c.isShared(c.book.budget(again.id)!), isFalse);
    expect(c.family.book.budget('pets')!.gone, isTrue);
    again.undo();
    c.addBudget('Pets', share: true);
    expect(c.family.book.budget('pets')!.gone, isFalse);
    c.removeBudget(c.book.budget('pets')!);

    // A private one. The family's unused one does not take its place.
    for (final name in ['Fun', 'Health']) {
      c.removeBudget(c.book.budgets.firstWhere((b) => b.name == name));
      expect(view(), isNot(contains(name)));
    }
    expect(named('Movie'), 'Fun');
    expect(c.family.book.budget('fun')!.gone, isFalse);
    await check();

    await c.family.onLeaving!();
    await c.family.erase();
    expect(named('Movie'), 'Fun');
    await check();
  });

  test('the big number has a private and a shared part', () async {
    await phone(
      own: [
        const Budget('fun', name: 'Fun', monthly: 10000),
        const Budget('pets', name: 'Pets', monthly: 5000),
        paid('p1', 1000, budget: 'fun', wallet: 'w'),
        paid('p2', 700, budget: 'pets', wallet: 'w'),
        paid('p3', 200, budget: 'health', wallet: 'w'),
      ],
      ours: [
        const Budget('groceries', name: 'Groceries', monthly: 90000),
        const Budget('trips', name: 'Trips', monthly: 20000),
        paid('f1', 3000, by: 'her'),
        paid('f2', 500, budget: 'trips', by: 'me'),
      ],
    );
    void parts(int private, int shared) {
      expect(c.book.leftParts('2026-12'), (private: private, shared: shared));
      expect(c.book.leftTotal('2026-12'), private + shared);
    }

    parts(15000 - 1900, 110000 - 3500);
    // Only the amount moves over. What was spent in it is still private.
    final undo = c.shareBudget(c.book.budget('pets')!).undo;
    parts(10000 - 1900, 115000 - 3500);
    undo();
    final back = c.removeBudget(c.book.budget('trips')!);
    parts(15000 - 1900, 90000 - 3000);
    back();
    c.removeBudget(c.book.budget('~fun')!);
    parts(5000 - 900, 110000 - 3500);
    // One side only needs no parts.
    c.removeBudget(c.book.budget('pets')!);
    expect(c.book.leftParts('2026-12'), isNull);
  });

  test('a month looks back on both', () async {
    await phone(
      own: [
        const Budget('fun', name: 'Fun', monthly: 10000),
        const Budget('groceries', name: 'Groceries', monthly: 5000),
        paid('p1', 1000, budget: 'fun', wallet: 'w'),
        paid('p2', 100, wallet: 'w'),
      ],
      ours: [
        const Budget('groceries', name: 'Groceries', monthly: 20000),
        paid('f1', 3000, by: 'her'),
      ],
    );
    now = DateTime(2027, 1, 2);
    c.keepPlan();
    final recap = c.recap('2026-12')!;
    expect((recap.plan, recap.spent), (35000, 4100));
    expect(recap.budgets, hasLength(3));
    // Later months don't count an amount that the shared one took over.
    c.shareBudget(c.book.budget('~groceries')!);
    expect(c.recap('2026-12')!.plan, 35000);
    c.say('Rice 5');
    now = DateTime(2027, 2, 2);
    expect(c.recap('2027-01')!.plan, 30000);
  });

  test('leaving keeps what I added, as private', () async {
    await phone(
      own: [
        const Budget('fun', name: 'Fun', monthly: 10000),
        const Entry(
          'f1',
          kind: Kind.toFamily,
          sen: 4000,
          day: '2026-12-21',
          at: 5,
          wallet: 'w',
          label: 'Fish',
        ),
      ],
      ours: [
        const Budget('pets', name: 'Pets', monthly: 20000),
        const Budget('hers', name: 'Dance', monthly: 20000),
        paid('f1', 4000, budget: 'pets', label: 'Fish', by: 'me'),
        paid('f2', 700, budget: 'hers', label: 'Shoes', by: 'her'),
      ],
    );
    final had = c.personal.balance('w');
    await c.family.onLeaving!();
    // Until the family's are gone, nothing shows twice.
    expect(c.book.entries, hasLength(2));
    await c.family.erase();
    expect(c.book.entries.single.label, 'Fish');
    expect(c.book.entries.single.kind, Kind.spend);
    expect(view(), contains('Pets'));
    expect(view(), isNot(contains('Dance')));
    expect(c.personal.balance('w'), had);
    await check();
  });
}
