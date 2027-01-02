import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'bug_report.dart';
import 'language.dart';
import 'book.dart';
import 'colours.dart';
import 'chat.dart' show takeWallet;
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

/// A change that can touch both the person's own records and the family's.
class _Parts {
  final put = <Item>[], remove = <Item>[];
  final share = <Item>[], unshare = <Item>[];
}

/// What takes a change back.
typedef _Was = ({List<Item> before, List<Item> added});

/// Changes a [Book] and saves each change. There are two: the person's own,
/// and the family's. Screens show them as one, and a category or savings jar
/// decides in which of the two its records are saved.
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
    family = Family(_store, service)
      ..onLeaving = _bringHome
      ..addListener(_familyChanged);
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

  /// Someone is on the way into a family, and sees how to start one or join.
  bool get joining =>
      settings['space'] == 'family' && family.available && !family.inside;

  (Book, Book, Book)? _joined;

  /// All records on screen: the person's own, and what is shared.
  Book get book {
    if (!family.inside) return personal;
    final last = _joined;
    if (last != null &&
        identical(last.$1, personal) &&
        identical(last.$2, family.book)) {
      return last.$3;
    }
    final all = joinBooks(personal, family.book, family.me);
    _joined = (personal, family.book, all);
    return all;
  }

  /// Whether the family has this category, jar, bill or spend.
  bool isShared(Item item) => switch (item) {
    Budget() => _inFamily(item.id),
    _ => family.inside && family.find(item) != null,
  };

  bool _inFamily(String budget) =>
      family.inside &&
      !budget.startsWith(apart) &&
      family.book.budget(budget) != null;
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
    _joinSides();
    _opened = true;
    notifyListeners();
  }

  /// What is saved was read, so that news is about what happens from here.
  var _opened = false;

  /// Up to 0.33.0, Personal and Family each had a talk of their own, with what
  /// was asked in it. Puts these together, once.
  void _joinSides() {
    final put = <Setting>[], remove = <Setting>[];
    for (final key in ['notes', 'waiting']) {
      final theirs = settings['${key}Family'];
      if (theirs == null) continue;
      remove.add(Setting('${key}Family', theirs));
      try {
        List<Object?> read(String? saved) => saved == null || saved.isEmpty
            ? const []
            : jsonDecode(saved) as List;
        int at(Object? row) => switch (row) {
          {'at': final int at} => at,
          _ => 0,
        };
        final all = [
          ...read(settings[key]),
          for (final row in read(theirs))
            if (row case {'me': final String me} when me != family.me)
              ...const []
            else
              row,
        ]..sort((a, b) => at(a).compareTo(at(b)));
        put.add(Setting(key, all.isEmpty ? '' : jsonEncode(all)));
      } catch (_) {
        // Damaged. The talk goes on without them.
      }
    }
    if (family.inside) {
      if (settings['space'] == 'family') {
        put.add(const Setting('space', 'mine'));
      }
      // They know it as two sides, so it is explained once.
      if (!settings.containsKey('oneBook')) {
        put.add(Setting('oneBook', ready ? 'new' : 'seen'));
      }
    }
    if (put.isNotEmpty || remove.isNotEmpty) _commit(put: put, remove: remove);
  }

  /// Personal and Family became one since the last time.
  bool get newlyOne => settings['oneBook'] == 'new' && family.inside;
  void sawOne() => set('oneBook', 'seen');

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
    if (_opened && family.inside && settings['space'] == 'family') {
      // They are in. This is no longer something that has two sides.
      _commit(
        put: const [Setting('space', 'mine'), Setting('oneBook', 'seen')],
      );
    }
    notifyListeners();
  }

  void dismissProblem() {
    problem = null;
    notifyListeners();
  }

  /// Saves [parts] in one go. What is shared and what is not stay together.
  Undo _apply(_Parts parts) {
    if (parts.share.isEmpty && parts.unshare.isEmpty) {
      return _commit(put: parts.put, remove: parts.remove);
    }
    final before = [
      for (final i in [...parts.share, ...parts.unshare]) ?family.find(i),
    ];
    final added = [
      for (final i in parts.share)
        if (family.find(i) == null) i,
    ];
    final was = _commitBoth(
      parts.share,
      parts.unshare,
      parts.put,
      parts.remove,
    );
    return () {
      if (!family.inside) return;
      _commitBoth(before, added, was.before, was.added);
    };
  }

  /// The way a category on screen is saved in the person's own records.
  static Budget _own(Budget b) => b.change(id: plainId(b.id));

  void _putBudget(_Parts parts, Budget b, {bool? share}) =>
      share ?? _inFamily(b.id) ? parts.share.add(b) : parts.put.add(_own(b));

  /// Saves [e] with the family's records when [share], or else with my own.
  /// Its wallet always stays in my own. [paid] is false for a record that never
  /// touched the wallets on this phone.
  void _putEntry(
    _Parts parts,
    Entry e, {
    required bool share,
    bool paid = true,
    String? label,
  }) {
    if (share) {
      parts.share.add(e.change(wallet: ''));
      if (paid) parts.put.add(_side(e, label ?? e.label));
      return;
    }
    var own = e.change(
      budget: e.budget == null ? null : plainId(e.budget!),
      label: label,
    );
    if (!paid) {
      // It has to come from a wallet now, which must still show the same.
      final first =
          parts.put.whereType<Wallet>().firstOrNull ??
          personal.ownWallets.first;
      final sen = -e.kind.sign * e.sen;
      parts.put
        ..remove(first)
        ..add(
          Wallet(
            first.id,
            name: first.savedName,
            opening: first.opening + sen,
            since: first.since,
            fixes: {...first.fixes, e.day: (first.fixes[e.day] ?? 0) + sen},
            later: first.later,
            limit: first.limit,
          ),
        );
      own = own.change(wallet: first.id);
    }
    parts.put.add(own);
    if (family.inside && family.find(e) != null) parts.unshare.add(e);
  }

  void _dropEntry(_Parts parts, Entry e) {
    parts.remove.addAll(personal.entries.where((o) => o.id == e.id));
    if (isShared(e)) parts.unshare.add(e);
  }

  /// Saves the bill called [name] where its category is, and gives it back. It
  /// keeps its id when it moves, so that it still counts as paid.
  Bill _putBill(_Parts parts, String name, {required bool share}) {
    final like = name.toLowerCase();
    bool same(Bill b) => b.name.toLowerCase() == like;
    final here = share ? family.book.bills : personal.bills;
    final bill = here.where(same).firstOrNull;
    if (bill != null) return bill;
    final made =
        book.bills.where(same).firstOrNull ?? Bill(newId(), name: name);
    (share ? parts.share : parts.put).add(made);
    return made;
  }

  void _dropBill(_Parts parts, Bill bill) {
    if (personal.bills.any((b) => b.id == bill.id)) parts.remove.add(bill);
    if (isShared(bill)) parts.unshare.add(bill);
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

  /// A shared record can be changed only by the member who added it.
  bool canChange(Entry entry) => entry.by == null || entry.by == family.me;

  /// Reactions are for what others in the family spent.
  bool canReact(Entry entry) => entry.kind == Kind.spend && !canChange(entry);

  /// Holding a message is easy to miss, so the newest one that can be reacted
  /// to says so, until the person's first reaction.
  bool showsHowToReact(Entry entry) =>
      canReact(entry) &&
      !book.reactions.any((r) => r.by == family.me) &&
      book.entries.lastWhere(canReact).id == entry.id;

  /// Reacts to [entry]. The same emoji again takes it back.
  void react(Entry entry, String emoji) {
    if (!canReact(entry)) return;
    if (!family.inside) return;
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
    // One that is out of sight is not meant, but what was in it can stay.
    if (edit?.budget != budget && book.budgets.every((b) => b.id != budget)) {
      budget = book.onShow(budget)?.id ?? budget;
    }
    final share = _inFamily(budget);
    final was = edit != null && isShared(edit);
    var label = name.trim();
    Bill? bill;
    final parts = _Parts();
    if (isBills(budget)) {
      bill = _putBill(parts, label, share: share);
      label = bill.name;
    } else if (share && !was) {
      label = _forFamily(label, budget);
    }
    final entry = Entry(
      edit?.id ?? id ?? newId(),
      kind: Kind.spend,
      sen: sen,
      day: day ?? edit?.day ?? today,
      at: edit?.at ?? stamp,
      wallet: wallet,
      label: label,
      budget: budget,
      bill: bill?.id,
    );
    // An old record that came back after a lost phone never touched the wallets
    // on this one, so changing it doesn't either.
    final paid = edit == null || personal.entries.any((e) => e.id == edit.id);
    final moved = edit != null && edit.budget != budget;
    _putEntry(parts, entry, share: share, paid: paid);
    // A bill that was none would send the next one to the bills again.
    if (moved && isBills(edit.budget) && edit.bill != null) {
      for (final b in book.bills) {
        if (b.id == edit.bill &&
            b.id != bill?.id &&
            !book.entries.any((e) => e.bill == b.id && e.id != edit.id)) {
          _dropBill(parts, b);
        }
      }
    }
    return _apply(parts);
  }

  /// [label] without the name of a wallet, which the family never sees.
  String _forFamily(String label, String budget) {
    final said = takeWallet(label, wallets, private: true).text;
    if (said.isEmpty) return book.budget(budget)?.plainName ?? label;
    // “Cash rice” is about “Rice”.
    final first = label[0];
    return first == first.toLowerCase()
        ? said
        : said[0].toUpperCase() + said.substring(1);
  }

  static Entry _side(Entry entry, String label) => Entry(
    entry.id,
    kind: entry.kind.sign < 0 ? Kind.toFamily : Kind.fromFamily,
    sen: entry.sen,
    day: entry.day,
    at: entry.at,
    wallet: entry.wallet,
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
  /// is owed here, the rest can count as a spend in [extraBudget]. Both are saved together, or the bill would grow by a spend
  /// that was never paid.
  Undo payLater(Wallet wallet, int sen, String from, {String? extraBudget}) {
    final extra = extraBudget == null
        ? 0
        : max(0, sen - personal.owedOn(wallet));
    final parts = _Parts();
    if (extra > 0) {
      _putEntry(
        parts,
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
        share: _inFamily(extraBudget!),
      );
    }
    parts.put.add(_move(sen, from: from, to: wallet.id, more: extra));
    return _apply(parts);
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
    final parts = _Parts();
    _dropEntry(parts, entry);
    return _apply(parts);
  }

  /// Adds a jar, or changes [edit].
  Undo saveJar(String name, int target, {Jar? edit, bool share = false}) =>
      _putJar(
        Jar(edit?.id ?? newId(), name: name.trim(), target: target),
        share: edit == null ? share : isShared(edit),
      );

  Undo finishJar(Jar jar) => _putJar(
    Jar(jar.id, name: jar.name, target: jar.target, done: true),
    share: isShared(jar),
  );

  Undo _putJar(Jar jar, {required bool share}) => _apply(
    _Parts()
      ..put.addAll([if (!share || !family.inside) jar])
      ..share.addAll([if (share && family.inside) jar]),
  );

  Undo pour(Jar jar, int sen, String wallet) =>
      _jarMove(Kind.save, jar, sen, wallet);
  Undo takeOut(Jar jar, int sen, String wallet) =>
      _jarMove(Kind.unsave, jar, sen, wallet);

  Undo _jarMove(Kind kind, Jar jar, int sen, String wallet) {
    final parts = _Parts();
    _putEntry(
      parts,
      _entry(kind, sen, wallet, jar: jar.id),
      share: isShared(jar),
      label: isShared(jar) ? jar.name : null,
    );
    return _apply(parts);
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
    final parts = _Parts();
    _putBudget(
      parts,
      Budget(
        budget.id,
        name: name.trim() == budget.name || name.trim() == budget.plainName
            ? budget.savedName
            : name.trim(),
        monthly: sen,
        colour: changed ? colour : budget.colour,
      ),
    );
    if (changed) {
      for (final b in book.budgets) {
        if (b.id != budget.id && colours[b.id] == colour) {
          _putBudget(parts, b.change(colour: now));
        }
      }
    }
    return _apply(parts);
  }

  /// Adds a category. One that was deleted comes back with its records when it
  /// gets the same name again, unless it was on the other side.
  ({String id, Undo undo}) addBudget(
    String name, {
    int sen = 0,
    int? colour,
    bool share = false,
  }) {
    final said = name.trim(), like = said.toLowerCase();
    final back = book.goneBudgets
        .where(
          (b) =>
              b.shared == share &&
              b.names.any((n) => n.trim().toLowerCase() == like),
        )
        .firstOrNull;
    final kind = usualFor(said);
    final usual = starterBudgets[kind];
    final budget = Budget(
      back?.id ?? (kind != null && book.budget(kind) == null ? kind : newId()),
      name: usual != null && tr(usual).toLowerCase() == like ? usual : said,
      monthly: sen,
      colour: colour ?? nextColour(book.budgets),
    );
    final parts = _Parts();
    _putBudget(parts, budget, share: share && family.inside);
    return (id: budget.id, undo: _apply(parts));
  }

  bool budgetNameTaken(String name) {
    final like = name.trim().toLowerCase();
    return book.budgets.any((b) => b.plainName.trim().toLowerCase() == like);
  }

  /// How many spends point at [budget].
  int countIn(Budget budget) =>
      book.entries.where((e) => e.budget == budget.id).length;

  /// Deletes a category. Its records stay as they are and still show its name.
  /// In a family, someone may have a record in it that is not here yet.
  Undo removeBudget(Budget budget) {
    final parts = _Parts(), share = isShared(budget);
    final plain = plainId(budget.id);
    if (share ||
        countIn(budget) > 0 ||
        // One of the family's would show up in its place.
        book.hidden.any((b) => b.id == plain)) {
      (share ? parts.share : parts.put).add(
        (share ? budget : _own(budget)).change(
          colour: coloursOf(book.budgets)[budget.id] ?? budget.colour,
          gone: true,
        ),
      );
    } else {
      parts.remove.add(_own(budget));
    }
    return _apply(parts);
  }

  /// Forgets the name only. What was spent on it stays.
  Undo forgetBill(Bill bill) {
    final parts = _Parts();
    for (final e in personal.entries) {
      // A shared record keeps a link that leads nowhere.
      if (e.bill == bill.id) parts.put.add(e.change(bill: ''));
    }
    _dropBill(parts, bill);
    return _apply(parts);
  }

  /// The bills that [budget] remembers.
  Iterable<Bill> billsOf(Budget budget) => !family.inside
      ? personal.bills
      : isShared(budget)
      ? family.book.bills
      : personal.bills.where((b) => family.find(b) == null);

  /// Starts a family. It shares nothing until a category or jar is set to.
  Future<void> startFamily(String name) => family.create(name, const []);

  // Private or shared.

  /// My spends in [budget], in the order they were made.
  List<Entry> spendsIn(Budget budget) => [
    for (final e in book.entries)
      if (e.budget == budget.id && canChange(e)) e,
  ];

  /// Someone else who has a record in [item], a shared category or jar. It can't
  /// become private while it holds what belongs to another.
  String? alsoUsedBy(Item item) => book.entries
      .where(
        (e) =>
            !canChange(e) &&
            switch (item) {
              Budget() => e.budget == item.id,
              _ => e.jar == item.id,
            },
      )
      .lastOrNull
      ?.by;

  /// The category that [budget] becomes one with when it is set to the other
  /// side: one of the same name.
  Budget? twinOf(Budget budget) {
    final like = budget.plainName.trim().toLowerCase();
    return book.budgets
        .where(
          (b) =>
              b.shared != budget.shared &&
              b.plainName.trim().toLowerCase() == like,
        )
        .firstOrNull;
  }

  /// Gives a private category to the family. Spends from before stay private,
  /// unless [past] is set: then mine move along, without their wallets.
  ({String id, Undo undo}) shareBudget(Budget budget, {bool past = false}) {
    final parts = _Parts();
    final twin = twinOf(budget);
    final plain = plainId(budget.id);
    final there = family.book.budget(plain);
    // A usual one that the family never used makes room for mine.
    final id =
        twin?.id ??
        (there == null || book.hidden.any((b) => b.shared && b.id == plain)
            ? plain
            : newId());
    if (twin == null) {
      parts.share.add(
        budget.change(
          id: id,
          past: false,
          colour: coloursOf(book.budgets)[budget.id],
        ),
      );
    }
    final mine = [
      for (final e in personal.entries)
        if (e.budget == plain && !isShared(e)) e,
    ];
    if (past) {
      final bills = <String, Bill>{};
      for (final e in mine) {
        final name = book.bills.where((b) => b.id == e.bill).firstOrNull?.name;
        final bill = name == null
            ? null
            : bills[name.toLowerCase()] ??= _putBill(parts, name, share: true);
        _putEntry(
          parts,
          e.change(
            budget: id,
            bill: bill?.id ?? '',
            label: isBills(id) ? e.label : _forFamily(e.label, budget.id),
          ),
          share: true,
          label: e.label,
        );
      }
      for (final b in personal.bills) {
        if (mine.any((e) => e.bill == b.id)) parts.remove.add(b);
      }
      parts.remove.add(_own(budget));
      for (final e in personal.entries) {
        // Mine from before I left and came back. They are the family's again.
        if (e.budget == plain && isShared(e)) parts.put.add(_side(e, e.label));
      }
    } else if (mine.isEmpty) {
      parts.remove.add(_own(budget));
    } else {
      parts.put.add(_own(budget).change(id: id, past: true));
      if (id != plain) {
        final other = personal.budget(id);
        if (other != null && !other.past) {
          // Another one of mine is in this place, under its own name.
          final away = newId();
          parts.put.add(other.change(id: away));
          for (final e in personal.entries) {
            if (e.budget == id) parts.put.add(e.change(budget: away));
          }
        }
        parts.put.addAll([for (final e in mine) e.change(budget: id)]);
        parts.remove.add(_own(budget));
      }
    }
    return (id: id, undo: _apply(parts));
  }

  /// Takes a shared category back to this phone, with my spends in it. Only when
  /// nobody else has any, see [alsoUsedBy].
  ({String id, Undo undo}) keepBudget(Budget budget) {
    final parts = _Parts();
    final twin = twinOf(budget);
    final mine = personal.budget(budget.id);
    final id = twin != null
        ? plainId(twin.id)
        // Another one of mine can have this place, under its own name.
        : mine == null ||
              mine.past ||
              book.hidden.any((b) => b.id == '$apart${mine.id}')
        ? budget.id
        : newId();
    final bills = {for (final b in family.book.bills) b.id: b};
    final used = <String>{};
    for (final e in spendsIn(budget)) {
      if (!isShared(e)) continue;
      final side = personal.entries.where((o) => o.id == e.id).firstOrNull;
      final bill = bills[e.bill];
      if (bill != null) used.add(bill.id);
      _putEntry(
        parts,
        e.change(
          budget: id,
          bill: bill == null ? '' : _putBill(parts, bill.name, share: false).id,
        ),
        share: false,
        paid: side != null,
        label: side?.label,
      );
    }
    if (twin == null) parts.put.add(budget.change(id: id, past: false));
    parts.unshare.add(budget);
    for (final b in bills.values) {
      final others = family.book.entries.any(
        (e) => e.bill == b.id && e.budget != budget.id,
      );
      if (used.contains(b.id) && !others) parts.unshare.add(b);
    }
    return (id: id, undo: _apply(parts));
  }

  /// Gives a savings jar to the family, with all that I put in it, so that the
  /// amount stays the same.
  Undo shareJar(Jar jar) {
    final parts = _Parts()
      ..share.add(jar)
      ..remove.add(jar);
    for (final e in personal.entries) {
      if (e.jar == jar.id) _putEntry(parts, e, share: true, label: jar.name);
    }
    return _apply(parts);
  }

  /// Takes a shared jar back to this phone. Only when nobody else has put
  /// anything in it, see [alsoUsedBy].
  Undo keepJar(Jar jar) {
    final parts = _Parts()
      ..put.add(jar)
      ..unshare.add(jar);
    for (final e in book.entries) {
      if (e.jar != jar.id) continue;
      _putEntry(
        parts,
        e,
        share: false,
        paid: personal.entries.any((o) => o.id == e.id),
      );
    }
    return _apply(parts);
  }

  /// Before the family's records go from this phone: what I added myself stays,
  /// as private records.
  Future<void> _bringHome() async {
    final parts = _Parts();
    final kept = <String>{}, bills = <String>{};
    for (final e in book.entries) {
      if (e.by == null || e.by != family.me) continue;
      // One that never touched a wallet here has nothing to hold on to.
      if (e.wallet.isEmpty || e.kind != Kind.spend) continue;
      kept.add(e.budget!);
      if (e.bill case final bill?) bills.add(bill);
      final side = personal.entries.firstWhere((o) => o.id == e.id);
      parts.put.add(e.change(label: side.label));
    }
    for (final b in family.book.everyBudget) {
      if (!kept.contains(b.id)) continue;
      final own = personal.budget(b.id);
      // It is the family's again if they come back.
      if (own == null || own.past || own.gone) {
        parts.put.add(b.change(past: true));
      }
    }
    final there = {for (final b in personal.bills) b.id};
    parts.put.addAll([
      for (final b in family.book.bills)
        if (bills.contains(b.id) && !there.contains(b.id)) b,
      // A link to a bill that was forgotten leads nowhere.
    ]);
    final known = {...there, for (final b in parts.put.whereType<Bill>()) b.id};
    for (final (i, item) in parts.put.indexed) {
      if (item is Entry && item.bill != null && !known.contains(item.bill)) {
        parts.put[i] = item.change(bill: '');
      }
    }
    for (final jar in family.book.jars) {
      final mine = [
        for (final e in book.entries)
          if (e.jar == jar.id && e.by == family.me && e.wallet.isNotEmpty) e,
      ];
      if (mine.fold(0, (sum, e) => sum - e.kind.sign * e.sen) <= 0) continue;
      parts.put
        ..add(jar)
        ..addAll(mine);
    }
    if (parts.put.isNotEmpty) _commit(put: parts.put);
    await saved;
  }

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
