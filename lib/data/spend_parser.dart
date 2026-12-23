import 'models.dart';
import 'money.dart';

/// Id of the budget that holds named bills.
const billsBudget = 'bills';

class ParsedSpend {
  const ParsedSpend({this.sen, this.name = '', this.budget, this.bill});
  final int? sen;
  final String name;
  final String? budget;

  /// The remembered bill this is, when the name matches one exactly.
  final Bill? bill;
}

const _words = {
  'groceries':
      'grocery groceries market supermarket milk rice vegetables fruit eggs chicken fish',
  'eating':
      'lunch dinner breakfast brunch supper coffee kopi tea teh food cafe restaurant nasi mee roti drink drinks snack snacks mamak makan',
  'transport':
      'petrol toll parking grab bus train taxi lrt mrt ktm fuel minyak flight tyre',
  'fun':
      'movie movies cinema game games concert book books toy toys gift karaoke hobby',
  'health':
      'clinic doctor medicine gym dentist pharmacy vitamin vitamins hospital klinik',
};

String _clean(String text) =>
    text.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

/// Reads a message such as "Lunch 18" or "Claude100 200".
///
/// The amount is the last number that stands on its own. A number joined to
/// letters, like the 100 in "Claude100", is part of the name.
ParsedSpend parseSpend(
  String text, {
  Iterable<Bill> bills = const [],
  Iterable<Budget> budgets = const [],
  Iterable<Entry> history = const [],
}) {
  final parts = text
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  int? sen;
  // An amount written with RM wins over a bare number.
  for (final withRm in [true, false]) {
    for (var i = parts.length - 1; i >= 0 && sen == null; i--) {
      final joined = parts[i].toLowerCase().contains('rm');
      final apart = i > 0 && parts[i - 1].toLowerCase() == 'rm';
      if (withRm && !joined && !apart) continue;
      final value = parseSen(parts[i]);
      if (value == null) continue;
      sen = value;
      parts.removeRange(apart ? i - 1 : i, i + 1);
    }
  }
  final name = parts.join(' ');
  final low = _clean(name);
  if (low.isEmpty) return ParsedSpend(sen: sen);

  final plain = _clean(low.replaceAll(RegExp(r'\b(pay|paid|bills?)\b'), ' '));
  for (final bill in bills) {
    final known = _clean(bill.name);
    if (known == low || known == plain) {
      return ParsedSpend(
        sen: sen,
        name: bill.name,
        budget: billsBudget,
        bill: bill,
      );
    }
  }
  String? budget;
  for (final entry in history) {
    if (entry.kind == Kind.spend && _clean(entry.label) == low) {
      budget = entry.budget;
    }
  }
  final words = low.split(' ');
  for (final b in budgets) {
    budget ??= _clean(b.name) == low ? b.id : null;
  }
  if (budget == null &&
      (words.any((w) => w == 'bill' || w == 'bills') ||
          bills.any((b) {
            final known = _clean(b.name);
            final letters = low.replaceAll(RegExp(r'\d'), '').trim();
            return ' $low '.contains(' $known ') || letters == known;
          }))) {
    budget = billsBudget;
  }
  for (final MapEntry(:key, :value) in _words.entries) {
    if (budget == null && value.split(' ').any(words.contains)) budget = key;
  }
  if (budget != null && !budgets.any((b) => b.id == budget)) budget = null;
  return ParsedSpend(sen: sen, name: name, budget: budget);
}
