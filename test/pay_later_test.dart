import 'package:budget_tracker/data/backup.dart';
import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/money_parser.dart';
import 'package:budget_tracker/data/money_replies.dart';
import 'package:budget_tracker/data/nudges.dart';
import 'package:budget_tracker/data/replies.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

void main() {
  late Controller c;
  late String bank, later;
  Wallet wallet(String id) => c.personal.wallet(id)!;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    c = Controller(
      Store(NativeDatabase.memory()),
      clock: () => DateTime(2026, 12, 23, 14),
    );
    await c.load();
    c.setUpUsual([(name: 'Maybank', sen: 100000), (name: 'Cash', sen: 5000)]);
    c.saveWallet('Shopee PayLater', later: true, limit: 50000);
    bank = c.wallets.first.id;
    later = c.wallets.last.id;
  });

  test('a spend is owed, and paying for it is no second spend', () {
    c.say('Nasi ayam 50 shopeepaylater');
    final spend = c.personal.entries.single;
    expect((spend.label, spend.wallet), ('Nasi ayam', later));
    expect(c.personal.owedOn(wallet(later)), 5000);
    expect(c.personal.owedLater, 5000);
    // What is owed was never the person's own money.
    expect(c.personal.allWallets, 105000);
    expect(
      owedReply(c.personal, spend, later),
      ' You owe Shopee PayLater RM 50 now.',
    );
    expect(owedReply(c.personal, spend, bank), '');

    c.say('Paid Shopee Paylater 20 from Maybank');
    expect(c.personal.owedLater, 3000);
    expect(c.personal.balance(bank), 98000);
    expect(c.personal.spent('eating', '2026-12'), 5000);
    expect(
      moneyReply(c.personal, c.personal.entries.last, hidden: false),
      'Got it! You still owe Shopee PayLater RM 30.',
    );
    c.say('bayar shopeepaylater 30');
    expect(c.personal.owedLater, 0);
    expect(
      moneyReply(c.personal, c.personal.entries.last, hidden: false),
      'All settled! You owe Shopee PayLater nothing now.',
    );
  });

  test('one bill a month, whatever it says', () {
    c.say('Nasi ayam 50 shopeepaylater');
    c.say('Nasi ayam 30 shopeepaylater');
    // Less: newer spends wait for the next bill.
    c.payLater(wallet(later), 5000, bank);
    expect(c.personal.owedLater, 3000);
    // More: settled, never paid ahead.
    final undo = c.payLater(wallet(later), 4200, bank);
    expect(c.personal.balance(later), 0);
    expect(c.personal.balance(bank), 100000 - 9200);
    expect(c.personal.entries.last.extra, 1200);
    final back = decodeBackup(encodeBackup(c.personal.items, c.now));
    expect(back.whereType<Entry>().last.extra, 1200);
    undo();
    expect(c.personal.owedLater, 3000);
    // More, and the rest counts in a budget.
    final undoBoth = c.payLater(wallet(later), 4200, bank, extraBudget: 'fun');
    expect(c.personal.balance(later), 0);
    expect(c.personal.spent('fun', '2026-12'), 1200);
    expect(c.personal.entries.last.extra, 0);
    undoBoth();
    expect(c.personal.owedLater, 3000);
    expect(c.personal.spent('fun', '2026-12'), 0);
    // The same from the chat, and it starts from zero again.
    c.say('Paid shopee paylater 42 from maybank');
    final paid = c.personal.entries.last;
    expect(
      moneyReply(c.personal, paid, hidden: false),
      'All settled! That was RM 12 more than I had here, so you owe Shopee PayLater nothing now.',
    );
    c.say('Nasi ayam 20 shopeepaylater');
    expect(c.personal.owedLater, 2000);
    // Another wallet leaves what is owed alone. Another amount does not.
    final cash = c.wallets[1].id;
    c.move(4200, from: cash, to: later, edit: paid);
    expect(c.personal.owedLater, 2000);
    c.removeEntry(c.personal.entries.firstWhere((e) => e.id == paid.id));
    expect(c.personal.owedLater, 5000);
  });

  test('ways to say it was paid', () {
    c.say('Shirt 80 shopee paylater');
    c.answer(0, 'fun');
    String show(String text) => switch (c.readOwn(text)) {
      final m? =>
        '${m.kind.name} ${(m.sen ?? 0) ~/ 100} ${c.personal.wallet(m.wallet)?.name}>'
            '${c.personal.wallet(m.to)?.name} ${m.ask?.name}',
      null => 'spend',
    };
    const asks = 'move 50 null>Shopee PayLater from';
    for (final text in [
      ...['Paid Shopee PayLater 50', 'paid off shopee pay later 50'],
      ...['paid 50 to shopeepaylater', 'bayar hutang shopee paylater 50'],
      ...['Shopee PayLater bill 50', 'bil shopee paylater 50'],
      ...['settle shopee paylater 50', 'transfer 50 to shopee paylater'],
    ]) {
      expect(show(text), asks, reason: text);
    }
    expect(
      show('paid shopee paylater 50 from maybank'),
      'move 50 Maybank>Shopee PayLater null',
    );
    expect(show('Paid Shopee PayLater'), endsWith('amount'));
    expect(c.readOwn('Paid Shopee PayLater')!.owed, 8000);
    for (final text in [
      ...['Lunch 18 shopee paylater', 'Paid lunch 18 shopee paylater'],
      ...['Paid 18 for lunch using shopee paylater', 'Paid Maybank 50'],
      ...['Phone bill 50 shopee paylater', 'Electricity bill 90'],
    ]) {
      expect(show(text), 'spend', reason: text);
    }
  });

  test('loans and money in never land on a pay later wallet by themselves', () {
    c.say('Shirt 80 shopee paylater');
    c.answer(0, 'fun');
    expect(c.settings['wallet'], later);
    c.say('Lent Ali 50');
    expect(c.personal.entries.last.wallet, bank);
  });

  test('a normal wallet that turns out to be pay later', () {
    c.say('Lunch 10');
    c.saveWallet('SPayLater', opening: 50000);
    final old = c.wallets.last;
    expect(c.asksIfLater(old), isTrue);
    expect(c.asksIfLater(wallet(bank)), isFalse);
    c.saveWallet(old.name, opening: 45000, edit: old, fix: true);
    expect(wallet(old.id).fixes, isNotEmpty);
    final undo = c.saveWallet(
      old.name,
      opening: 0,
      edit: wallet(old.id),
      fix: true,
      later: true,
      limit: 50000,
    );
    expect(wallet(old.id).fixes, isEmpty);
    expect((wallet(old.id).later, wallet(old.id).limit), (true, 50000));
    expect(c.asksIfLater(wallet(old.id)), isFalse);
    undo();
    expect(wallet(old.id).later, isFalse);
    c.notLater(old);
    expect(c.asksIfLater(wallet(old.id)), isFalse);
  });

  test('one wallet always holds own money', () {
    expect(c.canRemove(c.wallets[1]), isTrue);
    c.removeWallet(c.wallets[1]);
    expect(c.isLastOwn(wallet(bank)), isTrue);
    expect(c.canRemove(wallet(bank)), isFalse);
    expect(c.canRemove(wallet(later)), isTrue);
  });

  test('backup keeps it, and stays readable for older apps without one', () {
    final now = DateTime(2026, 12, 23);
    final text = encodeBackup(c.personal.items, now);
    expect(text, contains('"version": 4'));
    final back = decodeBackup(text).whereType<Wallet>().last;
    expect((back.later, back.limit), (true, 50000));
    c.removeWallet(wallet(later));
    expect(encodeBackup(c.personal.items, now), contains('"version": 3'));
  });

  test('names that sound like pay later', () {
    for (final name in [
      ...['Shopee Paylater', 'SPayLater', 'Grab Pay Later', 'Atome'],
      ...['Maybank Credit Card', 'Kad kredit CIMB'],
    ]) {
      expect(soundsLater(name), isTrue, reason: name);
    }
    for (final name in ['ShopeePay', 'Maybank', 'Cash', 'Credit union']) {
      expect(soundsLater(name), isFalse, reason: name);
    }
  });
}
