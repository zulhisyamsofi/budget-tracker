import 'dart:async';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';

import 'language.dart';
import 'backup.dart';
import 'family/family.dart';
import 'family/service.dart';
import 'family/vault.dart';
import 'models.dart';
import 'store.dart';

/// A reason that can be shown to the person as it is.
class BackupProblem implements Exception {
  const BackupProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

/// One of the copies online, still locked.
class CopyInfo {
  const CopyInfo(this.slot, this.parts, this.at);
  final int slot, parts;
  final DateTime at;
}

/// An opened copy, checked and ready to restore.
class FoundCopy {
  const FoundCopy(this.info, this.items, this.family);
  final CopyInfo info;
  final List<Item> items;

  /// The recovery code of the family this person is an owner of.
  final String? family;
}

/// What a backup code leads to.
class FoundBackup {
  const FoundBackup(this.secret, this.copies);
  final Uint8List secret;

  /// Newest first, never empty.
  final List<CopyInfo> copies;
}

/// Keeps a locked copy of the person's own records online, by itself. A code
/// opens it on another phone. There are up to seven copies: one for each of the
/// last days with changes.
class CloudBackup extends ChangeNotifier {
  CloudBackup(
    this._store,
    this._service,
    this._family, {
    required this.items,
    required this.now,
    this.wait = const Duration(seconds: 15),
  });

  final Store _store;
  final Service _service;
  final Family _family;

  /// The records to copy. Empty before the app is set up.
  final List<Item> Function() items;
  final DateTime Function() now;

  /// How long after the last change a copy is sent.
  final Duration wait;

  static const _slots = 7, _partSize = 900000, _maxParts = 10;

  /// Unpacked. Many times more than ten parts of real records come to.
  static const _mostBytes = 300 * 1024 * 1024;

  Map<String, Object?> _state = {};
  Future<void> _saving = Future.value();
  Future<void>? _sending;
  Timer? _timer;
  var _changes = 0;
  var _closed = false;

  bool get available => _service.config.ready;
  bool get on => _state['secret'] != null;

  /// The person has copied the code or written it down.
  bool get codeKept => _state['kept'] == true;

  /// Something changed since the last copy.
  bool get behind => _state['dirty'] == true;
  DateTime? get last => switch (_state['last']) {
    final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
    _ => null,
  };

  /// The last problem, or null when all is well.
  Trouble? trouble;

  /// Something to tell the person once.
  String? news;

  Uint8List get _secret => base64Decode(_state['secret']! as String);

  Future<void> load() async {
    _state = await _store.loadBackup();
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_closed) super.notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _save() {
    final state = {..._state};
    return _saving = _saving
        .catchError((_) {})
        .then((_) => _store.writeBackup(state));
  }

  static Future<String> _pathOf(List<int> secret) async =>
      'backups/${Vault.hex(await Vault.derive(secret, 'path backup', length: 16))}';

  static String _about(String path, int slot) => '$path $slot';

  static String _part(String path, int slot, int part) =>
      '$path/copies/$slot${part == 0 ? '' : '-$part'}';

  // Sending.

  /// Call after each change to the records.
  void touch() {
    if (!on) return;
    _changes++;
    if (!behind) {
      _state['dirty'] = true;
      unawaited(_save());
      notifyListeners();
    }
    _later(wait);
  }

  void _later(Duration time) {
    if (_closed) return;
    _timer?.cancel();
    _timer = Timer(time, () => unawaited(send()));
  }

  /// Sends a copy if something changed. Never throws: it tries again later.
  Future<void> send() async {
    _timer?.cancel();
    if (!on || !behind || _closed) return;
    if (_sending case final running?) return running;
    final run = _sending = _trySend();
    await run;
  }

  Future<void> _trySend() async {
    final before = trouble;
    try {
      await _upload();
      trouble = null;
    } on ServiceError catch (e) {
      trouble = e.trouble;
      if (e.trouble == Trouble.signedOut) await _family.dropId();
      if (e.trouble == Trouble.denied) await _checkStillOurs();
      if (on) {
        _later(Duration(minutes: e.trouble == Trouble.busy ? 60 : 2));
      }
    } on BackupProblem catch (e) {
      trouble = Trouble.other;
      if (news != e.message) news = e.message;
    } finally {
      _sending = null;
      if (before != trouble || news != null) notifyListeners();
    }
    // Something was added while the copy was on its way.
    if (trouble == null && on && behind) _later(wait);
  }

  Future<void> _upload() async {
    final records = items();
    // An empty app must never replace a good copy.
    if (!records.any((i) => i is Wallet)) return;
    final state = _state;
    final count = _changes;
    final time = now();
    final secret = _secret;
    final path = await _pathOf(secret);
    final today = dayKey(time);
    // The day's first copy takes the place of the oldest one.
    final slot = state['day'] == today
        ? state['slot']! as int
        : (state['slot'] as int? ?? 0) % _slots + 1;
    final text = jsonEncode({
      'backup': encodeBackup(records, time),
      'family': await _family.recoveryCode(),
    });
    final sealed = await Vault.sealBytes(
      await Vault.derive(secret, 'backup'),
      GZipEncoder().encodeBytes(utf8.encode(text)),
      about: _about(path, slot),
    );
    final parts = (sealed.length / _partSize).ceil();
    if (parts > _maxParts) {
      throw BackupProblem(
        tr(
          'Your records are too many for the automatic backup. Please save a file in Settings instead.',
        ),
      );
    }
    final device = state['device']! as String;
    await _service.commit([
      // Only the first time, so that a phone that was replaced is refused.
      if (state['claimed'] != true) Write.set(path, {'d': device}),
      for (var i = 0; i < parts; i++)
        Write.set(_part(path, slot, i), {
          'c': sealed.substring(
            i * _partSize,
            i == parts - 1 ? sealed.length : (i + 1) * _partSize,
          ),
          'd': device,
          'n': parts,
        }, stamp: 't'),
    ]);
    // Turned off or replaced in the meantime.
    if (!identical(_state, state)) return;
    _state
      ..['claimed'] = true
      ..['slot'] = slot
      ..['day'] = today
      ..['last'] = time.millisecondsSinceEpoch;
    if (count == _changes) _state.remove('dirty');
    await _save();
    notifyListeners();
  }

  /// Refused: the backup may have moved to another phone, or be deleted.
  Future<void> _checkStillOurs() async {
    final state = _state;
    final Doc? head;
    try {
      head = await _service.get(await _pathOf(_secret));
    } on ServiceError {
      return;
    }
    if (!identical(_state, state) || head?.fields['d'] == state['device']) {
      return;
    }
    await forget();
    news = head == null
        ? tr(
            'The online backup was deleted from another phone, so automatic backup is off.',
          )
        : tr(
            'Your backup now belongs to another phone, so automatic backup is off here.',
          );
  }

  // What the person does.

  Future<T> _try<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ServiceError catch (e) {
      if (e.trouble == Trouble.signedOut) await _family.dropId();
      throw BackupProblem(switch (e.trouble) {
        Trouble.offline => tr('There is no connection. Please try again.'),
        Trouble.busy => tr(
          'The backup has reached its free limit for today. Please try again tomorrow.',
        ),
        _ => tr('That did not work. Please try again.'),
      });
    }
  }

  static Map<String, Object?> _fresh(List<int> secret) => {
    'secret': base64Encode(secret),
    'device': Vault.hex(Vault.random(16)),
    'dirty': true,
  };

  /// Is on only once the first copy has arrived.
  Future<void> turnOn() => _try(() async {
    if (on) return;
    _state = _fresh(Vault.random(16));
    try {
      await _upload();
      trouble = null;
    } catch (_) {
      _state = {};
      rethrow;
    } finally {
      notifyListeners();
    }
  });

  Future<String?> code() async =>
      on ? await Code.write(CodeType.backup, _secret) : null;

  Future<void> keptCode() async {
    if (!on || codeKept) return;
    _state['kept'] = true;
    notifyListeners();
    await _save();
  }

  /// Turns it off and deletes every copy online.
  Future<void> turnOff() => _try(() async {
    if (!on) return;
    _timer?.cancel();
    await _sending;
    if (!on) return;
    final path = await _pathOf(_secret);
    await _service.commit([
      for (final d in await _service.list('$path/copies', only: ['n']))
        Write.delete('$path/copies/${d.id}'),
      Write.delete(path),
    ]);
    await forget();
  });

  /// Stops on this device only. The copies stay online.
  Future<void> forget() async {
    _timer?.cancel();
    if (_state.isEmpty) return;
    _state = {};
    trouble = null;
    await _save();
    notifyListeners();
  }

  /// Looks up the copies that [text] opens.
  Future<FoundBackup> find(String text) => _try(() async {
    final secret = await Code.read(CodeType.backup, text);
    if (secret == null) {
      throw BackupProblem(
        await Code.read(CodeType.recovery, text) != null
            ? tr(
                'This code is for your family budget. Use it in Family, under “I have a recovery code”.',
              )
            : tr('That is not a backup code. Check each letter.'),
      );
    }
    final path = await _pathOf(secret);
    final docs = await _service.list('$path/copies', only: ['n', 't']);
    final copies = [
      for (final d in docs)
        if ((int.tryParse(d.id), d.fields) case (
          final int slot,
          {'n': final int parts, 't': final DateTime at},
        ) when parts >= 1 && parts <= _maxParts)
          CopyInfo(slot, parts, at.toLocal()),
    ]..sort((a, b) => b.at.compareTo(a.at));
    if (copies.isEmpty) {
      throw BackupProblem(
        tr('There is no backup for this code. It may have been deleted.'),
      );
    }
    return FoundBackup(secret, copies);
  });

  /// Fetches, opens and checks one copy.
  Future<FoundCopy> open(FoundBackup backup, CopyInfo copy) => _try(() async {
    final path = await _pathOf(backup.secret);
    final docs = await Future.wait([
      for (var i = 0; i < copy.parts; i++)
        _service.get(_part(path, copy.slot, i)),
    ]);
    final damaged = BackupProblem(
      tr('This copy could not be opened. Try an older day.'),
    );
    final Map<String, Object?> opened;
    try {
      final bytes = await Vault.openBytes(
        await Vault.derive(backup.secret, 'backup'),
        docs.map((d) => d!.fields['c']! as String).join(),
        about: _about(path, copy.slot),
      );
      opened =
          jsonDecode(
                utf8.decode(
                  GZipDecoder().decodeBytes(bytes, maxOutputSize: _mostBytes),
                ),
              )
              as Map<String, Object?>;
    } catch (_) {
      throw damaged;
    }
    try {
      return FoundCopy(
        copy,
        decodeBackup(opened['backup']! as String),
        opened['family'] as String?,
      );
    } on FormatException catch (e) {
      throw BackupProblem(e.message);
    }
  });

  /// This device goes on with the backup it was restored from. The phone that
  /// had it before stops.
  Future<void> adopt(FoundBackup backup, FoundCopy copy) async {
    _timer?.cancel();
    _state = _fresh(backup.secret)
      ..['kept'] = true
      ..['slot'] = backup.copies.first.slot
      ..['last'] = copy.info.at.millisecondsSinceEpoch;
    trouble = null;
    await _save();
    notifyListeners();
    unawaited(send());
  }
}
