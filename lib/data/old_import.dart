import 'dart:convert';
import 'dart:math';

import 'package:cryptography/dart.dart';

import 'book.dart';
import 'controller.dart';
import 'language.dart';
import 'models.dart';
import 'money.dart';
import 'old_app.dart';

/// Old category names that clearly are one of the usual budgets. Anything else
/// keeps its own name.
const _same = {
  'groceries': 'grocery|groceries|supermarket|barang dapur',
  'eating':
      'food|foods|food & drink|food & drinks|food and drink|food & dining|food & beverage|eating out|restaurant|restaurants|dining|dining out|makan|makanan|makan luar',
  'transport':
      'transport|transportation|public transport|car|vehicle|petrol|fuel|parking|taxi|kereta|pengangkutan',
  billsBudget:
      'bills|bill|bills & fees|bills & utilities|utilities|bil|bil & utiliti',
  'fun': 'fun|entertainment|leisure|hobby|hobbies|hiburan',
  'health': 'health|healthcare|medical|health & fitness|kesihatan|perubatan',
};

String _like(String name) =>
    name.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

/// Bringing records in from another app: what the person decides on the way,
/// and what is saved in the end. Nothing changes before [items] is used.
class OldImport {
  OldImport(this.old, this.data) {
    for (final r in old.records) {
      if (r.kind == OldKind.spend) {
        uses[_like(r.category)] = (uses[_like(r.category)] ?? 0) + 1;
        _names.putIfAbsent(_like(r.category), () => r.category);
      }
      for (final w in [r.wallet, if (r.to.isNotEmpty) r.to]) {
        _wallets.putIfAbsent(_like(w), () => w);
      }
      if (r.currency != ringgit) rates.putIfAbsent(r.currency, () => null);
    }
    final budgets = _budgets;
    for (final name in uses.keys) {
      into[name] =
          budgets
              .where((b) => b.names.any((n) => _like(n) == name))
              .firstOrNull
              ?.id ??
          _same.entries
              .where((e) => e.value.split('|').contains(name))
              .firstOrNull
              ?.key;
    }
  }

  final OldRecords old;
  final Controller data;

  /// How many spends each old category has. The keys are in small letters.
  final uses = <String, int>{};
  final _names = <String, String>{};
  final _wallets = <String, String>{};

  /// The budget each old category goes to. Null keeps it as one of its own.
  final into = <String, String?>{};

  /// Ringgit for one of each other currency.
  final rates = <String, double?>{};

  /// What is in each wallet today, in sen. Null when it was left empty.
  final now = <String, int?>{};

  /// The person's budgets, or the usual ones for someone without any. Of those,
  /// only the ones with spends are made.
  List<Budget> get _budgets => data.personal.budgets.isNotEmpty
      ? data.personal.budgets
      : [
          for (final MapEntry(:key, :value) in starterBudgets.entries)
            Budget(key, name: value),
        ];
  List<Budget> get budgets => _budgets;

  /// An old category as it was written, or what to call one without a name.
  String categoryName(String key) => key.isEmpty ? tr('Other') : _names[key]!;

  String targetName(String key) =>
      budgets.where((b) => b.id == into[key]).firstOrNull?.name ??
      categoryName(key);

  /// Most used first.
  List<String> get categories =>
      uses.keys.toList()..sort((a, b) => uses[b]!.compareTo(uses[a]!));

  Iterable<String> get wallets => _wallets.keys;
  String walletName(String key) => _wallets[key]!;

  /// The wallet here with the same name.
  Wallet? known(String key) => data.wallets
      .where((w) => w.names.any((n) => _like(n) == key))
      .firstOrNull;

  bool get ready => rates.values.every((r) => r != null && r > 0);

  int count(OldKind kind) => old.records.where((r) => r.kind == kind).length;

  int sen(OldRecord r) => r.currency == ringgit
      ? r.cents
      : (r.cents * (rates[r.currency] ?? 0)).round().clamp(1, maxSen);

  /// What the files alone say is in a wallet, as if it had started empty.
  int sumOf(String key) {
    var sum = 0;
    for (final r in old.records) {
      if (_like(r.wallet) == key) {
        sum += r.kind == OldKind.income ? sen(r) : -sen(r);
      }
      if (r.to.isNotEmpty && _like(r.to) == key) sum += sen(r);
    }
    return sum;
  }

  /// The same record always gets the same id, so a file that is brought in
  /// twice, or one that overlaps with the last, adds nothing twice.
  late final List<String> _ids = () {
    final seen = <String, int>{};
    return [
      for (final r in old.records)
        () {
          final said = jsonEncode([
            old.app.name,
            r.kind.name,
            r.cents,
            r.currency,
            r.when.toIso8601String(),
            _like(r.wallet),
            _like(r.to),
            _like(r.category),
            r.name,
          ]);
          final n = seen[said] = (seen[said] ?? 0) + 1;
          return const DartSha256()
              .hashSync(utf8.encode('$n $said'))
              .bytes
              .take(16)
              .map((b) => b.toRadixString(16).padLeft(2, '0'))
              .join();
        }(),
    ];
  }();

  late final Set<String> _here = {for (final e in data.personal.entries) e.id};

  /// Records that came in with an earlier import.
  late final int again = _ids.where(_here.contains).length;
  int get fresh => old.records.length - again;

  /// Everything to save, for [Controller.addOld].
  List<Item> items() {
    final book = data.personal;
    final put = <Item>[];
    if (!data.ready) {
      put.addAll([
        const Setting('ready', '1'),
        Setting('language', data.speaks.name),
      ]);
    }
    final budgetIds = <String, String>{};
    final made = <String>{};
    String? given(String category) {
      final id = into[category];
      if (id != null && !book.budgets.any((b) => b.id == id) && made.add(id)) {
        put.addAll(_budgets.where((b) => b.id == id));
      }
      return id;
    }

    String budgetOf(String category) =>
        given(category) ??
        (budgetIds[category] ??= () {
          final budget = Budget(newId(), name: _short(categoryName(category)));
          put.add(budget);
          return budget.id;
        }());

    final walletIds = <String, String>{};
    final change = <String, int>{};
    String walletOf(String name) =>
        walletIds[_like(name)] ??= known(_like(name))?.id ?? newId();

    final entries = <Entry>[];
    for (final (i, r) in old.records.indexed) {
      if (_here.contains(_ids[i])) continue;
      final from = walletOf(r.wallet);
      final to = r.to.isEmpty ? null : walletOf(r.to);
      final value = sen(r);
      change[from] =
          (change[from] ?? 0) + (r.kind == OldKind.income ? value : -value);
      if (to != null) change[to] = (change[to] ?? 0) + value;
      final category = _like(r.category);
      entries.add(
        Entry(
          _ids[i],
          kind: switch (r.kind) {
            OldKind.spend => Kind.spend,
            OldKind.income => Kind.income,
            OldKind.move => Kind.move,
          },
          sen: value,
          day: dayKey(r.when),
          // Keeps the order of those without a time.
          at: r.when.millisecondsSinceEpoch + i % 1000,
          wallet: from,
          to: to,
          label: r.kind == OldKind.move
              ? ''
              : _short(
                  r.name.isEmpty && r.kind == OldKind.spend
                      ? categoryName(category)
                      : r.name,
                ),
          budget: r.kind == OldKind.spend ? budgetOf(category) : null,
        ),
      );
    }
    if (entries.isEmpty) return const [];

    for (final MapEntry(key: name, value: id) in walletIds.entries) {
      final wallet = known(name);
      final has = wallet == null ? null : book.balance(id);
      // A wallet that was here keeps what is in it, unless told otherwise.
      final today = now[name] ?? has;
      put.add(
        Wallet(
          id,
          name:
              wallet?.savedName ??
              (inEvery(cashName).any((n) => _like(n) == name)
                  ? cashName
                  : _short(walletName(name))),
          opening: today == null
              // Files without the money in would put it below zero.
              ? max(0, -change[id]!)
              : today - change[id]! - (has ?? 0) + (wallet?.opening ?? 0),
          // Past days are worked out from the records that came along.
          since: wallet == null ? data.today : wallet.since,
          fixes: wallet?.fixes ?? const {},
          later: wallet?.later ?? false,
          limit: wallet?.limit,
        ),
      );
    }

    // These records are from before this app, so no old week is a win here, and
    // last month had no budgets to keep to.
    if (book.settings[usedSince] == null) {
      final first = book.entries.firstOrNull?.day;
      put.add(Setting(usedSince, first ?? data.today));
    }
    final last = Book.monthOf(DateTime(data.now.year, data.now.month - 1));
    final plan = 'plan $last';
    if (book.settings[plan] == null && book.spends(last).isEmpty) {
      put.add(Setting(plan, '{}'));
    }
    return [...put, ...entries];
  }
}

/// As long as a name can be typed.
String _short(String text) => text.runes.length <= 60
    ? text
    : String.fromCharCodes(text.runes.take(60)).trim();
