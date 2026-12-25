import 'book.dart';
import 'language.dart';
import 'models.dart';
import 'money.dart';
import 'money_parser.dart';

/// The person's own message, as it stays in the talk.
String moneyTitle(
  Kind kind, {
  String? person,
  String? to,
  bool cash = false,
  bool later = false,
}) {
  final who = {'who': person ?? ''};
  return switch (kind) {
    Kind.lend => tr('Lent {who}', who),
    Kind.borrow => tr('Borrowed from {who}', who),
    Kind.paidBack => tr('{who} paid me back', who),
    Kind.payBack => tr('Paid {who} back', who),
    Kind.move when cash => tr('Took out cash'),
    Kind.move when later && to != null => tr('Paid {name}', {'name': to}),
    Kind.move when to != null => tr('Moved to {name}', {'name': to}),
    Kind.move => tr('Moved money'),
    _ => tr(moneyIn),
  };
}

/// Answers money in, a loan or a move that was written in the chat. Worked out
/// from the records each time, like the replies to spends. With [hidden], no
/// amount in a wallet is said.
String moneyReply(Book book, Entry entry, {required bool hidden}) {
  final wallet = book.wallet(entry.wallet);
  final into = book.wallet(entry.to);
  final debt = book.debts.where((d) => d.id == entry.debt).firstOrNull;
  final person = debt?.person ?? '';
  // Everything between the two of us, also from other loans.
  final owed = debt == null
      ? 0
      : book
            .debtsWith(person, toMe: debt.owedToMe)
            .fold(0, (sum, d) => sum + book.owed(d, until: entry));
  Map<String, Object> has(Wallet? w) => {
    'name': '${w?.name}',
    'money': rm(book.balance(w?.id ?? '', until: entry)),
  };
  final low =
      wallet != null &&
      !wallet.later &&
      entry.kind.sign < 0 &&
      book.balance(wallet.id, until: entry) < 0;
  final check = low
      ? ' ${tr('{name} is below zero now, so check its amount in Wallets.', {'name': wallet.name})}'
      : '';
  final later = into != null && into.later;
  final loan = later
      ? {'who': into.name, 'money': rm(book.owedOn(into, until: entry))}
      : {'who': person, 'money': rm(owed)};
  final said = switch (entry.kind) {
    Kind.move when later && entry.extra > 0 => tr(
      'All settled! That was {money} more than I had here, so you owe {who} nothing now. 🎉',
      {'who': into.name, 'money': rm(entry.extra)},
    ),
    Kind.income when hidden || (wallet?.later ?? false) => tr(
      'Nice! Added to {name}. 🎉',
      has(wallet),
    ),
    Kind.income => tr('Nice! {name} now has {money}. 🎉', has(wallet)),
    Kind.lend when owed > entry.sen => tr(
      'Noted! {who} owes you {money} in all now. 👌',
      loan,
    ),
    Kind.lend => tr(
      'Noted! {who} owes you {money}. I’ll remember it. 👌',
      loan,
    ),
    Kind.borrow when owed > entry.sen => tr(
      'Noted. You owe {who} {money} in all now. 👀',
      loan,
    ),
    Kind.borrow => tr(
      'Noted. You owe {who} {money}. I’ll remember it. 👀',
      loan,
    ),
    Kind.paidBack when owed == 0 => tr('All settled with {who}! 🎉', loan),
    Kind.paidBack => tr('Got it! {who} still owes you {money}. 👍', loan),
    Kind.payBack || Kind.move
        when later
            ? book.owedOn(into, until: entry) == 0
            : debt != null && owed == 0 =>
      tr('All settled! You owe {who} nothing now. 🎉', loan),
    Kind.payBack || Kind.move when later || debt != null => tr(
      'Got it! You still owe {who} {money}. 👍',
      loan,
    ),
    Kind.move when hidden || low => tr(
      'Done! Moved to {name}. Your budgets stay the same. 👌',
      has(into),
    ),
    Kind.move => tr(
      'Done! {name} now has {money}. Your budgets stay the same. 👌',
      has(into),
    ),
    _ => '',
  };
  return '$said$check';
}

/// What the chat asks about [m].
String moneyQuestion(MoneyMessage m) {
  final loan = {'who': m.person ?? '', 'money': rm(m.owed)};
  return switch (m.ask) {
    Ask.own => tr(
      'This looks like your own money, so I won’t show it to your family. Add it to your own records?',
    ),
    Ask.inOrOut => tr('Did this come in, or did you pay it?'),
    Ask.direction => tr('Did you lend it, or borrow it?'),
    Ask.person when m.kind == Kind.lend => tr('Who did you lend it to?'),
    Ask.person => tr('Who did you borrow it from?'),
    Ask.amount when m.owed > 0 && m.kind == Kind.paidBack => tr(
      '{who} owes you {money}. How much came back?',
      loan,
    ),
    Ask.amount when m.owed > 0 => tr(
      'You owe {who} {money}. How much did you pay?',
      loan,
    ),
    Ask.amount => tr('How much was it? Just send the amount, like “50”.'),
    Ask.debt when m.kind == Kind.paidBack => tr(
      'I don’t have a loan to {who}. What was this?',
      loan,
    ),
    Ask.debt => tr('I don’t have a debt to {who}. What was this?', loan),
    Ask.tooMuch when m.kind == Kind.paidBack => tr(
      '{who} only owes you {money}. How much of it was for that?',
      loan,
    ),
    Ask.tooMuch => tr(
      'You only owe {who} {money}. How much of it was for that?',
      loan,
    ),
    Ask.from => tr('Which wallet did it come out of?'),
    Ask.to || Ask.into => tr('Which wallet did it go into?'),
    null => '',
  };
}
