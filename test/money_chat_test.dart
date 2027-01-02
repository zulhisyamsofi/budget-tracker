import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/money_parser.dart';
import 'package:budget_tracker/data/money_replies.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

void main() {
  late Controller c;
  late String bank, cash, tng;
  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    c = Controller(
      Store(NativeDatabase.memory()),
      clock: () => DateTime(2026, 12, 23, 14),
    );
    await c.load();
    c.setUpUsual([
      (name: 'Maybank', sen: 100000),
      (name: 'Cash', sen: 5000),
      (name: 'TNG', sen: 1000),
    ]);
    [bank, cash, tng] = [for (final w in c.wallets) w.id];
  });

  String show(MoneyMessage? m) => m == null
      ? 'spend'
      : [
          m.kind.name,
          if (m.sen != null) m.sen! ~/ 100,
          ?m.person,
          if (m.label.isNotEmpty) m.label,
          if (m.kind == Kind.move)
            '${c.personal.wallet(m.wallet)?.name}>${c.personal.wallet(m.to)?.name}',
          if (m.ask != null) '?${m.ask!.name}',
        ].join(' ');
  void check(Map<String, String> all) {
    final got = {for (final t in all.keys) t: show(c.readOwn(t))};
    expect(got, all);
  }

  test('money in', () {
    c.income(100, bank);
    check({
      'Salary 5000': 'income 5000 Salary',
      'salary 5k': 'income 5000 Salary',
      'Gaji 5000': 'income 5000 Gaji',
      'gaji bulan ini rm5,000': 'income 5000 Gaji bulan ini',
      'Salary for December 5000': 'income 5000 Salary for December',
      'gaji dah masuk 5000': 'income 5000 Gaji',
      'Got my salary 5000 today': 'income 5000 Salary',
      'I got paid 5000': 'income 5000 Salary',
      'Bonus from boss 800': 'income 800 Bonus from boss',
      'received 100 from mum': 'income 100 From mum',
      'dapat 100 dari mak': 'income 100 From mak',
      'Received 100': 'income 100',
      'refund shopee 40': 'income 40 Refund shopee',
      'Duit masuk 300': 'income 300',
      'sold bike 200': 'income 200 Sold bike',
      'Mum gave me 50': 'income 50 From Mum',
      'allowance 300': 'income 300 Allowance ?inOrOut',
      'Allowance from dad 300': 'income 300 Allowance from dad',
      'salary maid 800': 'income 800 Salary maid ?inOrOut',
      'Salary': 'income Salary ?amount',
    });
  });

  test('loans', () {
    check({
      'Lent Ali 50': 'lend 50 Ali',
      'lent 50 to ali': 'lend 50 Ali',
      'Lent Ali 50 for lunch': 'lend 50 Ali',
      'lent ali 50 from cash': 'lend 50 Ali',
      'Ali borrowed 50': 'lend 50 Ali',
      'Ali owes me 50': 'lend 50 Ali',
      'pinjamkan ali 50': 'lend 50 Ali',
      'bagi Ali pinjam 50': 'lend 50 Ali',
      'Ali hutang 50': 'lend 50 Ali',
      'Borrowed 100 from Mei': 'borrow 100 Mei',
      'I owe Mei 100': 'borrow 100 Mei',
      'Mei lent me 100': 'borrow 100 Mei',
      'pinjam 100 dari Mei': 'borrow 100 Mei',
      'pinjam Ali 50': 'lend 50 Ali ?direction',
      'hutang Ali 50': 'lend 50 Ali ?direction',
      'lent 50': 'lend 50 ?person',
      'lent Ali': 'lend Ali ?amount',
      'Paid Ali back 50': 'payBack 50 Ali ?debt',
      'Paid Ali 50': 'spend',
      'Ali paid me back 50': 'paidBack 50 Ali ?debt',
    });
    c.say('Lent Ali 50');
    c.say('Borrowed 100 from Mei');
    check({
      'Ali paid me back 20': 'paidBack 20 Ali',
      'ali paid back': 'paidBack Ali ?amount',
      'Ali paid 20': 'paidBack 20 Ali',
      'Ali bayar balik 20': 'paidBack 20 Ali',
      'Ali dah bayar 20': 'paidBack 20 Ali',
      'got 20 from Ali': 'paidBack 20 Ali',
      'Ali paid me back 60': 'paidBack 60 Ali ?tooMuch',
      'Paid Mei back 30': 'payBack 30 Mei',
      'Paid back Mei 30': 'payBack 30 Mei',
      'Paid Mei 30': 'payBack 30 Mei',
      'bayar hutang mei 30': 'payBack 30 Mei',
      'bayar balik Mei 30': 'payBack 30 Mei',
      'Transferred 30 to Mei': 'payBack 30 Mei',
    });
  });

  test('moves', () {
    check({
      'Withdrew 200': 'move 200 null>Cash ?from',
      'withdrew 200 from maybank': 'move 200 Maybank>Cash',
      'withdraw rm200 maybank': 'move 200 Maybank>Cash',
      'Withdrew 200 from the ATM': 'move 200 null>Cash ?from',
      'keluarkan duit 200 dari maybank': 'move 200 Maybank>Cash',
      'Withdrew 200 from CIMB': 'move 200 null>Cash ?from',
      'transfer 50 from Maybank to TNG': 'move 50 Maybank>TNG',
      'moved 50 to tng from maybank': 'move 50 Maybank>TNG',
      'pindah 50 dari maybank ke cash': 'move 50 Maybank>Cash',
      'Maybank to cash 100': 'move 100 Maybank>Cash',
      'top up tng 50 from maybank': 'move 50 Maybank>TNG',
      "topup touch n go 50": 'move 50 null>TNG ?from',
      'deposited 300 to Maybank': 'move 300 Cash>Maybank',
      'bank in 300 maybank': 'move 300 Cash>Maybank',
      'transfer 50': 'move 50 null>null ?from',
      'transfer 50 to Ali': 'spend',
    });
    c.say('withdrew 200 from maybank');
    check({'Withdrew 100': 'move 100 Maybank>Cash'});
  });

  test('spends stay spends', () {
    for (final text in [
      ...['Lunch 18', 'Paid electricity 90', 'Electricity paid 90'],
      ...['petrol from Maybank 50', 'cash 20', 'ATM fee 1', 'topup 30'],
      ...['Prepaid topup 30', 'Take out 25', 'Moved house 500', 'Loan 900'],
      ...['income tax 500', 'Bayar gaji maid 800', 'Bought a gift from Mei 30'],
      ...['Got lunch 12', 'Got lunch from McD 12', 'Deposit rumah 500'],
      ...['Received parcel 20', 'how do I add salary?', 'hello', '18'],
      ...['Transferred to landlord 900', 'Bank fee 5', 'tng 20', 'Dinner 60'],
      ...['Gave mum 200', 'bagi mak 200', 'Paid Ali 50', 'Salad 12'],
      ...['Duit raya to kids 100', 'House deposit 500', 'grab to work 12'],
      ...['Return flight 300', 'Loan kereta 700', 'Money changer 5'],
    ]) {
      final got = show(c.readOwn(text));
      expect(
        got == 'spend' || got.endsWith('?inOrOut'),
        isTrue,
        reason: '$text: $got',
      );
    }
    c.spend(sen: 100, name: 'Bonus', budget: 'fun', wallet: bank);
    expect(c.readOwn('bonus 50'), isNull);
  });

  test('saves, answers and takes back', () {
    c.say('Salary 5000');
    expect(c.readWaitingOwn(c.waiting.single)!.ask, Ask.into);
    c.say('rhb');
    expect(c.waiting.single.tried, 'rhb');
    c.say('maybank');
    expect(c.waiting, isEmpty);
    expect(c.personal.balance(bank), 600000);
    c.say('Lent');
    c.say('Ali');
    c.say('50');
    var e = c.personal.entries.last;
    expect((e.kind, e.sen), (Kind.lend, 5000));
    expect(
      moneyReply(c.personal, e, hidden: false),
      contains('Ali owes you RM 50'),
    );
    c.say('Lent Ali 30');
    c.say('Ali paid me back 100');
    expect(c.readWaitingOwn(c.waiting.single)!.owed, 8000);
    c.answerOwn(0, {Fact.sen: '6000'});
    expect(c.personal.owedTotal(toMe: true), 2000);
    e = c.personal.entries.last;
    expect(moneyReply(c.personal, e, hidden: false), contains('RM 20'));
    // Both parts of one payment are one step to take back.
    expect(c.personal.entries.where((e) => e.kind == Kind.paidBack).length, 2);

    final before = c.personal.allWallets;
    c.say('Withdrew 200 from maybank');
    expect(c.personal.allWallets, before);
    expect(c.personal.balance(cash), 5000 + 20000);
    expect(c.canRemove(c.personal.wallet(cash)!), isFalse);
    e = c.personal.entries.last;
    final undo = c.move(5000, from: tng, to: bank, edit: e);
    expect(c.personal.balance(tng), -4000);
    undo();
    expect(c.personal.balance(tng), 1000);
    c.changeWallet(
      c.personal.entries.firstWhere((e) => e.kind == Kind.income),
      cash,
    );
    expect(c.personal.balance(cash), 525000);
  });

  test('a debt nobody knows can be a spend, and two in one message', () {
    c.say('Paid back PTPTN 200');
    expect(c.readWaitingOwn(c.waiting.single)!.ask, Ask.debt);
    c.answerOwn(0, {Fact.kind: Fact.spend});
    c.say('bills');
    expect(c.book.entries.single.label, 'PTPTN');
    expect(c.book.entries.single.sen, 20000);
    c.say('lunch 18, lent Ali 50');
    expect(c.book.entries.length, 3);
    c.say('allowance 300');
    c.answerOwn(0, {Fact.kind: Fact.spend});
    expect(c.readWaiting(c.waiting.single).missing, Missing.budget);
    c.say('fun');
    expect(c.book.entries.last.label, 'Allowance');
    // A question that is left open does not take the next message.
    c.say('lent 50');
    c.say('lunch 12');
    expect(c.waiting, hasLength(1));
    expect(c.book.entries.last.label, 'Lunch');
    final undo = c.say('withdrew 20 from maybank yesterday');
    expect(
      c.book.entries.where((e) => e.kind == Kind.move).single.day,
      '2026-12-22',
    );
    undo!();
    expect(c.book.entries.any((e) => e.kind == Kind.move), isFalse);
  });

  test('a backup keeps moves', () {
    c.say('withdrew 200 from maybank');
    final items = decodeBackup(encodeBackup(c.personal.items, c.now));
    final move = items.whereType<Entry>().single;
    expect((move.wallet, move.to, move.sen), (bank, cash, 20000));
  });

  test('hidden amounts stay hidden', () {
    c.say('withdrew 200 from maybank');
    final e = c.personal.entries.single;
    expect(moneyReply(c.personal, e, hidden: true), isNot(contains('RM')));
  });
}
