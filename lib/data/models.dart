import 'clean.dart';
import 'language.dart';

/// A calendar day with no time zone, stored as yyyy-mm-dd.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDay(String key) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key);
  if (match == null) throw const FormatException('Bad date');
  final day = DateTime(
    int.parse(match[1]!),
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
  if (dayKey(day) != key) throw const FormatException('Bad date');
  return day;
}

bool isDay(String key) {
  try {
    parseDay(key);
    return true;
  } on FormatException {
    return false;
  }
}

/// Everything saved is an [Item]: one row in the database.
sealed class Item {
  const Item(this.id);
  final String id;
  String get table;
  Map<String, Object?> toJson();
}

class Wallet extends Item {
  const Wallet(
    super.id, {
    required String name,
    this.opening = 0,
    this.since,
    this.fixes = const {},
    this.later = false,
    this.limit,
  }) : savedName = name;

  /// As it is saved. The first cash wallet is saved in English and shown in the
  /// language on screen, until the person gives it another name.
  final String savedName;
  String get name => savedName == cashName ? tr(cashName) : savedName;

  /// Every name it goes by in a message.
  Set<String> get names =>
      savedName == cashName ? inEvery(cashName) : {savedName};

  /// What was in it before any entry. Below zero is allowed, because fixing
  /// a balance moves this number.
  final int opening;

  /// The day it was added. Null for one from before this was kept.
  final String? since;

  /// What each day's fixing added to [opening], so that the days before it
  /// still show what they did. An older app leaves this out.
  final Map<String, int> fixes;

  /// Buy now, pay later, or a credit card. What is below zero in it is owed,
  /// and it holds no money of the person's own.
  final bool later;

  /// The most that can be owed on it, when the person filled it in.
  final int? limit;
  @override
  String get table => 'wallet';
  @override
  Map<String, Object?> toJson() => {
    'name': savedName,
    'opening': opening,
    if (since != null) 'since': since,
    if (fixes.isNotEmpty) 'fixes': fixes,
    if (later) 'later': true,
    'limit': ?limit,
  };
}

class Budget extends Item {
  const Budget(
    super.id, {
    required String name,
    this.monthly = 0,
    this.colour,
    this.past = false,
    this.gone = false,
    this.shared = false,
    this.twin = false,
  }) : savedName = name;

  /// As it is saved, and shared with a family. The usual ones are saved in
  /// English, and each phone shows them in its own language until someone gives
  /// them another name.
  final String savedName;
  bool get _usual => starterBudgets[plainId(id)] == savedName;

  /// The name alone, also when another one has the same.
  String get plainName => _usual ? tr(savedName) : savedName;
  String get name => twin
      ? '$plainName (${shared ? tr('Shared') : tr('Private')})'
      : plainName;

  /// Every name it goes by in a message.
  Set<String> get names => {
    ..._usual ? inEvery(savedName) : {savedName},
    if (twin) name,
  };

  /// 0 means not set yet.
  final int monthly;

  /// As RRGGBB, or null for one the app picks.
  final int? colour;

  /// This became a shared category. Spends from before then stay in this
  /// private one, out of sight while the shared one is there.
  final bool past;

  /// Whether the family has it, and whether there is a private and a shared one
  /// with this name. Only known on screen, see [joinBooks].
  final bool shared, twin;

  /// Deleted. Kept so that old records still show its name and colour.
  final bool gone;
  @override
  String get table => 'budget';
  @override
  Map<String, Object?> toJson() => {
    'name': savedName,
    'monthly': monthly,
    'colour': ?colour,
    if (past) 'past': true,
    if (gone) 'gone': true,
  };

  Budget change({
    String? id,
    int? monthly,
    int? colour,
    bool? past,
    bool? shared,
    bool? twin,
    bool? gone,
  }) => Budget(
    id ?? this.id,
    name: savedName,
    monthly: monthly ?? this.monthly,
    colour: colour ?? this.colour,
    past: past ?? this.past,
    shared: shared ?? this.shared,
    twin: twin ?? this.twin,
    gone: gone ?? this.gone,
  );
}

/// A remembered bill name.
class Bill extends Item {
  const Bill(super.id, {required this.name});
  final String name;
  @override
  String get table => 'bill';
  @override
  Map<String, Object?> toJson() => {'name': name};
}

class Debt extends Item {
  const Debt(super.id, {required this.person, required this.owedToMe});
  final String person;
  final bool owedToMe;
  @override
  String get table => 'debt';
  @override
  Map<String, Object?> toJson() => {'person': person, 'owedToMe': owedToMe};
}

class Jar extends Item {
  const Jar(
    super.id, {
    required this.name,
    required this.target,
    this.done = false,
  });
  final String name;
  final int target;

  /// Finished or removed. Kept so that old records still show its name.
  final bool done;
  @override
  String get table => 'jar';
  @override
  Map<String, Object?> toJson() => {
    'name': name,
    'target': target,
    'done': done,
  };
}

enum Kind {
  spend(-1),
  income(1),

  /// Opens a debt: I lent money out, or I borrowed it.
  lend(-1),
  borrow(1),

  /// Pays a debt back: they paid me, or I paid them.
  paidBack(1),
  payBack(-1),

  /// Into and out of a savings jar.
  save(-1),
  unsave(1),

  /// My side of a family record: what it took from or gave to my wallet.
  /// The family never sees these.
  toFamily(-1),
  fromFamily(1),

  /// Between two of my own wallets: out of [Entry.wallet], into [Entry.to].
  move(-1);

  const Kind(this.sign);

  /// Effect on [Entry.wallet].
  final int sign;

  bool get ofFamily => this == toFamily || this == fromFamily;
}

/// One movement of money. Balances are always worked out from these.
class Entry extends Item {
  const Entry(
    super.id, {
    required this.kind,
    required this.sen,
    required this.day,
    required this.at,
    this.wallet = '',
    this.label = '',
    this.budget,
    this.bill,
    this.debt,
    this.jar,
    this.to,
    this.extra = 0,
    this.by,
  });
  final Kind kind;
  final int sen;
  final String day;

  /// When it was written, in milliseconds. Orders entries within a day.
  final int at;

  /// Empty on a family record: whose wallet paid stays on their phone.
  final String wallet;

  /// What it was called. A loan, a payment or a move that was written in the chat
  /// keeps its message here, and then shows as one.
  final String label;
  final String? budget, bill, debt, jar;

  /// The wallet that a [Kind.move] went into.
  final String? to;

  /// The part of a payment to a pay later wallet above what was owed here, such
  /// as fees or a spend that was never written down. It left [wallet], but
  /// [to] is no more than settled.
  final int extra;

  /// What came into [to].
  int get arrived => sen - extra;

  /// The family member who added it, or null for a private one. Filled in from
  /// the signed record, so it is not part of [toJson].
  final String? by;

  /// A copy. An empty [wallet], [budget], [bill] or [jar] takes it off.
  Entry change({
    Kind? kind,
    String? wallet,
    String? label,
    String? budget,
    String? bill,
    String? jar,
  }) {
    String? or(String? now, String? was) => now == '' ? null : now ?? was;
    return Entry(
      id,
      kind: kind ?? this.kind,
      sen: sen,
      day: day,
      at: at,
      wallet: wallet ?? this.wallet,
      label: label ?? this.label,
      budget: or(budget, this.budget),
      bill: or(bill, this.bill),
      debt: debt,
      jar: or(jar, this.jar),
      to: to,
      extra: extra,
      by: by,
    );
  }

  @override
  String get table => 'entry';
  @override
  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'sen': sen,
    'day': day,
    'at': at,
    if (wallet.isNotEmpty) 'wallet': wallet,
    if (label.isNotEmpty) 'label': label,
    if (budget != null) 'budget': budget,
    if (bill != null) 'bill': bill,
    if (debt != null) 'debt': debt,
    if (jar != null) 'jar': jar,
    if (to != null) 'to': to,
    if (extra > 0) 'extra': extra,
  };
}

/// Preferences for this device: look, and whether the app has been set up.
class Setting extends Item {
  const Setting(super.id, this.value);
  final String value;
  @override
  String get table => 'setting';
  @override
  Map<String, Object?> toJson() => {'value': value};
}

/// Someone in the family, under the name they chose.
class Member extends Item {
  const Member(super.id, {required this.name});
  final String name;
  @override
  String get table => 'member';
  @override
  Map<String, Object?> toJson() => {'name': name};
}

/// What a family member feels about someone's spend. One for each member and
/// spend, so choosing another emoji replaces it.
class Reaction extends Item {
  Reaction({required this.entry, required this.by, required this.emoji})
    : super('$entry $by');
  final String entry, by, emoji;
  @override
  String get table => 'reaction';
  @override
  Map<String, Object?> toJson() => {'entry': entry, 'emoji': emoji};
}

Item itemFromJson(
  String table,
  String id,
  Map<String, Object?> j, {
  String? by,
}) {
  T get<T>(String key) => switch (j[key]) {
    final T value => value,
    _ => throw FormatException('Bad $table $key'),
  };
  if (id.isEmpty) throw const FormatException('Missing id');
  int money(String key, {bool signed = false, Map<String, Object?>? from}) {
    final value = switch ((from ?? j)[key]) {
      final int value => value,
      _ => throw FormatException('Bad $table $key'),
    };
    // What a wallet started with moves by its whole balance when that is put
    // right, so it can be more than the most that one record holds.
    if ((value < 0 && !signed) ||
        value.abs() > (signed ? 1000000000000000 : 99999999999)) {
      throw FormatException('Bad $table $key');
    }
    return value;
  }

  return switch (table) {
    'wallet' => Wallet(
      id,
      name: cleanText(get('name')),
      opening: money('opening', signed: true),
      since: switch (get<String?>('since')) {
        final day? => dayKey(parseDay(day)),
        null => null,
      },
      fixes: {
        if (get<Map<String, Object?>?>('fixes') case final fixes?)
          for (final day in fixes.keys)
            dayKey(parseDay(day)): money(day, signed: true, from: fixes),
      },
      later: get<bool?>('later') ?? false,
      limit: j['limit'] == null ? null : money('limit'),
    ),
    'budget' => Budget(
      id,
      name: cleanText(get('name')),
      monthly: money('monthly'),
      colour: switch (get<int?>('colour')) {
        final c? when c < 0 || c > 0xFFFFFF => throw FormatException(
          'Bad $table colour',
        ),
        final c => c,
      },
      past: get<bool?>('past') ?? false,
      gone: get<bool?>('gone') ?? false,
    ),
    'bill' => Bill(id, name: cleanText(get('name'))),
    'debt' => Debt(
      id,
      person: cleanText(get('person')),
      owedToMe: get('owedToMe'),
    ),
    'jar' => Jar(
      id,
      name: cleanText(get('name')),
      target: money('target'),
      done: get('done'),
    ),
    'member' => Member(id, name: cleanText(get('name'))),
    'setting' => Setting(id, get('value')),
    'entry' => Entry(
      id,
      kind:
          Kind.values.asNameMap()[get<String>('kind')] ??
          (throw const FormatException('Bad entry kind')),
      sen: money('sen'),
      day: dayKey(parseDay(get('day'))),
      at: get('at'),
      wallet: get<String?>('wallet') ?? '',
      label: cleanText(get<String?>('label') ?? ''),
      budget: get('budget'),
      bill: get('bill'),
      debt: get('debt'),
      jar: get('jar'),
      to: get('to'),
      extra: j['extra'] == null ? 0 : money('extra'),
      by: by,
    ),
    'reaction' => Reaction(
      entry: get('entry'),
      by: by ?? (throw const FormatException('Reaction by nobody')),
      emoji: switch (get<String>('emoji')) {
        final e when e.isNotEmpty && e.length <= 16 && cleanText(e) == e => e,
        _ => throw const FormatException('Bad reaction emoji'),
      },
    ),
    _ => throw FormatException('Unknown $table'),
  };
}

/// Whether [item] can be real. For what comes from outside: a file, or someone
/// else's phone. A date far off would make the list of months endless.
bool believable(Item item) =>
    item is! Entry ||
    item.day.compareTo('1970') >= 0 && item.day.compareTo('2200') < 0;

/// Id of the budget that holds named bills.
const billsBudget = 'bills';

/// Goes before the id of a private budget on screen when the family has one
/// with the same id, as with the usual ones. It is never saved on a budget.
const apart = '~';
String plainId(String id) => id.startsWith(apart) ? id.substring(1) : id;
bool isBills(String? id) => id != null && plainId(id) == billsBudget;

/// The name of money in that came with no words of its own. Saved in English and
/// shown in the language on screen.
const moneyIn = 'Money in';

/// The name of the wallet for cash that everyone starts with.
const cashName = 'Cash';

/// Nobody starts with these. The app knows which spends belong in them, so it
/// offers one when it is needed.
const starterBudgets = {
  'groceries': 'Groceries',
  'eating': 'Eating out',
  'transport': 'Transport',
  billsBudget: 'Bills',
  'fun': 'Fun',
  'health': 'Health',
};
