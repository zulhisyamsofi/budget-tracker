import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../language.dart';
import '../book.dart';
import '../clean.dart';
import '../models.dart';
import '../store.dart';
import '../version.dart';
import 'service.dart';
import 'vault.dart';

/// Where one member's phone stands in the family.
class Place {
  const Place({required this.uid, required this.member, required this.owner});
  final String uid, member;
  final bool owner;
}

/// Someone who used an invite and waits for an owner.
class Asking {
  const Asking({
    required this.invite,
    required this.uid,
    required this.name,
    required this.number,
    required this.back,
    required List<int> public,
    required List<int> secret,
    required String sealed,
  }) : _public = public,
       _secret = secret,
       _sealed = sealed;
  final String invite, uid, name, number;

  /// The member this invite brings back, or null for someone new.
  final String? back;
  final List<int> _public, _secret;
  final String _sealed;
}

/// A reason that can be shown to the person as it is.
class FamilyProblem implements Exception {
  const FamilyProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The family or its recovery code is gone, so trying again won't help.
class FamilyGone extends FamilyProblem {
  const FamilyGone(super.message);
}

const familySize = 6;

/// A code that lets one person ask to join, until [expires].
class Invite {
  const Invite(this.code, this.expires);
  final String code;
  final DateTime expires;
}

/// The shared side of the app. Everything is kept on this device and works
/// offline. [sync] exchanges locked changes with the online service.
class Family extends ChangeNotifier {
  Family(this._store, this._service, {this.version = appVersion});

  /// The version of this app. Replaceable in tests.
  final String version;

  final Store _store;
  final Service _service;
  final _rows = <String, FamilyRow>{};
  Map<String, Object?> _link = {};
  Future<void> _saving = Future.value();
  Future<void>? _syncing;
  var _again = false;
  var _busy = false;
  var _closed = false;

  Book book = Book(const []);
  List<Place> places = const [];
  List<Asking> asking = const [];

  /// Runs before the shared records go from this device for good.
  Future<void> Function()? onLeaving;

  /// The last problem with the service, or null when all is well.
  Trouble? trouble;

  /// Something to tell the person once, such as being removed.
  String? news;

  bool get available => _service.config.ready;
  bool get inside => _link['key'] != null;
  bool get waiting => _link['join'] != null;
  String? get me => _link['me'] as String?;
  bool get owner => _link['owner'] == true;

  /// Someone saved a record that only a newer version of the app can read.
  bool get behind => _skipped.isNotEmpty;

  /// Which records those are, by document.
  List<Object?> get _skipped => _link['skipped'] as List<Object?>? ?? const [];
  bool get unsent => _rows.values.any((r) => r.dirty);

  Map<String, Object?>? get _join => _link['join'] as Map<String, Object?>?;
  String? get waitingNumber => _join?['number'] as String?;
  String get _fid => _link['fid']! as String;
  List<int> get _key => base64Decode(_link['key']! as String);
  String get _at => 'families/$_fid';

  String nameOf(String? member) => book.member(member)?.name ?? tr('Someone');

  /// Completes once everything so far is saved on this device.
  Future<void> get saved => _saving;

  Future<void> load() async {
    for (final row in await _store.loadFamily()) {
      _rows[_id(row.item)] = row;
    }
    _link = await _store.loadLink();
    if (inside && _link['app'] != version) {
      // This version may know records that the last one went past, so read
      // everything again.
      _link
        ..remove('cursor')
        ..remove('skipped')
        ..['app'] = version;
    }
    _service
      ..uid = _link['uid'] as String?
      ..refresh = _link['refresh'] as String?;
    _rebuild();
  }

  static String _id(Item item) => '${item.table} ${item.id}';

  void _rebuild() {
    book = Book([
      for (final row in _rows.values)
        if (!row.gone) row.item,
    ]);
    // Rows arrive in any order, and every phone should show the same one.
    final usual = starterBudgets.keys.toList();
    int place(Budget b) {
      final i = usual.indexOf(b.id);
      return i < 0 ? usual.length : i;
    }

    book.budgets.sort((a, b) {
      final order = place(a).compareTo(place(b));
      return order != 0 ? order : a.id.compareTo(b.id);
    });
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_closed) super.notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }

  Future<void> _save({
    Iterable<FamilyRow> rows = const [],
    bool clear = false,
  }) {
    final link = {..._link};
    final list = rows.toList();
    return _saving = _saving
        .catchError((_) {})
        .then((_) => _store.writeFamily(rows: list, link: link, clear: clear));
  }

  /// The service saves its hidden ID through this.
  Future<void> signedIn(String uid, String refresh) {
    _link
      ..['uid'] = uid
      ..['refresh'] = refresh;
    return _save();
  }

  // Changes made here.

  Item? find(Item like) => switch (_rows[_id(like)]) {
    final row? when !row.gone => row.item,
    _ => null,
  };

  /// Saves the change on this device and marks it to be sent.
  Future<void> change({
    Iterable<Item> put = const [],
    Iterable<Item> remove = const [],
  }) => _save(
    rows: show(put: put, remove: remove),
  );

  /// Shows the change without saving it. The rows still have to go to [write],
  /// or to [takeBack] when that fails.
  List<FamilyRow> show({
    Iterable<Item> put = const [],
    Iterable<Item> remove = const [],
  }) {
    final rows = [
      for (final i in remove)
        FamilyRow(_bare(find(i) ?? i), by: me!, dirty: true, gone: true),
      for (final i in put)
        FamilyRow(
          // Read back, so what is kept is exactly what will be sent.
          itemFromJson(i.table, i.id, _bare(i).toJson(), by: me),
          by: me!,
          dirty: true,
        ),
    ];
    for (final row in rows) {
      _rows[_id(row.item)] = row;
    }
    _rebuild();
    return rows;
  }

  /// Which wallet paid is never for the family, so it can't even get in here.
  static Item _bare(Item item) =>
      item is Entry ? item.change(wallet: '') : item;

  bool _current(FamilyRow row) => identical(_rows[_id(row.item)], row);

  /// Saves what [show] gave, without what has changed again since then.
  Future<void> write(List<FamilyRow> rows) =>
      _store.writeFamily(rows: rows.where(_current).toList());

  /// Puts back what is saved on this device. What the family already has stays.
  Future<void> takeBack(List<FamilyRow> rows) async {
    if (rows.isEmpty) return;
    final saved = {for (final r in await _store.loadFamily()) _id(r.item): r};
    for (final row in rows) {
      if (!_current(row) || !row.dirty) continue;
      final id = _id(row.item);
      if (saved[id] case final last?) {
        _rows[id] = last;
      } else {
        _rows.remove(id);
      }
    }
    _rebuild();
  }

  // Sending and fetching.

  Future<String> _docId(String table, String id) async =>
      Vault.hex(await Vault.derive(_key, 'item $table $id', length: 16));

  /// Everyone may change budgets, bills and jars. Expenses, names and
  /// reactions belong to one member. The access rules hold phones to this.
  static bool _shared(Item item) =>
      item is! Entry && item is! Member && item is! Reaction;

  /// What a family can share. Anything else that a changed app sends, such as
  /// a setting or a loan, is passed by.
  static bool _ofFamily(Item item) => switch (item) {
    Entry(:final kind) =>
      kind == Kind.spend || kind == Kind.save || kind == Kind.unsave,
    Wallet() || Debt() || Setting() => false,
    _ => true,
  };

  /// An extra changes no amount, so a version that doesn't know it can go
  /// without it and has nothing to warn about. It is locked under a label of
  /// its own, which 0.5.0 and older can't open and quietly pass by.
  static bool _extra(Item item) => item is Reaction;

  String _about(String doc, String by, {required bool extra}) =>
      '$_fid $doc $by${extra ? ' extra' : ''}';

  /// Sends what is waiting and fetches what is new. [people] also refreshes
  /// who is in the family, and who is asking to join.
  Future<void> sync({bool people = false}) async {
    if (_busy || !available || (!inside && !waiting)) return;
    if (_syncing case final running?) {
      _again = true;
      await running;
      if (!people) return;
    }
    final run = _syncing = _sync(people);
    await run;
  }

  Future<void> _sync(bool people) async {
    final before = trouble;
    try {
      do {
        _again = false;
        if (waiting) await _checkJoin();
        if (!inside) break;
        await _push();
        await _pull();
        if (people) await _readPeople();
      } while (_again);
      trouble = null;
    } on ServiceError catch (e) {
      trouble = e.trouble;
      final refused =
          e.trouble == Trouble.denied || e.trouble == Trouble.signedOut;
      if (refused && inside) await _checkStillIn(e.trouble);
    } finally {
      _syncing = null;
      if (before != trouble) notifyListeners();
    }
  }

  Future<void> _checkStillIn(Trouble why) async {
    if (why != Trouble.signedOut) {
      try {
        if (await _service.get('$_at/members/${_service.uid}') != null) return;
      } on ServiceError {
        return;
      }
    } else {
      // The old ID is dead. The next try starts with a new one.
      _service.uid = _service.refresh = null;
      _link
        ..remove('uid')
        ..remove('refresh');
    }
    await onLeaving?.call();
    await _forget();
    news = tr(
      'This phone is no longer in the family. An owner can invite you back. What you added yourself is still here.',
    );
    notifyListeners();
  }

  /// Drops the shared records and the key from this device.
  Future<void> _forget() {
    _rows.clear();
    places = const [];
    asking = const [];
    _link = {
      if (_service.uid != null) 'uid': _service.uid,
      if (_service.refresh != null) 'refresh': _service.refresh,
    };
    _rebuild();
    return _save(clear: true);
  }

  Future<void> _push() async {
    while (true) {
      final batch = _rows.values.where((r) => r.dirty).take(100).toList();
      if (batch.isEmpty) return;
      final writes = <Write>[];
      for (final row in batch) {
        final id = await _docId(row.item.table, row.item.id);
        writes.add(
          Write.set('$_at/items/$id', {
            'by': me!,
            's': _shared(row.item),
            'c': await Vault.seal(_key, {
              'table': row.item.table,
              'id': row.item.id,
              if (row.gone) 'gone': true,
              'data': row.item.toJson(),
            }, about: _about(id, me!, extra: _extra(row.item))),
          }, stamp: 't'),
        );
      }
      try {
        await _service.commit(writes);
        _sent(batch);
      } on ServiceError catch (e) {
        if (e.trouble != Trouble.denied) rethrow;
        await _pushOneByOne(batch, writes);
      }
      // A row changed again in the meantime is a new row, still to be sent.
      await _save(
        rows: batch.where((r) => !r.dirty && _rows[_id(r.item)] == r),
      );
    }
  }

  void _sent(Iterable<FamilyRow> rows) {
    for (final row in rows) {
      row.dirty = false;
    }
  }

  /// One refused change must not hold back the others. It is dropped, and the
  /// family's copy takes its place.
  Future<void> _pushOneByOne(List<FamilyRow> rows, List<Write> writes) async {
    // Rethrows when it is this phone that is refused.
    if (await _service.get('$_at/members/${_service.uid}') == null) {
      throw const ServiceError(Trouble.denied, 'not a member');
    }
    for (final (i, row) in rows.indexed) {
      try {
        await _service.commit([writes[i]]);
      } on ServiceError catch (e) {
        if (e.trouble != Trouble.denied) rethrow;
        final doc = await _service.get(writes[i].path);
        final theirs = doc == null ? null : await _open(doc);
        if (theirs != null && _rows[_id(row.item)] == row) {
          _rows[_id(row.item)] = theirs;
          await _save(rows: [theirs]);
          _rebuild();
        }
      }
      _sent([row]);
    }
  }

  /// Null for a record that can't be used. One that opens but has unknown
  /// contents comes from a newer version of the app, and is remembered, unless
  /// it is an extra.
  Future<FamilyRow?> _open(Doc doc) async {
    final String by;
    final Map<String, Object?> value;
    var extra = false;
    try {
      by = doc.fields['by']! as String;
      final locked = doc.fields['c']! as String;
      Future<Object?> open() =>
          Vault.open(_key, locked, about: _about(doc.id, by, extra: extra));
      Object? opened;
      try {
        opened = await open();
      } catch (_) {
        extra = true;
        opened = await open();
      }
      value = opened! as Map<String, Object?>;
    } catch (_) {
      return null; // Damaged.
    }
    final gone = value['gone'] == true;
    try {
      final item = itemFromJson(
        value['table']! as String,
        value['id']! as String,
        value['data']! as Map<String, Object?>,
        by: by,
      );
      if (doc.id != await _docId(item.table, item.id) ||
          doc.fields['s'] != _shared(item) ||
          extra != _extra(item) ||
          (item is Member && item.id != by) ||
          !_ofFamily(item) ||
          !believable(item)) {
        return null;
      }
      _skip(doc.id, false);
      return FamilyRow(item, by: by, gone: gone);
    } catch (_) {
      _skip(doc.id, !gone && !extra);
      return null;
    }
  }

  void _skip(String id, bool skipped) {
    if (_skipped.contains(id) == skipped) return;
    _link['skipped'] = [
      for (final other in _skipped)
        if (other != id) other,
      if (skipped) id,
    ];
  }

  Future<void> _pull() async {
    const page = 300;
    final cursor = DateTime.tryParse('${_link['cursor']}');
    // Two phones saving at the same moment can appear slightly out of order,
    // so the last seconds are read again.
    var since = cursor?.subtract(const Duration(seconds: 10));
    while (true) {
      final docs = await _service.changes(_at, 'items', since: since);
      final fresh = <FamilyRow>[];
      final skipped = _skipped;
      for (final doc in docs) {
        final row = await _open(doc);
        if (row == null) continue;
        final mine = _rows[_id(row.item)];
        if (mine != null && (mine.dirty || _same(mine, row))) continue;
        fresh.add(_rows[_id(row.item)] = row);
      }
      if (docs.isNotEmpty) {
        final last = docs.last.fields['t']! as DateTime;
        _link['cursor'] = last.toIso8601String();
        // A batch shares one time and may be split over two pages.
        since = last.subtract(const Duration(microseconds: 1));
      }
      final changed = fresh.isNotEmpty || !identical(skipped, _skipped);
      if (changed) _rebuild();
      if (changed || docs.isNotEmpty && cursor == null) {
        await _save(rows: fresh);
      }
      if (docs.length < page) return;
    }
  }

  static bool _same(FamilyRow a, FamilyRow b) =>
      a.by == b.by &&
      a.gone == b.gone &&
      jsonEncode(a.item.toJson()) == jsonEncode(b.item.toJson());

  // People.

  Future<void> _readPeople() async {
    places = [
      for (final d in await _service.list('$_at/members'))
        Place(
          uid: d.id,
          member: d.fields['m']! as String,
          owner: d.fields['owner'] == true,
        ),
    ];
    final mine = places.where((p) => p.uid == _service.uid).firstOrNull;
    if (mine != null && mine.owner != owner) {
      _link['owner'] = mine.owner;
      if (!mine.owner) _link.remove('recovery');
      await _save();
    }
    if (owner) {
      if (_link['recovery'] == null) await _makeRecovery();
      asking = await _readAsking();
    } else {
      asking = const [];
    }
    notifyListeners();
  }

  Future<List<Asking>> _readAsking() async {
    final requests = [
      for (final d in await _service.list('$_at/requests'))
        if (d.fields['k'] == null) d,
    ];
    if (requests.isEmpty) return const [];
    final invites = {
      for (final d in await _service.list('$_at/invites')) d.id: d,
    };
    final found = <Asking>[];
    for (final d in requests) {
      try {
        final invite =
            await Vault.open(
                  _key,
                  invites[d.id]!.fields['c']! as String,
                  about: '$_fid ${d.id}',
                )
                as Map<String, Object?>;
        final secret = base64Decode(invite['secret']! as String);
        final sealed = d.fields['c']! as String;
        final ask =
            await Vault.open(
                  await Vault.derive(secret, 'ask'),
                  sealed,
                  about: '${d.id} ${d.fields['uid']}',
                )
                as Map<String, Object?>;
        final public = base64Decode(ask['public']! as String);
        found.add(
          Asking(
            invite: d.id,
            uid: d.fields['uid']! as String,
            name: _tidyName(ask['name']! as String),
            number: await Vault.number(public, secret),
            back: invite['back'] as String?,
            public: public,
            secret: secret,
            sealed: sealed,
          ),
        );
      } catch (_) {
        continue; // Not made with one of our invites.
      }
    }
    return found;
  }

  /// Turns service errors into words. Nothing is changed when it throws.
  Future<T> _try<T>(Future<T> Function() action) async {
    if (_busy) throw FamilyProblem(tr('One moment, still working.'));
    _busy = true;
    // Never in the middle of a sync, which uses the same place and key.
    try {
      await _syncing;
      return await action();
    } on ServiceError catch (e) {
      throw FamilyProblem(switch (e.trouble) {
        Trouble.offline => tr('There is no connection. Please try again.'),
        Trouble.busy => tr(
          'Sharing has reached its free limit for today. Please try again tomorrow.',
        ),
        _ => tr('That did not work. Please try again.'),
      });
    } finally {
      _busy = false;
    }
  }

  static String _tidyName(String name) {
    final tidy = cleanText(name).trim();
    if (tidy.isEmpty) throw FamilyProblem(tr('Please add your name.'));
    return tidy;
  }

  /// Starts a family with [first] as its budgets.
  Future<void> create(String name, List<Budget> first) => _try(() async {
    final tidy = _tidyName(name);
    final uid = await _service.signIn();
    final fid = newId(), me = newId();
    final key = Vault.random(32), recovery = Vault.random(16);
    await _service.commit([
      Write.create('families/$fid', {'by': uid}, stamp: 't'),
      Write.create('families/$fid/members/$uid', {'m': me, 'owner': true}),
      ...await _recoveryWrites(fid, me, key, recovery),
    ]);
    _link = {
      'uid': uid,
      'refresh': _service.refresh,
      'fid': fid,
      'key': base64Encode(key),
      'me': me,
      'owner': true,
      'recovery': base64Encode(recovery),
      'app': version,
    };
    places = [Place(uid: uid, member: me, owner: true)];
    await change(
      put: [
        Member(me, name: tidy),
        ...first,
      ],
    );
  });

  static Future<List<Write>> _recoveryWrites(
    String fid,
    String me,
    List<int> key,
    List<int> recovery,
  ) async {
    final id = await _pathOf(recovery, 'recovery');
    return [
      Write.create('recovery/$id', {
        'f': fid,
        'm': me,
        'c': await Vault.seal(await Vault.derive(recovery, 'recover'), {
          'key': base64Encode(key),
        }, about: '$fid $me'),
      }),
      Write.create('families/$fid/codes/$id', {'m': me}),
    ];
  }

  static Future<String> _pathOf(List<int> secret, String use) async =>
      Vault.hex(await Vault.derive(secret, 'path $use', length: 16));

  /// A new owner gets their own code. An older one of theirs stops working.
  Future<void> _makeRecovery() async {
    final recovery = Vault.random(16);
    final old = await _codesOf(me!);
    await _service.commit([
      ...old,
      ...await _recoveryWrites(_fid, me!, _key, recovery),
    ]);
    _link['recovery'] = base64Encode(recovery);
    await _save();
  }

  Future<List<Write>> _codesOf(String member) async => [
    for (final d in await _service.list('$_at/codes'))
      if (d.fields['m'] == member) ...[
        Write.delete('$_at/codes/${d.id}'),
        Write.delete('recovery/${d.id}'),
      ],
  ];

  /// Changes whenever [recoveryCode] does.
  Object? get recoveryKey => _link['recovery'];

  Future<String?> recoveryCode() async => switch (_link['recovery']) {
    final String code => Code.write(CodeType.recovery, base64Decode(code)),
    _ => null,
  };

  /// The hidden ID no longer works. The next request makes a new one. Inside a
  /// family, [sync] finds this out and tells the person.
  Future<void> dropId() async {
    if (inside || waiting) return;
    _service.uid = _service.refresh = null;
    _link
      ..remove('uid')
      ..remove('refresh');
    await _save();
  }

  /// Comes back as the owner this code belongs to.
  Future<void> recover(String code) => _try(() async {
    if (inside) throw FamilyProblem(tr('You are already in a family.'));
    final recovery = await Code.read(CodeType.recovery, code);
    if (recovery == null) {
      throw FamilyProblem(
        tr('That is not a recovery code. Check each letter.'),
      );
    }
    final uid = await _service.signIn();
    final id = await _pathOf(recovery, 'recovery');
    final doc = await _service.get('recovery/$id');
    if (doc == null) {
      throw FamilyGone(tr('This recovery code no longer works.'));
    }
    final fid = doc.fields['f']! as String, me = doc.fields['m']! as String;
    final opened =
        await Vault.open(
              await Vault.derive(recovery, 'recover'),
              doc.fields['c']! as String,
              about: '$fid $me',
            )
            as Map<String, Object?>;
    await _service.commit([
      Write.set('families/$fid/claims/$uid', {'r': id}),
      Write.set('families/$fid/members/$uid', {'m': me, 'owner': true}),
    ]);
    _link = {
      'uid': uid,
      'refresh': _service.refresh,
      'fid': fid,
      'key': opened['key'],
      'me': me,
      'owner': true,
      'recovery': base64Encode(recovery),
      'app': version,
    };
    await _save();
    // The lost phone's ID stops working.
    await _service.commit([
      Write.delete('$_at/claims/$uid'),
      for (final d in await _service.list('$_at/members'))
        if (d.fields['m'] == me && d.id != uid)
          Write.delete('$_at/members/${d.id}'),
    ]);
    await _pull();
    await _readPeople();
  });

  /// A code for one person, for one day. [back] is the member it brings back.
  /// The last one is given again while nobody has used it, unless [another]
  /// is asked for.
  Future<Invite> invite({String? back, bool another = false}) => _try(() async {
    if (back != null && !owner) {
      throw FamilyProblem(tr('Only an owner can invite someone back.'));
    }
    if (back == null && places.length >= familySize) {
      throw FamilyProblem(
        tr('A family can have up to {count} people.', {'count': familySize}),
      );
    }
    if (!another) {
      if (await _openInvite(back) case final open?) return open;
    }
    final secret = Vault.random(16);
    final id = await _pathOf(secret, 'invite');
    final expires = DateTime.now().add(const Duration(hours: 24));
    await _service.commit([
      Write.create('doors/$id', {'f': _fid, 'expires': expires}),
      Write.create('$_at/invites/$id', {
        'expires': expires,
        'c': await Vault.seal(_key, {
          'secret': base64Encode(secret),
          'back': back,
        }, about: '$_fid $id'),
      }),
    ]);
    _link['invites'] = {
      ...?_link['invites'] as Map<String, Object?>?,
      back ?? '': {
        'secret': base64Encode(secret),
        'expires': expires.toIso8601String(),
      },
    };
    await _save();
    return Invite(await Code.write(CodeType.invite, secret), expires);
  });

  /// The invite this device made last, if it still works.
  Future<Invite?> _openInvite(String? back) async {
    final all = _link['invites'] as Map<String, Object?>?;
    final last = all?[back ?? ''] as Map<String, Object?>?;
    if (last == null) return null;
    final expires = DateTime.parse(last['expires']! as String);
    if (!expires.isAfter(DateTime.now())) return null;
    final secret = base64Decode(last['secret']! as String);
    final id = await _pathOf(secret, 'invite');
    final (door, request) = await (
      _service.get('doors/$id'),
      _service.get('$_at/requests/$id'),
    ).wait;
    if (door == null || request != null) return null;
    return Invite(await Code.write(CodeType.invite, secret), expires);
  }

  /// Asks to join. Then [waiting] is true until an owner answers.
  Future<void> ask(String code, String name) => _try(() async {
    if (inside) throw FamilyProblem(tr('You are already in a family.'));
    final tidy = _tidyName(name);
    final secret = await Code.read(CodeType.invite, code);
    if (secret == null) {
      throw FamilyProblem(
        tr(
          'This is not a valid invite. Copy the whole message you were sent, then paste it again.',
        ),
      );
    }
    final uid = await _service.signIn();
    final id = await _pathOf(secret, 'invite');
    final door = await _service.get('doors/$id');
    final old = FamilyProblem(
      tr('This invite was already used or is too old. Ask for a new one.'),
    );
    if (door == null) throw old;
    final fid = door.fields['f']! as String;
    final pair = await Vault.pair();
    try {
      await _service.commit([
        Write.create('families/$fid/requests/$id', {
          'uid': uid,
          'c': await Vault.seal(await Vault.derive(secret, 'ask'), {
            'name': tidy,
            'public': base64Encode(pair.public),
          }, about: '$id $uid'),
        }),
      ]);
    } on ServiceError catch (e) {
      if (e.trouble == Trouble.denied || e.trouble == Trouble.other) throw old;
      rethrow;
    }
    _link['join'] = {
      'fid': fid,
      'id': id,
      'name': tidy,
      'secret': base64Encode(secret),
      'private': base64Encode(pair.private),
      'number': await Vault.number(pair.public, secret),
    };
    await _save();
    notifyListeners();
  });

  Future<void> _checkJoin() async {
    final join = _join!;
    final fid = join['fid']! as String, id = join['id']! as String;
    final path = 'families/$fid/requests/$id';
    final doc = await _service.get(path);
    if (_join != join) return; // Cancelled in the meantime.
    if (doc == null) {
      _link.remove('join');
      news = tr('Your request to join was not accepted.');
      await _save();
      notifyListeners();
      return;
    }
    final answer = doc.fields['k'] as String?;
    if (answer == null) return;
    final sent = jsonDecode(answer) as Map<String, Object?>;
    final key = await Vault.agree(
      base64Decode(join['private']! as String),
      base64Decode(sent['public']! as String),
      base64Decode(join['secret']! as String),
    );
    final opened =
        await Vault.open(key, sent['c']! as String, about: '$fid $id')
            as Map<String, Object?>;
    _link = {
      'uid': _service.uid,
      'refresh': _service.refresh,
      'fid': fid,
      'key': opened['key'],
      'me': opened['me'],
      'owner': false,
      'app': version,
    };
    if (opened['back'] == true) {
      await _save();
    } else {
      await change(put: [Member(me!, name: join['name']! as String)]);
    }
    await _service.commit([Write.delete(path)]);
    await _readPeople();
    news = tr('You are in!');
    notifyListeners();
  }

  Future<void> stopWaiting() => _try(() async {
    final join = _join;
    if (join == null) return;
    await _service.commit([
      Write.delete('families/${join['fid']}/requests/${join['id']}'),
    ]);
    _link.remove('join');
    await _save();
    notifyListeners();
  });

  Future<void> approve(Asking who) => _try(() async {
    final old = [
      for (final p in places)
        if (who.back != null && p.member == who.back) p,
    ];
    if (who.back == null) {
      if (places.length >= familySize) {
        throw FamilyProblem(
          tr('A family can have up to {count} people.', {'count': familySize}),
        );
      }
      bool taken(Member m) => m.name.toLowerCase() == who.name.toLowerCase();
      if (book.members.any(taken)) {
        throw FamilyProblem(
          tr(
            'There is already a {name} here. If they lost their phone, use “Invite back” instead. If not, ask them to add another name.',
            {'name': who.name},
          ),
        );
      }
    }
    final member = who.back ?? newId();
    final pair = await Vault.pair();
    final key = await Vault.agree(pair.private, who._public, who._secret);
    await _service.commit([
      Write.set('$_at/members/${who.uid}', {
        'm': member,
        'owner': old.any((p) => p.owner),
      }),
      for (final p in old)
        if (p.uid != who.uid) Write.delete('$_at/members/${p.uid}'),
      Write.set('$_at/requests/${who.invite}', {
        'uid': who.uid,
        'c': who._sealed,
        'k': jsonEncode({
          'public': base64Encode(pair.public),
          'c': await Vault.seal(key, {
            'key': _link['key'],
            'me': member,
            'back': who.back != null,
          }, about: '$_fid ${who.invite}'),
        }),
      }),
      Write.delete('$_at/invites/${who.invite}'),
      Write.delete('doors/${who.invite}'),
    ]);
    await _readPeople();
  });

  Future<void> decline(Asking who) => _try(() async {
    await _service.commit([
      Write.delete('$_at/requests/${who.invite}'),
      Write.delete('$_at/invites/${who.invite}'),
      Write.delete('doors/${who.invite}'),
    ]);
    await _readPeople();
  });

  Future<void> remove(Place place) => _try(() async {
    await _service.commit([
      ...await _codesOf(place.member),
      Write.delete('$_at/members/${place.uid}'),
    ]);
    await _readPeople();
  });

  Future<void> makeOwner(Place place) => _try(() async {
    await _service.commit([
      Write.set('$_at/members/${place.uid}', {
        'm': place.member,
        'owner': true,
      }),
    ]);
    await _readPeople();
  });

  Future<void> rename(String name) async {
    final tidy = _tidyName(name);
    if (book.members.any(
      (m) => m.id != me && m.name.toLowerCase() == tidy.toLowerCase(),
    )) {
      throw FamilyProblem(
        tr('There is already a {name} in the family.', {'name': tidy}),
      );
    }
    await change(put: [Member(me!, name: tidy)]);
  }

  /// The only owner must first make someone else an owner. When the last
  /// member leaves, the family's records are erased from the service.
  Future<void> leave() => _try(() async {
    await _push();
    await _readPeople();
    final others = places.where((p) => p.uid != _service.uid);
    if (owner && others.isNotEmpty && !others.any((p) => p.owner)) {
      throw FamilyProblem(
        tr('You are the only owner. Make someone else an owner first.'),
      );
    }
    if (others.isEmpty) {
      while (true) {
        final docs = await _service.changes(_at, 'items');
        if (docs.isEmpty) break;
        await _service.commit([
          for (final d in docs) Write.delete('$_at/items/${d.id}'),
        ]);
      }
    }
    await _service.commit([
      if (owner) ...await _codesOf(me!),
      Write.delete('$_at/members/${_service.uid}'),
    ]);
    await onLeaving?.call();
    await _forget();
  });

  /// Erases this device only, like uninstalling. The family is not told.
  Future<void> erase() async {
    await _syncing;
    await _forget();
  }
}
