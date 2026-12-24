import 'book.dart';
import 'models.dart';
import 'money.dart';
import 'money_parser.dart';

/// The person's own message, as it stays in the talk.
String moneyTitle(Kind kind, {String? person, String? to, bool cash = false}) =>
    switch (kind) {
      Kind.lend => 'Lent $person',
      Kind.borrow => 'Borrowed from $person',
      Kind.paidBack => '$person paid me back',
      Kind.payBack => 'Paid $person back',
      Kind.move when cash => 'Took out cash',
      Kind.move when to != null => 'Moved to $to',
      Kind.move => 'Moved money',
      _ => 'Money in',
    };

/// Answers money in, a loan or a move that was written in the chat. Worked out
/// from the records each time, like the replies to spends. With [hidden], no
/// amount in a wallet is said.
String moneyReply(Book book, Entry entry, {required bool hidden}) {
  final wallet = book.wallet(entry.wallet);
  final debt = book.debts.where((d) => d.id == entry.debt).firstOrNull;
  final person = debt?.person ?? '';
  // Everything between the two of us, also from other loans.
  final owed = debt == null
      ? 0
      : book
            .debtsWith(person, toMe: debt.owedToMe)
            .fold(0, (sum, d) => sum + book.owed(d, until: entry));
  String has(Wallet? w) =>
      '${w?.name} now has '
      '${rm(book.balance(w?.id ?? '', until: entry))}';
  final low =
      wallet != null &&
      entry.kind.sign < 0 &&
      book.balance(wallet.id, until: entry) < 0;
  final check = low
      ? ' ${wallet.name} is below zero now, so check its amount in Wallets.'
      : '';
  return switch (entry.kind) {
    Kind.income when hidden => 'Nice! Added to ${wallet?.name}. 🎉',
    Kind.income => 'Nice! ${has(wallet)}. 🎉',
    Kind.lend when owed > entry.sen =>
      'Noted! $person owes you ${rm(owed)} in all now. 👌$check',
    Kind.lend =>
      'Noted! $person owes you ${rm(owed)}. I’ll remember it. 👌'
          '$check',
    Kind.borrow when owed > entry.sen =>
      'Noted. You owe $person ${rm(owed)} in all now. 👀',
    Kind.borrow => 'Noted. You owe $person ${rm(owed)}. I’ll remember it. 👀',
    Kind.paidBack when owed == 0 => 'All settled with $person! 🎉',
    Kind.paidBack => 'Got it! $person still owes you ${rm(owed)}. 👍',
    Kind.payBack when owed == 0 =>
      'All settled! You owe $person nothing now. 🎉$check',
    Kind.payBack => 'Got it! You still owe $person ${rm(owed)}. 👍$check',
    Kind.move when hidden || low =>
      'Done! Moved to ${book.wallet(entry.to)?.name}. Your budgets stay the '
          'same. 👌$check',
    Kind.move =>
      'Done! ${has(book.wallet(entry.to))}. Your budgets stay the same. 👌',
    _ => '',
  };
}

/// What the chat asks about [m].
String moneyQuestion(MoneyMessage m) => switch (m.ask) {
  Ask.own =>
    'This looks like your own money, so I won’t show it to your family. Add it '
        'to your own records?',
  Ask.inOrOut => 'Did this come in, or did you pay it?',
  Ask.direction => 'Did you lend it, or borrow it?',
  Ask.person when m.kind == Kind.lend => 'Who did you lend it to?',
  Ask.person => 'Who did you borrow it from?',
  Ask.amount when m.owed > 0 && m.kind == Kind.paidBack =>
    '${m.person} owes you ${rm(m.owed)}. How much came back?',
  Ask.amount when m.owed > 0 =>
    'You owe ${m.person} ${rm(m.owed)}. How much did you pay?',
  Ask.amount => 'How much was it? Just send the amount, like “50”.',
  Ask.debt when m.kind == Kind.paidBack =>
    'I don’t have a loan to ${m.person}. What was this?',
  Ask.debt => 'I don’t have a debt to ${m.person}. What was this?',
  Ask.tooMuch when m.kind == Kind.paidBack =>
    '${m.person} only owes you ${rm(m.owed)}. How much of it was for that?',
  Ask.tooMuch =>
    'You only owe ${m.person} ${rm(m.owed)}. How much of it was for that?',
  Ask.from => 'Which wallet did it come out of?',
  Ask.to || Ask.into => 'Which wallet did it go into?',
  null => '',
};
