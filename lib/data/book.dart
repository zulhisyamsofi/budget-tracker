import 'dart:math';

import 'models.dart';

/// A read-only picture of everything saved, with the sums worked out.
class Book {
  Book(Iterable<Item> items) {
    for (final item in items) {
      switch (item) {
        case Wallet():
          wallets.add(item);
        case Budget():
          (item.gone ? goneBudgets : budgets).add(item);
        case Bill():
          bills.add(item);
        case Debt():
          debts.add(item);
        case Jar():
          jars.add(item);
        case Entry():
          entries.add(item);
        case Member():
          members.add(item);
        case Reaction():
          reactions.add(item);
        case Setting():
          settings[item.id] = item.value;
      }
    }
    entries.sort((a, b) {
      final day = a.day.compareTo(b.day);
      return day != 0 ? day : a.at.compareTo(b.at);
    });
  }

  final wallets = <Wallet>[];
  final budgets = <Budget>[];

  /// Private budgets that made way for a shared one, and usual ones that nobody
  /// needed yet. Records still find them, and no list shows them.
  final hidden = <Budget>[];

  /// Deleted ones that records still point at.
  final goneBudgets = <Budget>[];
  final bills = <Bill>[];
  final debts = <Debt>[];
  final jars = <Jar>[];
  final members = <Member>[];
  final reactions = <Reaction>[];
  final settings = <String, String>{};

  /// Oldest first.
  final entries = <Entry>[];

  Iterable<Item> get items => [
    ...wallets,
    ...budgets,
    ...goneBudgets,
    ...bills,
    ...debts,
    ...jars,
    ...entries,
    ...members,
    ...reactions,
    for (final MapEntry(:key, :value) in settings.entries) Setting(key, value),
  ];

  /// Also one that is hidden or deleted, because its records keep it.
  Budget? budget(String? id) =>
      everyBudget.where((b) => b.id == id).firstOrNull;
  Iterable<Budget> get everyBudget =>
      budgets.followedBy(hidden).followedBy(goneBudgets);

  /// Whether named bills still have a category to go to.
  bool get keepsBills => budgets.any((b) => isBills(b.id));

  /// [id], and the private budget that [id] took the place of.
  Set<String> alike(String id) => {
    id,
    for (final b in hidden)
      if (b.id == '$apart$id') b.id,
  };

  /// The budget on show that [id] stands for now.
  Budget? onShow(String? id) {
    if (id == null) return null;
    final plain = plainId(id);
    for (final like in {id, plain, '$apart$plain'}) {
      if (budgets.where((b) => b.id == like).firstOrNull case final b?) {
        return b;
      }
    }
    return null;
  }

  Wallet? wallet(String? id) => wallets.where((w) => w.id == id).firstOrNull;

  Member? member(String? id) => members.where((m) => m.id == id).firstOrNull;

  /// In the same order on every phone.
  List<Reaction> reactionsTo(Entry entry) =>
      reactions.where((r) => r.entry == entry.id).toList()
        ..sort((a, b) => a.by.compareTo(b.by));

  /// What is in [wallet], or was in it right after [until].
  int balance(String wallet, {Entry? until}) {
    var sum = this.wallet(wallet)?.opening ?? 0;
    for (final e in entries) {
      if (e.wallet == wallet) sum += e.kind.sign * e.sen;
      if (e.to == wallet) sum += e.arrived;
      if (e.id == until?.id) break;
    }
    return sum;
  }

  /// Wallets with money of the person's own. There is always at least one.
  List<Wallet> get ownWallets => switch (wallets.where((w) => !w.later)) {
    final own when own.isNotEmpty => own.toList(),
    _ => wallets,
  };

  int get allWallets =>
      wallets.where((w) => !w.later).fold(0, (sum, w) => sum + balance(w.id));

  /// What is owed on a pay later wallet, or was right after [until].
  int owedOn(Wallet wallet, {Entry? until}) =>
      wallet.later ? max(0, -balance(wallet.id, until: until)) : 0;

  /// What is owed on all pay later wallets.
  int get owedLater => wallets.fold(0, (sum, w) => sum + owedOn(w));

  /// The first day that something is known about [wallet], or null when nothing
  /// is. One from before that day was kept counts from the first record of all,
  /// so that it is not missing from the sum.
  String? walletSince(Wallet wallet) {
    final since = wallet.since;
    if (since == null) return entries.firstOrNull?.day;
    final first = entries
        .where((e) => e.wallet == wallet.id || e.to == wallet.id)
        .firstOrNull
        ?.day;
    return first != null && first.compareTo(since) < 0 ? first : since;
  }

  /// The first day that [balanceOn] knows any wallet.
  String? get walletsSince => wallets
      .map(walletSince)
      .nonNulls
      .fold(null, (a, b) => a == null || b.compareTo(a) < 0 ? b : a);

  /// What was in [wallet] when [day] ended, or null before it was there.
  int? balanceOn(Wallet wallet, String day) {
    final since = walletSince(wallet);
    if (since == null || day.compareTo(since) < 0) return null;
    var sum = wallet.opening;
    for (final MapEntry(key: fixed, value: sen) in wallet.fixes.entries) {
      if (fixed.compareTo(day) > 0) sum -= sen;
    }
    for (final e in entries) {
      if (e.day.compareTo(day) > 0) break;
      if (e.wallet == wallet.id) sum += e.kind.sign * e.sen;
      if (e.to == wallet.id) sum += e.arrived;
    }
    return sum;
  }

  static String monthOf(DateTime day) => dayKey(day).substring(0, 7);

  Iterable<Entry> spends(String month) =>
      entries.where((e) => e.kind == Kind.spend && e.day.startsWith(month));

  int spent(String budget, String month) => spends(
    month,
  ).where((e) => e.budget == budget).fold(0, (sum, e) => sum + e.sen);

  int left(Budget b, String month) => b.monthly - spent(b.id, month);

  /// The [count] budgets used most in the last 90 days, in their usual order.
  /// [also] is always one of them.
  List<Budget> mostUsed(int count, DateTime today, {String? also}) {
    if (budgets.length <= count) return budgets;
    final from = dayKey(DateTime(today.year, today.month, today.day - 90));
    final uses = <String?, int>{};
    for (final e in entries) {
      if (e.kind == Kind.spend && e.day.compareTo(from) >= 0) {
        uses[e.budget] = (uses[e.budget] ?? 0) + 1;
      }
    }
    int rank(int i) =>
        budgets[i].id == also ? 1 << 40 : uses[budgets[i].id] ?? 0;
    final order = [for (var i = 0; i < budgets.length; i++) i]
      ..sort((a, b) {
        final use = rank(b).compareTo(rank(a));
        return use != 0 ? use : a.compareTo(b);
      });
    return [for (final i in order.take(count).toList()..sort()) budgets[i]];
  }

  /// Spends in the month of [entry], up to and including it. Worked out from
  /// the records, so an answer stays true when an older one changes.
  Iterable<Entry> _until(Entry entry) sync* {
    final month = entry.day.substring(0, 7);
    for (final e in entries) {
      if (e.kind == Kind.spend && e.day.startsWith(month)) yield e;
      if (e.id == entry.id) return;
    }
  }

  /// Spends from the budget of [entry] before it, in every month.
  Iterable<Entry> spendsBefore(Entry entry) => entries
      .takeWhile((e) => e.id != entry.id)
      .where((e) => e.kind == Kind.spend && e.budget == entry.budget);

  /// What [entry]'s budget had been used for right after it.
  int spentAfter(Entry entry) => _until(
    entry,
  ).where((e) => e.budget == entry.budget).fold(0, (sum, e) => sum + e.sen);

  /// How many spends the month had by then, with this one.
  int spendsUntil(Entry entry) => _until(entry).length;

  /// True when [entry] paid the month's last usual bill.
  bool paidLastBill(Entry entry) {
    if (entry.bill == null) return false;
    final usual = _usualBills(entry.day.substring(0, 7), entry.budget!);
    final paid = {
      for (final e in _until(entry))
        if (e.id != entry.id) e.bill,
    };
    return usual.contains(entry.bill) &&
        !paid.contains(entry.bill) &&
        usual.every((b) => b == entry.bill || paid.contains(b));
  }

  /// Budgets with an amount.
  Iterable<Budget> get planned => budgets.where((b) => b.monthly > 0);
  int planTotal() => planned.fold(0, (sum, b) => sum + b.monthly);

  /// What is left of the whole plan. Every spend comes off it, also one from a
  /// budget without an amount, so it goes below zero when too much is spent.
  /// What a deleted budget paid for stays paid for: only what went over its
  /// amount comes off.
  int leftTotal(String month) =>
      spends(month).fold(planTotal(), (sum, e) => sum - e.sen) +
      goneBudgets.fold(
        0,
        (sum, b) =>
            sum +
            min(
              b.monthly,
              alike(b.id).fold(0, (sum, id) => sum + spent(id, month)),
            ),
      );

  /// [leftTotal] in its two parts, which add up to it. The shared one is the
  /// same for everyone in the family. Null unless there are budgets with an
  /// amount on both sides.
  ({int private, int shared})? leftParts(String month) {
    if (planned.every((b) => b.shared) || planned.every((b) => !b.shared)) {
      return null;
    }
    final ours = {
      for (final b in everyBudget)
        if (b.shared) b.id,
    };
    final shared =
        planned
            .where((b) => b.shared)
            .fold<int>(0, (sum, b) => sum + b.monthly) -
        spends(month)
            .where((e) => ours.contains(e.budget))
            .fold<int>(0, (s, e) => s + e.sen) +
        goneBudgets
            .where((b) => b.shared)
            .fold<int>(0, (sum, b) => sum + min(b.monthly, spent(b.id, month)));
    return (private: leftTotal(month) - shared, shared: shared);
  }

  /// What the budgets still need in [month]. [amounts] stands in for monthly
  /// amounts not saved yet. Money already spent has left the wallets, so a
  /// budget that went over needs nothing more.
  /// [shared] takes only the shared ones, or only the private ones.
  int toSpend(
    String month, {
    Map<String, int> amounts = const {},
    bool? shared,
  }) => budgets
      .where((b) => shared == null || b.shared == shared)
      .fold(
        0,
        (sum, b) =>
            sum + max(0, (amounts[b.id] ?? b.monthly) - spent(b.id, month)),
      );

  bool billPaid(Bill bill, String month) =>
      spends(month).any((e) => e.bill == bill.id);

  /// True once every bill paid in an earlier month is paid this month too.
  bool allBillsPaid(String month, [String budget = billsBudget]) {
    final usual = _usualBills(month, budget);
    return usual.isNotEmpty &&
        bills
            .where((b) => usual.contains(b.id))
            .every((b) => billPaid(b, month));
  }

  /// Ids of the bills paid from [budget] in a month before [month].
  Set<String> _usualBills(String month, String budget) {
    final from = alike(budget);
    final before = {
      for (final e in entries)
        if (from.contains(e.budget) &&
            e.day.substring(0, 7).compareTo(month) < 0)
          e.bill,
    };
    return {
      for (final b in bills)
        if (before.contains(b.id)) b.id,
    };
  }

  /// What this bill cost last time.
  int? usual(Bill bill) =>
      entries.where((e) => e.bill == bill.id).lastOrNull?.sen;

  int owed(Debt debt, {Entry? until}) {
    var sum = 0;
    for (final e in entries) {
      if (e.debt == debt.id) {
        final opens = e.kind == Kind.lend || e.kind == Kind.borrow;
        sum += opens ? e.sen : -e.sen;
      }
      if (e.id == until?.id) break;
    }
    return sum;
  }

  /// All debts with [person] that go one way, oldest first.
  Iterable<Debt> debtsWith(String person, {required bool toMe}) {
    final like = person.trim().toLowerCase();
    return debts.where(
      (d) => d.owedToMe == toMe && d.person.trim().toLowerCase() == like,
    );
  }

  Iterable<Debt> get openDebts => debts.where((d) => owed(d) > 0);
  int owedTotal({required bool toMe}) => openDebts
      .where((d) => d.owedToMe == toMe)
      .fold(0, (sum, d) => sum + owed(d));

  /// Jars in use. A finished one comes back if undoing an old record puts
  /// money in it again, so that money is never hidden.
  Iterable<Jar> get openJars => jars.where((j) => !j.done || saved(j) != 0);
  int saved(Jar jar) => entries
      .where((e) => e.jar == jar.id)
      .fold(0, (sum, e) => sum - e.kind.sign * e.sen);

  /// How the last finished Monday-to-Sunday week went, or null when there is
  /// nothing to celebrate: no plan, nothing written down, or over plan.
  WeekWin? weekWin(DateTime today) {
    var end = DateTime(today.year, today.month, today.day - today.weekday);
    // Weeks from before this app, brought in from another one, are no win here.
    final since = settings[usedSince] ?? '';
    WeekWin? win;
    for (var weeks = 1; ; weeks++) {
      if (dayKey(end).compareTo(since) < 0) return win;
      final under = _weekUnder(end);
      if (under == null || under < 0) return win;
      win = WeekWin(
        lastDay: win?.lastDay ?? end,
        under: win?.under ?? under,
        streak: weeks,
      );
      end = DateTime(end.year, end.month, end.day - 7);
    }
  }

  int? _weekUnder(DateTime end) {
    // Bills arrive in lumps, so a week is judged on everyday budgets only.
    final everyday = planned.where((b) => !isBills(b.id)).toList();
    if (everyday.isEmpty) return null;
    final days = {
      for (var i = 0; i < 7; i++)
        dayKey(DateTime(end.year, end.month, end.day - i)),
    };
    final week = entries
        .where((e) => e.kind == Kind.spend && days.contains(e.day))
        .toList();
    if (week.isEmpty) return null;
    final ids = {for (final b in everyday) b.id};
    final spent = week
        .where((e) => ids.contains(e.budget))
        .fold(0, (sum, e) => sum + e.sen);
    final inMonth = DateTime(end.year, end.month + 1, 0).day;
    final plan = everyday.fold(0, (sum, b) => sum + b.monthly) * 7 ~/ inMonth;
    return plan - spent;
  }
}

/// Everything on one screen: the person's [own] records, and those of the
/// [family] that [me] is in. They stay saved apart, so nothing private can go
/// along with what is shared.
///
/// A private budget with the same id as a shared one gets [apart] before it.
/// A record of mine that is shared has its wallet here, from my side of it.
Book joinBooks(Book own, Book family, String? me) {
  final both = {
    for (final b in own.everyBudget)
      if (family.budget(b.id) != null) b.id,
  };
  final ours = {for (final e in family.entries) e.id};
  final sides = {
    for (final e in own.entries)
      if (ours.contains(e.id)) e.id: e.wallet,
  };
  final bills = {for (final b in family.bills) b.id};
  final jars = {for (final j in family.jars) j.id};
  final book = Book([
    ...own.wallets,
    for (final b in own.bills)
      if (!bills.contains(b.id)) b,
    ...family.bills,
    ...own.debts,
    for (final j in own.jars)
      if (!jars.contains(j.id)) j,
    ...family.jars,
    for (final e in own.entries)
      if (!ours.contains(e.id))
        both.contains(e.budget) ? e.change(budget: '$apart${e.budget}') : e,
    for (final e in family.entries)
      if (e.by == me) e.change(wallet: sides[e.id] ?? '') else e,
    ...family.members,
    ...family.reactions,
    for (final MapEntry(:key, :value) in own.settings.entries)
      Setting(key, value),
  ]);

  // Nobody made these. They were there from the start.
  bool untouched(Budget b, Book of) =>
      b.monthly == 0 &&
      b.colour == null &&
      starterBudgets[b.id] == b.savedName &&
      !of.entries.any((e) => e.budget == b.id);
  final shown = <Budget>[];
  for (final b in own.everyBudget) {
    final other = family.budget(b.id)?.change(shared: true);
    if (other == null) {
      (b.gone ? book.goneBudgets : shown).add(b);
      continue;
    }
    final mine = b.change(id: '$apart${b.id}');
    final idle = untouched(other, family);
    final away = b.past || !idle && untouched(b, own);
    (other.gone
            ? book.goneBudgets
            : away || !idle
            ? shown
            : book.hidden)
        .add(other);
    (mine.gone
            ? book.goneBudgets
            : away
            ? book.hidden
            : shown)
        .add(mine);
  }
  for (final b in family.everyBudget) {
    if (both.contains(b.id)) continue;
    (b.gone ? book.goneBudgets : shown).add(b.change(shared: true));
  }
  String called(Budget b) => b.plainName.trim().toLowerCase();
  for (final b in shown) {
    book.budgets.add(
      b.change(
        twin: shown.any((o) => o.shared != b.shared && called(o) == called(b)),
      ),
    );
  }
  return book;
}

/// The setting with the first day of using this app, kept when older records
/// are brought in.
const usedSince = 'since';

class WeekWin {
  const WeekWin({
    required this.lastDay,
    required this.under,
    required this.streak,
  });
  final DateTime lastDay;
  final int under;
  final int streak;
}

/// Days after today in this month.
int daysLeft(DateTime today) =>
    DateTime(today.year, today.month + 1, 0).day - today.day;

final _random = Random.secure();
String newId() => List.generate(
  16,
  (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
