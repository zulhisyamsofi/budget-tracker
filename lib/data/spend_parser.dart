import 'language.dart';
import 'models.dart';
import 'money.dart';
import 'small_talk.dart';

class ParsedSpend {
  const ParsedSpend({
    this.sen,
    this.name = '',
    this.budget,
    this.suggest,
    this.bill,
    this.either = const [],
  });
  final int? sen;
  final String name;
  final String? budget;

  /// The usual budget it belongs to, when the person has none like it.
  final String? suggest;

  /// The remembered bill this is, when the name matches one exactly.
  final Bill? bill;

  /// The private and the shared budget with the same name, when it is for one
  /// of these two and only the person knows which.
  final List<String> either;
}

/// Words that point at one of the usual budgets, in English and Malay.
const _words = {
  'groceries':
      'grocery grocer market supermarket runcit pasar pasaraya dapur milk susu rice beras vegetable veggie sayur fruit buah egg telur chicken ayam fish ikan meat daging flour tepung detergent tissue aeon lotus tesco jaya mydin econsave speedmart nsk giant bread cheese butter yogurt yoghurt cereal sugar gula garam onion bawang potato kentang tofu tauhu tempe udang sotong prawn cili halia serai banana pisang shampoo soap sabun toothpaste diaper pampers',
  'eating':
      'eat ate eating lunch dinner breakfast bfast brekkie brekfast brunch supper sarapan coffee kopi tea teh food cafe restaurant restoran nasi mee mi laksa satay roti drink minum snack mamak makan pizza burger sushi ramen noodle sandwich cake cheesecake cupcake shortcake pancake waffle brownie brownies cookie cookies tart tiramisu muffin pudding kek dessert boba mcd mcdonald kfc starbucks zus tealive foodpanda grabfood mixue chagee pasta spaghetti steak soup sup bakso bihun kuetiau tosai murtabak rojak cendol steamboat bbq bakery donut doughnut croissant latte cappuccino americano matcha juice jus marrybrown dominos subway takeaway tapau buffet gepuk geprek penyet goreng coke cola pepsi sprite milo nescafe bakar percik rendang gulai tomyam fried grilled roast roasted briyani biryani beriani tandoori kandar kerabu laksam lontong lemang ketupat lekor sate wantan wonton dumpling gyoza kebab shawarma teppanyaki teriyaki katsu tempura bibimbap claypot hotpot popia popiah apam pau cakoi soto pecel lalapan paprik chop curry nugget nandos texas oldtown gembus iftar sahur makanan minuman kuih bubur kari sup ais jajan bagel popcorn',
  'transport':
      'petrol toll tol parking grab bus bas train taxi teksi cab bensin lrt mrt ktm fuel minyak flight tyre tayar mechanic uber shell petronas petron caltex tng rapidkl diesel ets monorail ferry airasia bolt indrive carpark roadtax puspakom motorcycle pengangkutan tambang kereta motosikal bengkel',
  billsBudget:
      'electricity electric elektrik tnb internet wifi broadband unifi maxis celcom digi rent sewa insurance insurans subscription astro umobile hotlink postpaid prepaid topup mortgage loan syabas sewerage telefon langganan',
  'fun':
      'movie cinema wayang game concert book buku toy gift hadiah karaoke hobby netflix spotify holiday steam playstation nintendo disney bowling badminton futsal arcade zoo gsc tgv museum hotel airbnb hiburan filem konsert permainan mainan hobi cuti percutian',
  'health':
      'clinic klinik doctor doktor medicine ubat gym dentist pharmacy farmasi vitamin hospital panadol guardian watsons dental physio vaccine vaksin supplement paracetamol medication meds kesihatan rawatan gigi pergigian',
};

/// Words that mean something else together. Null is for asking.
const _phrases = {
  'chicken rice': 'eating',
  'ice cream': 'eating',
  'milk tea': 'eating',
  'grab food': 'eating',
  'food panda': 'eating',
  'touch n go': 'transport',
  'fried chicken': 'eating',
  'fish and chips': 'eating',
  'fish & chips': 'eating',
  'egg tart': 'eating',
  'minyak goreng': 'groceries',
  'tepung goreng': 'groceries',
  'serbuk kari': 'groceries',
  'curry powder': 'groceries',
  'curry paste': 'groceries',
  'ayam goreng': 'eating',
  'ayam masak': 'eating',
  'ikan masak': 'eating',
  'daging masak': 'eating',
  'udang masak': 'eating',
  'sotong masak': 'eating',
  'ayam kunyit': 'eating',
  'ayam kicap': 'eating',
  'ayam gunting': 'eating',
  'masak lemak': 'eating',
  'masak merah': 'eating',
  'asam pedas': 'eating',
  'tom yam': 'eating',
  'tom yum': 'eating',
  'butter chicken': 'eating',
  'salted egg': 'eating',
  'sweet and sour': 'eating',
  'kung pao': 'eating',
  'crispy chicken': 'eating',
  'char siew': 'eating',
  'secret recipe': 'eating',
  'kenny rogers': 'eating',
  'gigi coffee': 'eating',
  'ikan bakar': 'eating',
  'dim sum': 'eating',
  'teh ais': 'eating',
  'air tebu': 'eating',
  'coffee beans': 'groceries',
  'coffee powder': 'groceries',
  'tea bags': 'groceries',
  'night market': 'eating',
  'pasar malam': 'eating',
  'ubat gigi': 'groceries',
  'berus gigi': 'groceries',
  'minyak masak': 'groceries',
  'minyak hitam': 'transport',
  'cuci kereta': 'transport',
  'cukai jalan': 'transport',
  'mainan kucing': null,
  'makanan kucing': null,
  'makanan anjing': null,
  'makanan bayi': null,
  'cooking oil': 'groceries',
  'cooking gas': 'groceries',
  'engine oil': 'transport',
  'road tax': 'transport',
  'car park': 'transport',
  'indah water': billsBudget,
  'top up': null,
  'rice cooker': null,
  'coffee machine': null,
  'coffee table': null,
  'phone case': null,
  'car wash': 'transport',
  'car service': 'transport',
  'cat food': null,
  'dog food': null,
  'pet food': null,
  'baby food': null,
  'gift card': null,
};

/// Other names for the usual categories. Someone who makes "Food" finds lunch
/// in it.
const _kinds = {
  'groceries': 'grocery|barang dapur',
  'eating': 'food|meals|dining|eat|eating|makan|makanan|makan minum',
  'transport': 'transportation|car|kereta',
  billsBudget: 'bill|utilities|utility|utiliti',
  'fun': 'entertainment|leisure|hiburan',
  'health': 'medical|kesihatan',
};

/// The usual category that [name] is another name of: "Food & drinks" is, and
/// "Cat food" is none.
String? usualFor(String name) {
  final low = _clean(name);
  final first = low.split(RegExp(r'\s*(?:[&/,+]|\s(?:and|dan)\s)\s*')).first;
  for (final MapEntry(:key, :value) in starterBudgets.entries) {
    final names = {
      for (final n in inEvery(value)) _clean(n),
      ..._kinds[key]!.split('|'),
    };
    if (names.contains(low) || names.contains(first)) return key;
  }
  return null;
}

/// The one of [budgets] that stands for [id], a category or a usual one.
String? _among(String? id, Iterable<Budget> budgets) => _there(id, budgets)?.id;

/// The budget that [id] stands for. One the app knows by heart can be private
/// or shared, and has another id then.
Budget? _there(String? id, Iterable<Budget> budgets) => id == null
    ? null
    : budgets.where((b) => b.id == id).firstOrNull ??
          budgets.where((b) => plainId(b.id) == plainId(id)).firstOrNull ??
          budgets.where((b) => usualFor(b.plainName) == id).firstOrNull;

/// Too common to tell one spend or category from another.
const _common = {'the', 'and', 'for', 'out', 'with', 'from', 'other', 'my'};

/// "groceries", "grocery" and "Grocery" are the same word.
String _stem(String word) => word.length > 4 && word.endsWith('ies')
    ? '${word.substring(0, word.length - 3)}y'
    : word.length > 3 && word.endsWith('s') && !word.endsWith('ss')
    ? word.substring(0, word.length - 1)
    : word;

Set<String> _stems(String text) => {
  for (final w in _clean(text).split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)))
    if (w.length > 1 && !_common.contains(w)) _stem(w),
};

final _known = {
  for (final MapEntry(:key, :value) in _words.entries)
    key: {for (final w in value.split(' ')) _stem(w)},
};

String? _only(Set<String> found) => found.length == 1 ? found.single : null;

/// The budget whose own name is in [words], if there is just one.
String? _named(Set<String> words, Iterable<Budget> budgets) => _only({
  for (final b in budgets)
    if (_stems(b.savedName).any(words.contains)) b.id,
});

String? _phrase(String low) =>
    _phrases.keys.where((p) => ' $low '.contains(' $p ')).firstOrNull;

/// The usual budget these words belong to. Null when they fit none, or pull
/// two ways.
String? _usual(String low, Set<String> words) {
  if (_phrase(low) case final phrase?) return _phrases[phrase];
  final found = {
    for (final MapEntry(:key, :value) in _known.entries)
      if (words.any(value.contains)) key,
  };
  // "Nasi ayam" and "fish burger" are meals. "Market lunch" could be either.
  if (found.length == 2 &&
      found.containsAll(const ['groceries', 'eating']) &&
      !words.any(const {'grocery', 'market', 'supermarket'}.contains)) {
    return 'eating';
  }
  return _only(found.isEmpty ? _slips(words) : found);
}

/// Everyday words that look like a typo of another word.
final _noTypos =
    'american baker bead berani bowing bunch concerto desert diner dont dumping fight file fired four friend fruity gram grille hostel hotspot jajang kadar kerbau late latter launch lempang mama match move paper paprika past pawn peel piazza polo redang renang saba sabung sack seam sell stalk stamp stay steamy stem streak stream sugary super tahu temp temper temple tran uang undang'
        .split(' ')
        .toSet();

/// The usual budgets of words with a typo, such as "lnch" or "petrl". Only a
/// letter that is missing, doubled or swapped: "pasta" is no "paste".
Set<String> _slips(Set<String> words) => {
  for (final w in words)
    if (w.length > 3 && !_noTypos.contains(w))
      for (final MapEntry(:key, :value) in _known.entries)
        if (value.any(
          (k) =>
              k.length > 4 &&
              oneSlip(w, k) &&
              (w.length != k.length || _sameLetters(w, k)),
        ))
          key,
};

bool _sameLetters(String a, String b) =>
    (a.split('')..sort()).join() == (b.split('')..sort()).join();

/// What the person chose where the word lists say something else or nothing.
/// After moving "Grab" to Eating out, "Grab home" goes there too. The earlier
/// spend with the most words in common wins, then the newest.
String? _corrected(String low, Set<String> words, Iterable<Entry> history) {
  final chosen = <String, Entry>{};
  for (final e in history) {
    if (e.kind == Kind.spend && e.budget != null) chosen[_clean(e.label)] = e;
  }
  String? budget;
  // A phrase such as "ice cream" says more than one word does.
  var most = _phrase(low) == null ? 1 : 2;
  for (final MapEntry(key: label, value: e) in chosen.entries) {
    final said = _stems(label);
    if (said.length < most || !words.containsAll(said)) continue;
    if (_usual(label, said) == plainId(e.budget!)) continue;
    most = said.length;
    budget = e.budget;
  }
  return budget;
}

/// The budget of earlier spends that share a longer word with this one, when
/// they all agree.
String? _before(Set<String> words, Iterable<Entry> history) {
  final telling = words.where((w) => w.length > 3).toSet();
  if (telling.isEmpty) return null;
  return _only({
    for (final e in history)
      if (e.kind == Kind.spend && _stems(e.label).any(telling.contains))
        ?e.budget,
  });
}

/// Reads a category from an answer such as "food" or "put it under fun".
String? parseBudget(
  String text,
  Iterable<Budget> budgets, [
  Iterable<Entry> history = const [],
]) {
  final low = _clean(text.replaceAll(RegExp(r'[.!?,;“”"]+'), ' '));
  for (final b in budgets) {
    if (_clean(b.name) == low) return b.id;
  }
  for (final b in budgets) {
    if (b.names.any((n) => _clean(n) == low)) return b.id;
  }
  final words = _stems(low);
  final found =
      _named(words, budgets) ??
      _only({
        for (final b in budgets)
          if (_stems(
            '${b.name} ${b.savedName}',
          ).any((n) => words.any((w) => w.length > 2 && n.startsWith(w))))
            b.id,
      }) ??
      _usual(low, words) ??
      _before(words, history);
  return _among(found, budgets);
}

String _clean(String text) =>
    text.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

/// Reads a message such as "Lunch 18" or "Claude100 200".
///
/// The amount is the number that ends the message, or else the first one that
/// stands on its own: "2 coffees 15" and "15 for 2 coffees" are both 15. A
/// number joined to letters, like the 100 in "Claude100", is part of the name.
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
    final fromStart =
        !withRm && parts.isNotEmpty && parseSen(parts.last) == null;
    for (var n = parts.length - 1; n >= 0 && sen == null; n--) {
      final i = fromStart ? parts.length - 1 - n : n;
      final joined = parts[i].toLowerCase().contains('rm');
      final apart = i > 0 && parts[i - 1].toLowerCase() == 'rm';
      if (withRm && !joined && !apart) continue;
      final value = parseSen(parts[i]);
      if (value == null) continue;
      sen = value;
      parts.removeRange(apart ? i - 1 : i, i + 1);
    }
  }
  // What went to a deleted category says nothing about where this goes.
  final there = {for (final b in budgets) plainId(b.id)};
  history = [
    for (final e in history)
      if (e.budget case final id? when there.contains(plainId(id))) e,
  ];
  final name = parts.join(' ');
  final low = _clean(name);
  if (low.isEmpty) return ParsedSpend(sen: sen);

  final plain = _clean(
    low.replaceAll(RegExp(r'\b(pay|paid|bayar|bills?|bil)\b'), ' '),
  );
  for (final bill in there.contains(billsBudget) ? bills : const <Bill>[]) {
    final known = _clean(bill.name);
    if (known == low || known == plain) {
      final paid = history.where((e) => e.bill == bill.id);
      final (budget, either) = _oneOf(
        paid.lastOrNull?.budget ?? billsBudget,
        budgets,
        mine: paid.where((e) => e.wallet.isNotEmpty).lastOrNull?.budget,
      );
      return ParsedSpend(
        sen: sen,
        name: bill.name,
        // Without a list of budgets, a bill is still a bill.
        budget: budget ?? (either.isEmpty ? billsBudget : null),
        either: either,
        bill: bill,
      );
    }
  }
  String? budget, mine;
  for (final entry in history) {
    if (entry.kind == Kind.spend && _clean(entry.label) == low) {
      budget = entry.budget;
      // Only one's own spends have a wallet here.
      if (entry.wallet.isNotEmpty) mine = entry.budget;
    }
  }
  for (final b in budgets) {
    budget ??= _clean(b.name) == low ? b.id : null;
  }
  for (final b in budgets) {
    budget ??= b.names.any((n) => _clean(n) == low) ? b.id : null;
  }
  final words = _stems(low);
  budget ??= _named(words, budgets);
  if (budget == null &&
      (words.contains('bill') ||
          words.contains('bil') ||
          bills.any((b) {
            final known = _clean(b.name);
            final letters = low.replaceAll(RegExp(r'\d'), '').trim();
            return ' $low '.contains(' $known ') || letters == known;
          }))) {
    budget = billsBudget;
  }
  budget ??=
      _corrected(low, words, history) ??
      _usual(low, words) ??
      _before(words, history);
  final (one, either) = _oneOf(budget, budgets, mine: mine);
  final known = one != null || either.isNotEmpty;
  return ParsedSpend(
    sen: sen,
    name: name,
    budget: one,
    either: either,
    suggest: !known && starterBudgets.containsKey(budget) ? budget : null,
  );
}

/// With a private and a shared budget of the same name, the words alone can't
/// tell which one is meant. It goes where the same thing of [mine] went before.
/// Otherwise there is no budget, and these two to ask for.
(String?, List<String>) _oneOf(
  String? id,
  Iterable<Budget> budgets, {
  String? mine,
}) {
  final found = _there(id, budgets);
  if (found == null || !found.twin) return (found?.id, const []);
  final like = _clean(found.plainName);
  final either = [
    for (final b in budgets)
      if (b.twin && _clean(b.plainName) == like) b.id,
  ];
  final before = _there(mine, budgets)?.id;
  return either.contains(before) ? (before, const []) : (null, either);
}
