import 'book.dart';
import 'language.dart';
import 'models.dart';
import 'money.dart';
import 'recap.dart';

/// Answers a message that is not about a spend.
String get notASpend => tr(
  'Hmm, that doesn’t look like a spend 🤔 Write what it was, then the price, like “Lunch 18”.',
);

/// The same, where money in and loans can be written too.
String get notUnderstood => tr(
  'Hmm, I didn’t get that 🤔 Try “Lunch 18”, “Salary 5000” or “Lent Ali 50”.',
);

/// How a budget is doing right after a spend.
enum Mood { noPlan, fine, half, low, empty, over, billsPaid }

/// What the usual budgets were spent on.
const _faces = {
  'groceries': ['🛒', '🥦'],
  'eating': ['😋', '🍜'],
  'transport': ['🚗', '⛽'],
  billsBudget: ['👌', '😌'],
  'fun': ['🎈', '😎'],
  'health': ['💪', '🍀'],
};

/// Answers [entry], which was taken from [budget]. Worked out from the records
/// each time, so the words and the numbers stay true when one is changed.
({Mood mood, String text}) replyTo(Book book, Budget budget, Entry entry) {
  final name = budget.name;
  final spent = book.spentAfter(entry);
  final left = budget.monthly - spent;
  final before = left + entry.sen;
  final bills = budget.id == billsBudget;
  final planned = budget.monthly > 0;
  final money = rm(planned ? left.abs() : spent);
  final days = switch (daysLeft(parseDay(entry.day))) {
    0 => tr('and today is the last day'),
    1 => tr('with 1 day to go'),
    final n => tr('with {count} days to go', {'count': n}),
  };

  final mood = bills && book.paidLastBill(entry) && (!planned || left >= 0)
      ? Mood.billsPaid
      : !planned
      ? Mood.noPlan
      : left < 0
      ? Mood.over
      : left == 0
      ? Mood.empty
      // Bills are meant to use up their budget, so they get no reminder.
      : bills
      ? Mood.fine
      : left * 5 <= budget.monthly
      ? Mood.low
      : left * 2 <= budget.monthly && before * 2 > budget.monthly
      ? Mood.half
      : Mood.fine;
  final said = switch (mood) {
    Mood.billsPaid => ['That was the last bill. All paid for this month!'],
    Mood.noPlan => [
      'Got it! That makes {money} on {name} this month.',
      'Noted. You’ve spent {money} on {name} this month.',
    ],
    Mood.fine when bills => [
      'Got it, that one is paid. {money} left for {name}.',
      'Paid and noted! {name} still has {money} left.',
    ],
    Mood.fine => [
      'Got it! You have {money} left for {name}.',
      'Done. {name} still has {money} left.',
      'Noted! That leaves {money} for {name}.',
      'Okay, taken from {name}. {money} left.',
    ],
    Mood.half => [
      'Got it! You’re past halfway on {name}, {money} left.',
      'Noted. More than half of {name} is used, {money} left.',
    ],
    Mood.low => [
      'Heads up, {name} is running low. Only {money} left, {days}.',
      'Careful with {name}! Just {money} left, {days}.',
      'Noted, but go easy on {name}. {money} left, {days}.',
    ],
    Mood.empty => [
      'That’s all of {name} used up. Try to hold off until the 1st.',
      'Nothing left for {name} now. It starts fresh on the 1st.',
    ],
    // Only the spend that crossed the line is news.
    Mood.over when before >= 0 => [
      'Oops, that puts {name} over by {money}. Try to hold off until the 1st.',
      'Uh-oh, {name} just went over by {money}. Maybe slow down a little?',
    ],
    Mood.over => [
      '{name} is now {money} over. Can the next one wait until the 1st?',
      'Noted. That’s {money} over for {name} this month.',
    ],
  };
  final faces = switch (mood) {
    Mood.billsPaid => ['🎉'],
    Mood.noPlan || Mood.fine => _faces[budget.id] ?? ['👍', '😊'],
    Mood.half => ['👀', '🌗'],
    Mood.low => ['😬', '🐢', '🤏'],
    Mood.empty => ['😅', '😴'],
    Mood.over when before >= 0 => ['🙈', '😱'],
    Mood.over => ['💸', '🥲'],
  };
  // In turn, so that two replies in a row are not the same words.
  final turn = book.spendsUntil(entry);
  return (
    mood: mood,
    text:
        '${tr(said[turn % said.length], {'name': name, 'money': money, 'days': days})} '
        '${faces[turn % faces.length]}',
  );
}

/// Added to the reply to a spend that was paid from a pay later [wallet]: what
/// is owed on it since. Empty for any other wallet.
String owedReply(Book personal, Entry entry, String? wallet) {
  final from = personal.wallet(wallet);
  final owed = from == null ? 0 : personal.owedOn(from, until: entry);
  return owed == 0
      ? ''
      : ' ${tr('You owe {name} {money} now.', {'name': from!.name, 'money': rm(owed)})}';
}

/// Tells how a finished month went. [name] is the month's, [next] the one after.
String recapText(Recap recap, String name, String next) {
  final under = recap.plan - recap.spent;
  final values = {
    'name': name,
    'spent': rm(recap.spent),
    'money': rm(under.abs()),
    'next': next,
  };
  return recap.plan == 0
      ? tr('{name} is wrapped up! You spent {spent} in all. 👌', values)
      : under < 0
      ? tr(
          '{name} is wrapped up! You spent {spent}, {money} over plan. {next} is a fresh start. 🍀',
          values,
        )
      : under == 0
      ? tr(
          '{name} is wrapped up! You spent {spent}, exactly your plan. 🎉',
          values,
        )
      : tr(
          '{name} is wrapped up! You spent {spent}, {money} under plan. 🎉',
          values,
        );
}
