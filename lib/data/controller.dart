import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'bug_report.dart';
import 'language.dart';
import 'book.dart';
import 'colours.dart';
import 'cloud_backup.dart';
import 'family/config.dart';
import 'family/family.dart';
import 'family/service.dart';
import 'models.dart';
import 'spend_parser.dart';
import 'store.dart';
import 'updates.dart';
import 'usage.dart';

typedef Undo = void Function();

/// One change to save: the person's own records and the family's.
typedef _Change = ({List<Item> put, List<Item> remove, List<FamilyRow> rows});

/// What takes a change back.
typedef _Was = ({List<Item> before, List<Item> added});

/// Changes a [Book] and saves each change. There are two: the person's own,
/// and the family's. Screens show one at a time.
class Controller extends ChangeNotifier {
  Controller(
    this._store, {
    DateTime Function()? clock,
    ServiceConfig config = serviceConfig,
    // Usage counts and bug reports go to their own project, kept apart from
    // family sharing and backups above.
    ServiceConfig analyticsConfig = usageConfig,
    http.Client? client,
  }) : _clock = clock ?? DateTime.now {
    final service = Service(
      config,
      client: client,
      onSignIn: (uid, refresh) => family.signedIn(uid, refresh),
    );
    family = Family(_store, service)..addListener(_familyChanged);
    backup = CloudBackup(
      _store,
      service,
      family,
      items: () => ready ? personal.items.toList() : const [],
      now: _clock,
    )..addListener(_backupChanged);
    updates = Updates(client: client, clock: clock)
      ..addListener(notifyListeners);
    bugs = BugBox(analyticsConfig, client: client);
    usage = Usage(
      _store,
      analyticsConfig,
      client: client,
      now: _clock,
      ready: () => ready,
      about: () =>
          (language: speaks.name, family: family.inside, backup: backup.on),
    )..addListener(notifyListeners);
  }

  final Store _store;
  final DateTime Function() _clock;
  Future<void> _saving = Future.value();

  /// Changes that are on screen and could not be saved yet. The next save takes
  /// them along, because it may build on them.
  final _unsaved = <_Change>[];
  var _queued = 0;

  /// Changes that were given up. They leave the screen once the saved records
  /// can be read.
  final _lost = <_Change>[];

  /// The person's own records. Wallets and settings are only here.
  Book personal = Book(const []);
  late final Family family;
  late final CloudBackup backup;
  Object? _recoveryKey;
  late final Updates updates;
  late final Usage usage;
  late final BugBox bugs;

  /// The family space was chosen. Before joining, it shows how to start.
  bool get familySpace => settings['space'] == 'family' && family.available;
  bool get shared => familySpace && family.inside;

  /// The records of the space on screen.
  Book get book => shared ? family.book : personal;
  List<Wallet> get wallets => personal.wallets;
  Map<String, String> get settings => personal.settings;

  /// Chosen in Settings. Before the app is set up, it is the phone's own.
  Language get speaks =>
      Language.of(settings['language']) ??
      (ready
          ? null
          : Language.of(PlatformDispatcher.instance.locale.languageCode)) ??
      Language.en;

  /// Amounts in wallets are covered on screen.
  bool get hidden => settings['hide'] == '1';

  /// Set when a save failed. The screen shows it until it is read.
  String? problem;

  DateTime get now => _clock();

  /// Set while a message is saved that was written earlier, see [stamp].
  int? sentAt;

  /// When a new record was written, in milliseconds.
  int get stamp => sentAt ?? now.millisecondsSinceEpoch;
  String get today => dayKey(now);
  String get month => Book.monthOf(now);
  bool get ready => settings['ready'] == '1' && wallets.isNotEmpty;

  /// Completes once everything so far is saved.
  Future<void> get saved => _saving;

  Future<void> load() async {
    personal = Book(await _store.load());
    await family.load();
    _recoveryKey = family.recoveryKey;
    await backup.load();
    await usage.load();
    notifyListeners();
  }

  void _backupChanged() {
    if (backup.news case final news?) {
      problem = news;
      backup.news = null;
    }
    notifyListeners();
  }

  void _familyChanged() {
    if (family.news case final news?) {
      problem = news;
      family.news = null;
    }
    // The backup also brings an owner back to their family.
    if (family.recoveryKey != _recoveryKey) {
      _recoveryKey = family.recoveryKey;
      backup.touch();
    }
    notifyListeners();
  }

  void dismissProblem() {
    problem = null;
    notifyListeners();
  }

  /// Changes the space on screen. [side] is what a family change does to the
  /// person's own wallets.
  Undo _change({
    List<Item> put = const [],
    List<Item> remove = const [],
    List<Item> side = const [],
    List<Item> removeSide = const [],
  }) {
    if (!shared) return _commit(put: put, remove: remove);
    final before = [
      for (final i in [...put, ...remove]) ?family.find(i),
    ];
    final added = [
      for (final i in put)
        if (family.find(i) == null) i,
    ];
    final was = _commitBoth(put, remove, side, removeSide);
    return () {
      if (!family.inside) return;
      _commitBoth(before, added, was.before, was.added);
    };
  }

  /// Changes the family's records and the person's own, and saves the two
  /// together. Gives what takes the person's own back.
  _Was _commitBoth(
    List<Item> put,
    List<Item> remove,
    List<Item> side,
    List<Item> removeSide,
  ) {
    final rows = family.show(put: put, remove: remove);
    final own = side.isEmpty && removeSide.isEmpty
        ? null
        : _show(side, removeSide);
    _save(own?.change ?? const [], own?.remove ?? const [], rows);
    unawaited(_saving.then((_) => family.sync()));
    return (before: own?.before ?? const [], added: own?.added ?? const []);
  }

  /// What a family record did to my wallet, if it was paid from this phone.
  Entry? walletSide(Entry entry) => personal.entries
      .where((e) => e.id == entry.id && e.kind.ofFamily)
      .firstOrNull;

  /// A family record can be changed only by the member who added it.
  bool canChange(Entry entry) =>
      shared ? entry.by == family.me : !entry.kind.ofFamily;

  /// Reactions are for what others in the family spent.
  bool canReact(Entry entry) =>
      shared && entry.kind == Kind.spend && !canChange(entry);

  /// Holding a message is easy to miss, so the newest one that can be reacted
  /// to says so, until the person's first reaction.
  bool showsHowToReact(Entry entry) =>
      canReact(entry) &&
      !book.reactions.any((r) => r.by == family.me) &&
      book.entries.lastWhere(canReact).id == entry.id;

  /// Reacts to [entry]. The same emoji again takes it back.
  void react(Entry entry, String emoji) {
    if (!canReact(entry)) return;
    final reaction = Reaction(entry: entry.id, by: family.me!, emoji: emoji);
    final last = family.find(reaction);
    final again = last is Reaction && last.emoji == emoji;
    _commitBoth(
      [if (!again) reaction],
      [if (again) reaction],
      const [],
      const [],
    );
  }

  Undo _commit({List<Item> put = const [], List<Item> remove = const []}) {
    final shown = _show(put, remove);
    _save(shown.change, shown.remove, const []);
    return () => _commit(put: shown.before, remove: shown.added);
  }

  /// Shows a change of the person's own records. It still has to be saved.
  ({List<Item> change, List<Item> remove, List<Item> before, List<Item> added})
  _show(List<Item> put, List<Item> remove) {
    // Read back, so what is on screen is exactly what opens next time.
    put = [for (final i in put) itemFromJson(i.table, i.id, i.toJson())];
    String key(Item i) => '${i.table} ${i.id}';
    final all = {for (final i in personal.items) key(i): i};
    final before = [
      for (final i in [...put, ...remove]) ?all[key(i)],
    ];
    final added = [
      for (final i in put)
        if (!all.containsKey(key(i))) i,
    ];
    for (final i in remove) {
      all.remove(key(i));
    }
    for (final i in put) {
      all[key(i)] = i;
    }
    personal = Book(all.values);
    backup.touch();
    notifyListeners();
    return (change: put, remove: remove, before: before, added: added);
  }

  void _save(List<Item> put, List<Item> remove, List<FamilyRow> rows) {
    _queued++;
    _saving = _saving.then((_) async {
      _unsaved.add((put: put, remove: remove, rows: rows));
      try {
        await _store.together(() async {
          for (final c in _unsaved) {
            if (c.rows.isNotEmpty) await family.write(c.rows);
            if (c.put.isNotEmpty || c.remove.isNotEmpty) {
              await _store.write(put: c.put, remove: c.remove);
            }
          }
        });
        _unsaved.clear();
      } catch (_) {
        // More is coming, and will try again.
      }
      _queued--;
      if (_queued == 0) await _settle();
    });
  }

  /// Once nothing waits to be saved, the screen shows what is. Never throws, or
  /// nothing would be saved after it.
  Future<void> _settle() async {
    if (_unsaved.isNotEmpty) {
      _lost.addAll(_unsaved);
      _unsaved.clear();
      problem = tr('That could not be saved. Check your free space.');
      notifyListeners();
    }
    if (_lost.isEmpty) return;
    try {
      final items = await _store.load();
      await family.takeBack([for (final c in _lost) ...c.rows]);
      // Something was added in the meantime. This runs again after it.
      if (_queued > 0) return;
      personal = Book(items);
      _lost.clear();
      backup.touch();
      notifyListeners();
    } catch (_) {
      // Tried again after the next save.
    }
  }

  /// On the [later] ones, the amount is owed. With [tour], what comes next is
  /// the end of the welcome.
  void setUp(
    List<({String name, int sen})> wallets, {
    List<({String name, int sen})> later = const [],
    bool tour = false,
  }) {
    _commit(
      put: [
        for (final w in wallets)
          Wallet(newId(), name: w.name, opening: w.sen, since: today),
        for (final w in later)
          Wallet(
            newId(),
            name: w.name,
            opening: -w.sen,
            since: today,
            later: true,
          ),
        const Setting('ready', '1'),
        Setting('language', speaks.name),
        if (tour) const Setting('tour', 'ready'),
      ],
    );
    unawaited(usage.check());
  }

  void set(String key, String value) => _commit(put: [Setting(key, value)]);

  /// Adds a spend, or replaces [edit]. A new bill name is remembered. [id] is
  /// for a caller that needs to know the new record's id.
  Undo spend({
    required int sen,
    required String name,
    required String budget,
    required String wallet,
    String? day,
    Entry? edit,
    String? id,
  }) {
    var label = name.trim();
    Bill? bill;
    final put = <Item>[];
    if (budget == billsBudget) {
      bill = book.bills
          .where((b) => b.name.toLowerCase() == label.toLowerCase())
          .firstOrNull;
      if (bill == null) put.add(bill = Bill(newId(), name: label));
      label = bill.name;
    }
    final entry = Entry(
      edit?.id ?? id ?? newId(),
      kind: Kind.spend,
      sen: sen,
      day: day ?? edit?.day ?? today,
      at: edit?.at ?? stamp,
      wallet: shared ? '' : wallet,
      label: label,
      budget: budget,
      bill: bill?.id,
    );
    // An old record that came back after a lost phone never touched the wallets
    // on this one, so changing it doesn't either.
    final paid = edit == null || walletSide(edit) != null;
    final moved = edit != null && edit.budget != budget;
    final fixed = [if (moved) Setting('fixed', entry.id)];
    // A bill that was none would send the next one to the bills again.
    final noBill = [
      if (moved && edit.budget == billsBudget && edit.bill != null)
        for (final b in book.bills)
          if (b.id == edit.bill &&
              !book.entries.any((e) => e.bill == b.id && e.id != edit.id))
            b,
    ];
    return _change(
      put: [...put, entry, if (!shared) ...fixed],
      remove: noBill,
      side: [if (paid) _side(entry, label, wallet), ...fixed],
    );
  }

  static Entry _side(Entry entry, String label, String wallet) => Entry(
    entry.id,
    kind: entry.kind.sign < 0 ? Kind.toFamily : Kind.fromFamily,
    sen: entry.sen,
    day: entry.day,
    at: entry.at,
    wallet: wallet,
    label: label,
  );

  Entry _entry(
    Kind kind,
    int sen,
    String wallet, {
    String? debt,
    String? jar,
    String label = '',
    String? day,
    int after = 0,
  }) => Entry(
    newId(),
    kind: kind,
    sen: sen,
    day: day ?? today,
    at: stamp + after,
    wallet: wallet,
    label: label,
    debt: debt,
    jar: jar,
  );

  Undo income(int sen, String wallet, {String label = '', String? day}) =>
      _commit(
        put: [_entry(Kind.income, sen, wallet, label: label, day: day)],
      );

  /// Moves money between two wallets, or changes [edit]. Neither spending nor
  /// income. Paying a pay later wallet more than is owed settles it, see
  /// [Entry.extra].
  Undo move(
    int sen, {
    required String from,
    required String to,
    String label = '',
    String? day,
    Entry? edit,
  }) {
    return _commit(
      put: [_move(sen, from: from, to: to, label: label, day: day, edit: edit)],
    );
  }

  /// [more] is what else is owed by the time of the move.
  Entry _move(
    int sen, {
    required String from,
    required String to,
    String label = '',
    String? day,
    Entry? edit,
    int more = 0,
  }) {
    final into = personal.wallet(to);
    final same = edit != null && edit.sen == sen && edit.to == to;
    // What is owed without the payment that is being changed.
    final owed =
        (edit != null && edit.to == to ? edit.arrived : 0) -
        personal.balance(to) +
        more;
    return Entry(
      edit?.id ?? newId(),
      kind: Kind.move,
      sen: sen,
      day: edit?.day ?? day ?? today,
      at: edit?.at ?? stamp,
      wallet: from,
      to: to,
      extra: same
          ? edit.extra
          : into != null && into.later
          ? max(0, sen - max(0, owed))
          : 0,
      label: edit?.label ?? label,
    );
  }

  /// Pays the bill of a pay later [wallet] in one go. When it is more than what
  /// is owed here, the rest can count as a spend in [extraBudget], one of the
  /// person's own. Both are saved together, or the bill would grow by a spend
  /// that was never paid.
  Undo payLater(Wallet wallet, int sen, String from, {String? extraBudget}) {
    final extra = extraBudget == null
        ? 0
        : max(0, sen - personal.owedOn(wallet));
    return _commit(
      put: [
        if (extra > 0)
          Entry(
            newId(),
            kind: Kind.spend,
            sen: extra,
            day: today,
            at: stamp,
            wallet: wallet.id,
            label: tr('Fees and others'),
            budget: extraBudget,
          ),
        _move(sen, from: from, to: wallet.id, more: extra),
      ],
    );
  }

  /// Puts right which wallet money in, a loan or a payment used.
  Undo changeWallet(Entry e, String wallet) => correct(e, wallet: wallet);

  /// Puts right a record of the person's own that is no spend.
  Undo correct(
    Entry e, {
    int? sen,
    String? day,
    String? wallet,
    String? label,
  }) => _commit(
    put: [
      Entry(
        e.id,
        kind: e.kind,
        sen: sen ?? e.sen,
        day: day ?? e.day,
        at: e.at,
        wallet: wallet ?? e.wallet,
        label: label ?? e.label,
        debt: e.debt,
        jar: e.jar,
        to: e.to,
        extra: e.extra,
      ),
    ],
  );

  /// Puts records back the way they were, see [Change].
  void restoreItems({
    required List<Item> put,
    required List<Item> remove,
    required List<Item> putFamily,
    required List<Item> removeFamily,
  }) {
    if (putFamily.isEmpty && removeFamily.isEmpty) {
      _commit(put: put, remove: remove);
    } else {
      _commitBoth(putFamily, removeFamily, put, remove);
    }
  }

  /// Adds a wallet, or changes [edit]. With [fix], a new [opening] puts the
  /// balance right from today on, and earlier days keep what they showed.
  /// Without it, the wallet had that amount all along. So it is for a wallet
  /// that turns into a pay later one or back, whatever [fix] says: it was one
  /// all along.
  Undo saveWallet(
    String name, {
    int? opening,
    Wallet? edit,
    bool fix = false,
    bool? later,
    int? limit,
  }) => _commit(
    put: [
      Wallet(
        edit?.id ?? newId(),
        name: name.trim() == edit?.name
            ? edit!.savedName
            : name.trim() == tr(cashName)
            ? cashName
            : name.trim(),
        opening: opening ?? edit?.opening ?? 0,
        since: edit == null ? today : edit.since,
        fixes: {
          if (later == null || later == edit?.later) ...{
            ...?edit?.fixes,
            if (fix &&
                edit != null &&
                opening != null &&
                opening != edit.opening)
              today: (edit.fixes[today] ?? 0) + opening - edit.opening,
          },
        },
        later: later ?? edit?.later ?? false,
        limit: later == null
            ? edit?.limit
            : later
            ? limit
            : null,
      ),
    ],
  );

  /// One wallet always holds the person's own money.
  bool isLastOwn(Wallet wallet) =>
      !wallet.later && personal.ownWallets.length == 1;

  bool canRemove(Wallet wallet) =>
      !isLastOwn(wallet) &&
      !personal.entries.any((e) => e.wallet == wallet.id || e.to == wallet.id);

  Undo removeWallet(Wallet wallet) => _commit(remove: [wallet]);

  Undo addDebt({
    required String person,
    required int sen,
    required bool owedToMe,
    required String wallet,
    String label = '',
    String? day,
  }) {
    final debt = Debt(newId(), person: person.trim(), owedToMe: owedToMe);
    return _commit(
      put: [
        debt,
        _entry(
          owedToMe ? Kind.lend : Kind.borrow,
          sen,
          wallet,
          debt: debt.id,
          label: label,
          day: day,
        ),
      ],
    );
  }

  Undo payDebt(Debt debt, int sen, String wallet) => _commit(
    put: [
      _entry(
        debt.owedToMe ? Kind.paidBack : Kind.payBack,
        sen,
        wallet,
        debt: debt.id,
      ),
    ],
  );

  /// Pays [sen] off what is owed between me and [person], the oldest debt first.
  Undo payPerson(
    String person,
    int sen,
    String wallet, {
    required bool toMe,
    String label = '',
    String? day,
  }) {
    final put = <Entry>[];
    var rest = sen;
    for (final debt in personal.debtsWith(person, toMe: toMe)) {
      final part = min(rest, personal.owed(debt));
      if (part <= 0) continue;
      put.add(
        _entry(
          toMe ? Kind.paidBack : Kind.payBack,
          part,
          wallet,
          debt: debt.id,
          label: label,
          day: day,
          after: put.length,
        ),
      );
      rest -= part;
    }
    return _commit(put: put);
  }

  /// Takes back an entry. Removing the start of a debt removes the whole debt.
  Undo removeEntry(Entry entry) {
    if (entry.kind == Kind.lend || entry.kind == Kind.borrow) {
      return _commit(
        remove: [
          ...book.debts.where((d) => d.id == entry.debt),
          ...book.entries.where((e) => e.debt == entry.debt),
        ],
      );
    }
    return _change(remove: [entry], removeSide: [?walletSide(entry)]);
  }

  /// Adds a jar, or changes [edit].
  Undo saveJar(String name, int target, {Jar? edit}) => _change(
    put: [Jar(edit?.id ?? newId(), name: name.trim(), target: target)],
  );

  Undo finishJar(Jar jar) => _change(
    put: [Jar(jar.id, name: jar.name, target: jar.target, done: true)],
  );

  Undo pour(Jar jar, int sen, String wallet) =>
      _jarMove(Kind.save, jar, sen, wallet);
  Undo takeOut(Jar jar, int sen, String wallet) =>
      _jarMove(Kind.unsave, jar, sen, wallet);

  Undo _jarMove(Kind kind, Jar jar, int sen, String wallet) {
    final entry = _entry(kind, sen, shared ? '' : wallet, jar: jar.id);
    return _change(put: [entry], side: [_side(entry, jar.name, wallet)]);
  }

  /// With a [colour] that another one has, the two swap theirs.
  Undo saveBudget(
    Budget budget, {
    required String name,
    required int sen,
    int? colour,
  }) {
    final colours = coloursOf(book.budgets);
    final now = colours[budget.id];
    final changed = colour != null && colour != now;
    return _change(
      put: [
        Budget(
          budget.id,
          name: name.trim() == budget.name ? budget.savedName : name.trim(),
          monthly: sen,
          colour: changed ? colour : budget.colour,
        ),
        if (changed)
          for (final b in book.budgets)
            if (b.id != budget.id && colours[b.id] == colour)
              Budget(b.id, name: b.savedName, monthly: b.monthly, colour: now),
      ],
    );
  }

  /// Adds a category. One that was deleted comes back with its records when it
  /// gets the same name again.
  ({String id, Undo undo}) addBudget(String name, {int sen = 0, int? colour}) {
    final said = name.trim(), like = said.toLowerCase();
    final back = book.goneBudgets
        .where((b) => b.names.any((n) => n.trim().toLowerCase() == like))
        .firstOrNull;
    final kind = usualFor(said);
    final usual = starterBudgets[kind];
    final budget = Budget(
      back?.id ?? (kind != null && book.budget(kind) == null ? kind : newId()),
      name: usual != null && tr(usual).toLowerCase() == like ? usual : said,
      monthly: sen,
      colour: colour ?? nextColour(book.budgets),
    );
    return (id: budget.id, undo: _change(put: [budget]));
  }

  bool budgetNameTaken(String name) {
    final like = name.trim().toLowerCase();
    return book.budgets.any((b) => b.name.trim().toLowerCase() == like);
  }

  /// How many spends point at [budget].
  int countIn(Budget budget) =>
      book.entries.where((e) => e.budget == budget.id).length;

  /// Deletes a category. Its records stay as they are and still show its name.
  /// In a family, someone may have a record in it that is not here yet.
  Undo removeBudget(Budget budget) => shared || countIn(budget) > 0
      ? _change(
          put: [
            Budget(
              budget.id,
              name: budget.savedName,
              monthly: budget.monthly,
              colour: coloursOf(book.budgets)[budget.id] ?? budget.colour,
              gone: true,
            ),
          ],
        )
      : _change(remove: [budget]);

  /// Forgets the name only. What was spent on it stays.
  Undo forgetBill(Bill bill) => _change(
    put: [
      for (final e in book.entries)
        // Another member's record keeps a link that leads nowhere.
        if (e.bill == bill.id && !shared)
          Entry(
            e.id,
            kind: e.kind,
            sen: e.sen,
            day: e.day,
            at: e.at,
            wallet: e.wallet,
            label: e.label,
            budget: e.budget,
          ),
    ],
    remove: [bill],
  );

  Future<void> startFamily(String name) => family.create(name, const []);

  @override
  void dispose() {
    backup.dispose();
    family.dispose();
    updates.dispose();
    usage.dispose();
    super.dispose();
  }

  /// Adds records from another app to the person's own, all at once.
  Undo addOld(List<Item> items) {
    final first = !ready;
    final undo = _commit(put: items);
    if (first) unawaited(usage.check());
    return undo;
  }

  /// Swaps the person's own records for a checked backup.
  Future<void> replaceAll(List<Item> items) async {
    await _saving;
    // A backup from before there were languages.
    if (items.isNotEmpty &&
        !items.any((i) => i is Setting && i.id == 'language')) {
      items = [...items, Setting('language', speaks.name)];
    }
    // Only an app that was set up can save a backup, so a file with wallets and
    // without this lost it. The records must not hide behind the first screen.
    if (items.any((i) => i is Wallet) &&
        !items.any((i) => i is Setting && i.id == 'ready' && i.value == '1')) {
      items = [
        for (final i in items)
          if (i is! Setting || i.id != 'ready') i,
        const Setting('ready', '1'),
      ];
    }
    // Someone who is back knows the app.
    items = [
      for (final i in items)
        if (i is! Setting || i.id != 'tour') i,
    ];
    await _store.write(put: items, clear: true);
    personal = Book(items);
    backup.touch();
    unawaited(usage.check());
    notifyListeners();
  }

  /// Brings back a copy from online, and the family of an owner with it. False
  /// when the family no longer knows this person. When it throws, the records
  /// here are still the same.
  Future<bool> restore(FoundBackup from, FoundCopy copy) async {
    var known = true;
    if (copy.family case final code? when !family.inside) {
      try {
        await family.recover(code);
      } on FamilyGone {
        known = false;
      } on FamilyProblem {
        // Offline right after it worked is fine: the rest follows by itself.
        if (!family.inside) rethrow;
      }
    }
    // Before the records change, so that they never go to another backup.
    await backup.forget();
    await replaceAll(copy.items);
    await backup.adopt(from, copy);
    return known;
  }

  /// Erases this device. An online copy stays, for whoever has its code.
  Future<void> eraseAll() async {
    await backup.forget();
    await family.erase();
    await replaceAll(const []);
  }
}
