import 'dart:convert';
import 'dart:io';

import 'package:budget_tracker/data/bills.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/family/config.dart';
import 'package:budget_tracker/data/family/family.dart';
import 'package:budget_tracker/data/family/service.dart';
import 'package:budget_tracker/data/family/vault.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/book.dart';
import 'package:budget_tracker/data/recap.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/version.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'save_failure_test.dart' show FullStore;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'usual.dart';

/// These run against the Firebase emulators, with the real access rules:
/// `firebase emulators:start --project demo-budget` in the firebase folder.
const config = ServiceConfig(
  project: 'demo-budget',
  apiKey: 'test',
  firestore: 'http://127.0.0.1:8085',
  identity: 'http://127.0.0.1:9099/identitytoolkit.googleapis.com',
  token: 'http://127.0.0.1:9099/securetoken.googleapis.com',
);

class Line extends http.BaseClient {
  final _inner = IOClient(HttpClient()..findProxy = (_) => 'DIRECT');
  var cut = false;

  /// What GitHub says about the newest release. Null when there is none.
  String? release;
  final sent = <String>[];
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (cut) throw const SocketException('No connection');
    if (request.url.host == 'api.github.com') {
      return Future.value(
        http.StreamedResponse(
          Stream.value(utf8.encode(release ?? '{}')),
          release == null ? 404 : 200,
        ),
      );
    }
    if (request is http.Request) sent.add(request.body);
    return _inner.send(request);
  }
}

class Phone {
  Phone(this.store, {String version = appVersion}) {
    service = Service(
      config,
      client: line,
      onSignIn: (uid, refresh) => family.signedIn(uid, refresh),
    );
    family = Family(store, service, version: version);
  }
  final Store store;
  final line = Line();
  late final Service service;
  late final Family family;
}

const groceries = Budget('groceries', name: 'Groceries', monthly: 90000);
Entry spend(String id, int sen, {String label = 'Rice'}) => Entry(
  id,
  kind: Kind.spend,
  sen: sen,
  day: '2026-12-23',
  at: 1,
  label: label,
  budget: 'groceries',
);

/// Saves a kind of record that this version does not know.
Future<void> fromNewer(
  Family family,
  Store store,
  Service service, {
  bool gone = false,
}) async {
  await family.saved;
  final link = await store.loadLink();
  final fid = link['fid']! as String, me = link['me']! as String;
  final key = base64Decode(link['key']! as String);
  final id = Vault.hex(await Vault.derive(key, 'item goal g1', length: 16));
  await service.commit([
    Write.set('families/$fid/items/$id', {
      'by': me,
      's': true,
      'c': await Vault.seal(key, {
        'table': 'goal',
        'id': 'g1',
        if (gone) 'gone': true,
        'data': {'name': 'Trip'},
      }, about: '$fid $id $me'),
    }, stamp: 't'),
  ]);
}

Matcher problem(String text) => throwsA(
  isA<FamilyProblem>().having((p) => p.message, 'message', contains(text)),
);

void main() {
  // Set by the Firebase tool when it runs a command.
  if (Platform.environment['FIRESTORE_EMULATOR_HOST'] == null) {
    test('sharing', () {}, skip: 'Needs the Firebase emulators, see README.md');
    return;
  }
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<Phone> phone([Store? store, String version = appVersion]) async {
    final p = Phone(store ?? Store(NativeDatabase.memory()), version: version);
    await p.family.load();
    return p;
  }

  Future<Phone> join(Phone owner, String name, {String? back}) async {
    final p = await phone();
    await p.family.ask((await owner.family.invite(back: back)).code, name);
    await owner.family.sync(people: true);
    final asking = owner.family.asking.single;
    expect(asking.name, name);
    expect(asking.number, p.family.waitingNumber);
    await owner.family.approve(asking);
    await p.family.sync(people: true);
    expect(p.family.inside, isTrue);
    await owner.family.sync(people: true);
    return p;
  }

  Future<Phone> start([String name = 'Hisyam']) async {
    final p = await phone();
    await p.family.create(name, const [groceries]);
    await p.family.sync(people: true);
    expect(p.family.trouble, isNull);
    expect(p.family.unsent, isFalse);
    return p;
  }

  int left(Phone p) =>
      p.family.book.left(p.family.book.budget('groceries')!, '2026-12');

  test('a family spend and my wallet are saved together', () async {
    final store = FullStore();
    final c = Controller(
      store,
      clock: () => DateTime(2026, 12, 23, 14),
      config: config,
      client: Line(),
    );
    addTearDown(c.dispose);
    await c.load();
    c.setUpUsual([(name: 'Bank', sen: 100000)]);
    await c.saved;
    await c.startFamily('Hisyam');
    c.shareBudget(c.book.budget('groceries')!);
    await c.saved;
    final bank = c.wallets.single.id;
    Undo spend(int sen) =>
        c.spend(sen: sen, name: 'Rice', budget: 'groceries', wallet: bank);
    Future<void> expectSpent(int sen, {required bool warned}) async {
      await c.saved;
      expect(c.problem, warned ? isNotNull : isNull);
      c.dismissProblem();
      final again = Controller(store, config: config, client: Line());
      addTearDown(again.dispose);
      await again.load();
      for (final phone in [c, again]) {
        expect(phone.family.book.spent('groceries', '2026-12'), sen);
        expect(phone.personal.balance(bank), 100000 - sen);
      }
    }

    // The wallet's side can't be saved, so the family's isn't either.
    store.badWrites = 1;
    spend(1000);
    await expectSpent(0, warned: true);
    final undo = spend(2000);
    await expectSpent(2000, warned: false);
    store.badWrites = 1;
    undo();
    await expectSpent(2000, warned: true);
    undo();
    await expectSpent(0, warned: false);
    // The next save takes the failed one along.
    store.badWrites = 1;
    spend(300);
    spend(400);
    await expectSpent(700, warned: false);
    await c.family.sync();
    expect(c.family.unsent, isFalse);
  });

  test('requests in the chat stay with the person who asked', () async {
    var now = DateTime(2026, 12, 20, 9);
    Future<Controller> open() async {
      final c = Controller(
        Store(NativeDatabase.memory()),
        clock: () => now = now.add(const Duration(milliseconds: 1)),
        config: config,
        client: Line(),
      );
      addTearDown(c.dispose);
      await c.load();
      c.setUpUsual([(name: 'Bank', sen: 100000), (name: 'Cash', sen: 100000)]);
      return c;
    }

    final a = await open(), b = await open();
    await a.startFamily('Hisyam');
    await b.family.ask((await a.family.invite()).code, 'Aina');
    await a.family.sync(people: true);
    await a.family.approve(a.family.asking.single);
    await b.family.sync(people: true);
    for (final id in ['eating', 'transport']) {
      a.shareBudget(a.book.budget(id)!);
    }
    Future<void> both() async {
      for (final c in [a, b, a]) {
        await c.family.saved;
        await c.family.sync();
      }
    }

    Future<void> say(Controller c, String text) async {
      now = now.add(const Duration(seconds: 5));
      c.say(text);
      await both();
    }

    List<String> labels(Controller c) => [
      for (final e in c.book.entries) '${e.label} ${e.sen ~/ 100}',
    ];

    // Deleted by one, its records still show its name to everyone.
    a.shareBudget(a.book.budget('groceries')!);
    await say(a, 'Milk 5');
    b.removeBudget(b.book.budget('groceries')!);
    await both();
    for (final c in [a, b]) {
      expect(c.book.budgets.any((x) => x.plainName == 'Groceries'), isFalse);
      expect(c.book.budget(c.book.entries.single.budget)!.name, 'Groceries');
    }
    a.removeEntry(a.book.entries.single);
    await both();

    await say(a, 'Lunch 18');
    await say(b, 'Petrol 50');
    // Only one's own, although the other one is newer.
    await say(a, 'undo');
    expect(labels(a), ['Petrol 50']);
    expect(labels(b), ['Petrol 50']);
    expect(a.personal.balance(a.wallets.first.id), 100000);
    await say(a, 'delete petrol');
    expect(labels(b), ['Petrol 50']);
    expect(b.notes, isEmpty);
    await say(a, 'none of these');
    await say(a, 'bring it back');
    expect(labels(b), ['Lunch 18', 'Petrol 50']);
    expect(a.personal.balance(a.wallets.first.id), 98200);
    await say(a, 'change it to 20');
    expect(labels(b), ['Lunch 20', 'Petrol 50']);
    expect(a.personal.balance(a.wallets.first.id), 98000);
    await say(a, 'use cash');
    expect(a.personal.balance(a.wallets.first.id), 100000);
    expect(a.personal.balance(a.wallets.last.id), 98000);
    for (final e in b.family.book.entries) {
      expect(e.wallet, isEmpty);
    }
    expect(b.book.entries.firstWhere((e) => e.label == 'Lunch').wallet, '');

    await say(b, 'new category Pets 200');
    expect(b.book.budgets.last.name, 'Pets');
    expect(a.book.budgets.any((x) => x.name == 'Pets'), isFalse);
    final shared = b.shareBudget(b.book.budgets.last);
    await both();
    expect(a.book.budgets.last.name, 'Pets');
    expect(a.personal.budgets.any((x) => x.name == 'Pets'), isFalse);
    shared.undo();
    await both();
    expect(a.book.budgets.any((x) => x.name == 'Pets'), isFalse);
    expect(b.book.budgets.last.name, 'Pets');

    // One's own money.
    await say(a, 'Salary 5000 Bank');
    expect(a.personal.balance(a.wallets.first.id), 600000);
    await say(a, 'undo');
    expect(a.personal.balance(a.wallets.first.id), 100000);
    expect(labels(a), ['Lunch 20', 'Petrol 50']);
    expect(b.family.book.entries, hasLength(2));
  });

  test(
    'a shared category is in both recaps, and one of them pays a bill',
    () async {
      var now = DateTime(2026, 12, 20);
      Future<Controller> open() async {
        final c = Controller(
          Store(NativeDatabase.memory()),
          clock: () => now,
          config: config,
          client: Line(),
        );
        addTearDown(c.dispose);
        await c.load();
        c.setUpUsual([
          (name: 'Bank', sen: 100000),
          (name: 'Cash', sen: 100000),
        ]);
        return c;
      }

      final a = await open(), b = await open();
      await a.startFamily('Hisyam');
      await b.family.ask((await a.family.invite()).code, 'Aina');
      await a.family.sync(people: true);
      await a.family.approve(a.family.asking.single);
      await b.family.sync(people: true);
      Future<void> both() async {
        for (final c in [a, b, a]) {
          await c.family.saved;
          await c.family.sync();
        }
      }

      a
        ..saveBudgets(const {'bills': 20000})
        ..shareBudget(a.book.budget('bills')!);
      await both();
      // A colour is the same on every phone, like the name.
      final bills = a.book.budget('bills')!;
      a.saveBudget(bills, name: bills.name, sen: 20000, colour: 0x64BC65);
      await both();
      expect(b.book.budget('bills')!.colour, 0x64BC65);
      a.spend(
        sen: 9000,
        name: 'Water',
        budget: 'bills',
        wallet: a.wallets[1].id,
      );
      await both();
      now = DateTime(2027, 1, 18);
      for (final c in [a, b]) {
        c.keepPlan();
        expect((c.newRecap, c.recap('2026-12')!.spent), (null, 9000));
        expect(c.recap('2026-12')!.plan, 20000);
        expect(c.billsToPay.single.bill.name, 'Water');
      }
      // The other one's wallet is not known, so it comes from their usual one.
      b.payBill(b.billsToPay.single.bill);
      expect(b.book.entries.last.wallet, b.wallets.first.id);
      expect(b.family.book.entries.last.wallet, isEmpty);
      await both();
      expect(a.billsToPay, isEmpty);
      now = DateTime(2027, 2, 18);
      a.payBill(a.billsToPay.single.bill);
      // What they paid themselves is all there is of their own.
      expect(a.personal.entries, hasLength(2));
      expect(a.personal.entries.every((e) => e.kind == Kind.toFamily), isTrue);
    },
  );

  test('two phones share, and the service sees only locked text', () async {
    final a = await start(), b = await join(a, 'Aina');
    expect(b.family.owner, isFalse);
    expect(b.family.book.members.map((m) => m.name), {'Hisyam', 'Aina'});
    expect(left(b), 90000);

    await a.family.change(put: [spend('e1', 8000)]);
    await a.family.sync();
    await b.family.change(put: [spend('e2', 500, label: 'Secret snack')]);
    await b.family.sync();
    await a.family.sync();
    expect(left(a), 81500);
    expect(left(b), 81500);
    final e = a.family.book.entries.firstWhere((e) => e.id == 'e2');
    expect(a.family.nameOf(e.by), 'Aina');

    final all = [...a.line.sent, ...b.line.sent].join();
    for (final word in [
      'Rice',
      'snack',
      'Aina',
      'Hisyam',
      'Groceries',
      '8000',
    ]) {
      expect(all, isNot(contains(word)));
    }

    // Remove, and it stays removed.
    await a.family.change(remove: [spend('e1', 8000)]);
    await a.family.sync();
    await b.family.sync();
    expect(left(b), 89500);
  });

  test('offline changes are sent later, and survive a restart', () async {
    final a = await start(), b = await join(a, 'Aina');
    a.line.cut = true;
    await a.family.change(put: [spend('off', 1000)]);
    await a.family.sync();
    expect(a.family.trouble, Trouble.offline);
    expect(a.family.unsent, isTrue);
    await b.family.change(
      put: [const Budget('groceries', name: 'Food', monthly: 80000)],
    );
    await b.family.sync();

    final again = await phone(a.store);
    expect(again.family.unsent, isTrue);
    await again.family.sync();
    await b.family.sync();
    expect(left(b), 79000);
    expect(left(again), 79000);
    expect(again.family.trouble, isNull);
  });

  test('nobody can change what another member spent', () async {
    final a = await start(), b = await join(a, 'Aina');
    await a.family.change(put: [spend('mine', 5000)]);
    await a.family.sync();
    await b.family.sync();
    await b.family.change(put: [spend('mine', 1), spend('ok', 100)]);
    await b.family.sync();
    expect(b.family.trouble, isNull);
    expect(left(b), 84900, reason: 'the refused change is taken back');
    await a.family.sync();
    expect(left(a), 84900);
  });

  test('an invite works once, and only an owner lets people in', () async {
    final a = await start(), b = await join(a, 'Aina');
    final code = (await b.family.invite()).code;
    final c = await phone(), d = await phone();
    await c.family.ask('Join me! ${code.toLowerCase()} see you', 'Dan');
    await expectLater(d.family.ask(code, 'Eve'), problem('already used'));
    await b.family.sync(people: true);
    expect(b.family.asking, isEmpty);
    await a.family.sync(people: true);
    await a.family.decline(a.family.asking.single);
    await c.family.sync();
    expect(c.family.inside, isFalse);
    expect(c.family.waiting, isFalse);
    await expectLater(d.family.ask(code, 'Eve'), problem('already used'));
    await expectLater(b.family.invite(back: a.family.me), problem('owner'));

    // The rules, not only the app, stop a member from approving or promoting.
    final fid = b.store.loadLink().then((l) => l['fid']);
    final uid = b.service.uid;
    for (final (path, owner) in [
      ('members/$uid', true),
      ('members/${d.service.uid}', false),
    ]) {
      await expectLater(
        b.service.commit([
          Write.set('families/${await fid}/$path', {
            'm': newId(),
            'owner': owner,
          }),
        ]),
        throwsA(isA<ServiceError>()),
      );
    }
    // Strangers see nothing.
    await expectLater(
      d.service.list('families/${await fid}/items'),
      throwsA(isA<ServiceError>()),
    );
    await expectLater(
      d.service.list('families/${await fid}/members'),
      throwsA(isA<ServiceError>()),
    );
    await expectLater(
      d.service.commit([
        Write.set('families/${await fid}/members/${d.service.uid}', {
          'm': newId(),
          'owner': true,
        }),
      ]),
      throwsA(isA<ServiceError>()),
    );
  });

  test('an unused invite is shown again', () async {
    final a = await start();
    final first = await a.family.invite();
    final again = await phone(a.store);
    expect((await again.family.invite()).code, first.code);
    expect((await again.family.invite()).expires, first.expires);
    final second = await again.family.invite(another: true);
    expect(second.code, isNot(first.code));
    expect((await again.family.invite()).code, second.code);
    final other = await again.family.invite(back: again.family.me);
    expect(other.code, isNot(second.code));

    // Both still work, and a used one is not given again.
    await (await phone()).family.ask(first.code, 'Aina');
    await (await phone()).family.ask(second.code, 'Dan');
    final third = await again.family.invite();
    expect([first.code, second.code], isNot(contains(third.code)));
    await again.family.sync(people: true);
    expect(again.family.asking.map((w) => w.name), {'Aina', 'Dan'});
    for (final who in again.family.asking) {
      await again.family.approve(who);
    }
    expect((await again.family.invite()).code, third.code);
  });

  test('a lost phone: invited back with the same name and history', () async {
    final a = await start(), b = await join(a, 'Aina');
    final aina = b.family.me!;
    await b.family.change(put: [spend('old', 700)]);
    await b.family.sync();
    final again = await join(a, 'Aina (new phone)', back: aina);
    expect(again.family.me, aina);
    expect(again.family.nameOf(aina), 'Aina');
    expect(left(again), 89300);
    await again.family.change(put: [spend('old', 800)]);
    await again.family.sync();
    expect(left(again), 89200, reason: 'old expenses are still theirs');

    await b.family.sync();
    expect(b.family.inside, isFalse);
    expect(b.family.news, contains('no longer in the family'));
    expect(b.family.book.entries, isEmpty);
  });

  test('an owner returns with the recovery code', () async {
    final a = await start(), b = await join(a, 'Aina');
    final code = (await a.family.recoveryCode())!;
    expect(code, matches(RegExp(r'^([0-9A-Z]{4}-){6}[0-9A-Z]{4}$')));
    final again = await phone();
    final wrong = code.replaceRange(0, 1, code[0] == '2' ? '3' : '2');
    await expectLater(again.family.recover(wrong), problem('not a recovery'));
    await expectLater(
      again.family.ask(code, 'X'),
      problem('not a valid invite'),
    );
    await again.family.recover(code);
    expect(again.family.owner, isTrue);
    expect(again.family.me, a.family.me);
    expect(again.family.book.members, hasLength(2));
    await a.family.sync();
    expect(a.family.inside, isFalse);
    expect(await again.family.recoveryCode(), code);

    // A second owner removes the first, whose code then stops working.
    await again.family.sync(people: true);
    await again.family.makeOwner(
      again.family.places.firstWhere((p) => p.member == b.family.me),
    );
    await b.family.sync(people: true);
    expect(b.family.owner, isTrue);
    expect(await b.family.recoveryCode(), isNotNull);
    await b.family.remove(
      b.family.places.firstWhere((p) => p.member == again.family.me),
    );
    await again.family.sync();
    expect(again.family.inside, isFalse);
    final third = await phone();
    await expectLater(third.family.recover(code), problem('no longer works'));
  });

  test('names are unique, leaving needs another owner', () async {
    final a = await start(), b = await join(a, 'Aina');
    await expectLater(a.family.rename(' aina '), problem('already a'));
    final c = await phone();
    await c.family.ask((await a.family.invite()).code, 'AINA');
    await a.family.sync(people: true);
    await expectLater(
      a.family.approve(a.family.asking.single),
      problem('Invite back'),
    );
    await expectLater(a.family.leave(), problem('only owner'));
    await b.family.leave();
    expect(b.family.inside, isFalse);
    await a.family.leave();
    expect(a.family.inside, isFalse);
  });

  test('a long history arrives whole', () async {
    final a = await start();
    await a.family.change(put: [for (var i = 0; i < 750; i++) spend('x$i', 1)]);
    await a.family.sync();
    final b = await join(a, 'Aina');
    expect(b.family.book.entries, hasLength(750));
  });

  test('a record from a newer version is noticed, not lost', () async {
    final a = await start(), b = await join(a, 'Aina');
    expect(b.family.behind, isFalse);
    await fromNewer(a.family, a.store, a.service);
    await a.family.change(put: [spend('e1', 100)]);
    await a.family.sync();
    await b.family.sync();
    expect(b.family.behind, isTrue);
    expect(left(b), 89900, reason: 'the others still arrive');
    await b.family.saved;
    expect((await phone(b.store)).family.behind, isTrue);

    await fromNewer(a.family, a.store, a.service, gone: true);
    await b.family.sync();
    expect(b.family.behind, isFalse, reason: 'it was removed');
  });

  test('an update fetches what the last version skipped', () async {
    final a = await start(), b = await join(a, 'Aina');
    await a.family.change(put: [spend('e1', 100)]);
    await a.family.sync();
    // As if this phone went past e1 without being able to read it.
    final past = {
      ...await b.store.loadLink(),
      'cursor': DateTime.now()
          .toUtc()
          .add(const Duration(hours: 1))
          .toIso8601String(),
    };
    Future<int> after(Map<String, Object?> link, String version) async {
      final store = Store(NativeDatabase.memory());
      await store.writeFamily(rows: await b.store.loadFamily(), link: link);
      final p = await phone(store, version);
      await p.family.sync();
      expect(p.family.trouble, isNull);
      return p.family.book.entries.length;
    }

    final skipped = {
      ...past,
      'skipped': ['some record'],
    };
    expect(await after(skipped, appVersion), 0);
    expect(await after(skipped, '99.0.0'), 1);
    expect(await after(past, appVersion), 0);
    expect(
      await after(past, '99.0.0'),
      1,
      reason: 'extras are skipped without a note',
    );
    expect(
      await after({...past}..remove('app'), appVersion),
      1,
      reason: 'versions before 0.5.0 did not write down their own',
    );
  });

  test('reactions belong to one member, and older versions pass by', () async {
    final a = await start(), b = await join(a, 'Aina');
    final entry = spend('e1', 100);
    await a.family.change(put: [entry]);
    await a.family.sync();
    await b.family.sync();
    Future<void> react(Phone who, String by, String emoji) async {
      await who.family.change(
        put: [Reaction(entry: 'e1', by: by, emoji: emoji)],
      );
      await who.family.sync();
    }

    await react(b, b.family.me!, '😂');
    await react(b, b.family.me!, '❤️');
    await a.family.sync();
    expect(a.family.book.reactionsTo(entry).single.emoji, '❤️');
    expect(a.family.book.reactionsTo(entry).single.by, b.family.me);
    expect(left(a), 89900, reason: 'the spend is as it was');
    await b.family.saved;
    final again = await phone(b.store);
    expect(again.family.book.reactions.single.emoji, '❤️');

    // What 0.5.0 does: open every record under the usual label. One that does
    // not open is passed by, one that opens but is unknown gives a warning.
    final link = await a.store.loadLink();
    final fid = link['fid']! as String;
    final key = base64Decode(link['key']! as String);
    var passed = 0;
    for (final doc in await a.service.changes('families/$fid', 'items')) {
      final by = doc.fields['by'];
      try {
        final value = await Vault.open(
          key,
          doc.fields['c']! as String,
          about: '$fid ${doc.id} $by',
        );
        expect((value! as Map)['table'], isNot('reaction'));
      } on TestFailure {
        rethrow;
      } catch (_) {
        passed++;
      }
    }
    expect(passed, 1);

    await b.family.change(
      remove: [Reaction(entry: 'e1', by: b.family.me!, emoji: '❤️')],
    );
    await b.family.sync();
    await a.family.sync();
    expect(a.family.book.reactions, isEmpty);
    expect(a.family.behind, isFalse);
  });

  test('harmful records from a member with a changed app do nothing', () async {
    final a = await start(), b = await join(a, 'Aina');
    final link = await b.store.loadLink();
    final fid = link['fid']! as String, me = link['me']! as String;
    final key = base64Decode(link['key']! as String);
    Future<void> send(
      String table,
      String id,
      Map<String, Object?> data, {
      bool shared = false,
    }) async {
      final doc = Vault.hex(
        await Vault.derive(key, 'item $table $id', length: 16),
      );
      await b.service.commit([
        Write.set('families/$fid/items/$doc', {
          'by': me,
          's': shared,
          'c': await Vault.seal(key, {
            'table': table,
            'id': id,
            'data': data,
          }, about: '$fid $doc $me'),
        }, stamp: 't'),
      ]);
    }

    Map<String, Object?> entry(
      String label, {
      String day = '2026-12-23',
      String kind = 'spend',
    }) => {'kind': kind, 'sen': 100, 'day': day, 'at': 1, 'label': label};
    await send('setting', 'since', {'value': '9999'}, shared: true);
    await send('wallet', 'w', {'name': 'x', 'opening': 1}, shared: true);
    await send('entry', 'loan', entry('Loan', kind: 'lend'));
    await send('entry', 'old', entry('Old', day: '0001-01-01'));
    await send('entry', 'odd', entry("<b>'; DROP TABLE family;\ud800\u202E"));
    await send('entry', 'long', entry('y' * 4000));
    await a.family.sync();
    expect(a.family.trouble, isNull);
    expect(a.family.book.settings, isEmpty);
    expect(a.family.book.wallets, isEmpty);
    expect(
      {for (final e in a.family.book.entries) e.label},
      {"<b>'; DROP TABLE family;", 'y' * 1000},
    );
    // All of it is still there after opening the app again.
    await a.family.saved;
    final again = await phone(a.store);
    expect(again.family.book.entries, hasLength(2));
    expect(left(again), 90000);
  });

  test('an owner who is removed has no hidden way back', () async {
    final a = await start(), b = await join(a, 'Bad');
    await a.family.makeOwner(
      a.family.places.firstWhere((p) => p.uid == b.service.uid),
    );
    await b.family.sync(people: true);
    final link = await b.store.loadLink();
    final fid = link['fid']! as String, me = link['me']! as String;
    final uid = b.service.uid!;
    Write recovery(String id) =>
        Write.create('recovery/$id', {'f': fid, 'm': me, 'c': 'x'});
    Write code(String id) => Write.create('families/$fid/codes/$id', {'m': me});
    final denied = throwsA(
      isA<ServiceError>().having((e) => e.trouble, 'trouble', Trouble.denied),
    );
    // One that the other owners can't see is refused.
    final hidden = 'a' * 32, unlisted = 'b' * 32;
    await expectLater(b.service.commit([recovery(hidden)]), denied);
    // One that is taken off the list opens nothing.
    await b.service.commit([recovery(unlisted), code(unlisted)]);
    await b.service.commit([Write.delete('families/$fid/codes/$unlisted')]);

    await a.family.sync(people: true);
    await a.family.remove(
      a.family.places.firstWhere((p) => p.uid == b.service.uid),
    );
    await expectLater(
      b.service.commit([
        Write.set('families/$fid/claims/$uid', {'r': unlisted}),
        Write.set('families/$fid/members/$uid', {'m': me, 'owner': true}),
      ]),
      denied,
    );
    await expectLater(b.service.changes('families/$fid', 'items'), denied);
  });

  test('codes', () async {
    var mixedUp = 0;
    for (var i = 0; i < 50; i++) {
      final secret = Vault.random(16);
      final code = await Code.write(CodeType.invite, secret);
      expect(await Code.read(CodeType.invite, code), secret);
      if (await Code.read(CodeType.recovery, code) != null) mixedUp++;
    }
    // The check is one byte, so 1 in 256 passes for the other type by chance.
    expect(mixedUp, lessThan(6));
    expect(await Code.read(CodeType.invite, 'hello there'), isNull);
  });
}
