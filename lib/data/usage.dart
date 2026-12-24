import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'book.dart';
import 'family/config.dart';
import 'models.dart';
import 'store.dart';
import 'version.dart';

/// Counts how many phones use the app, for the page in web/admin. Once a day
/// it sends one small record under a random number that is used for nothing
/// else. It goes without the hidden ID of family sharing, so nothing leads
/// from one to the other. The privacy note lists all that is sent.
class Usage extends ChangeNotifier {
  Usage(
    this._store,
    this._config, {
    http.Client? client,
    required this.ready,
    required this.about,
    DateTime Function()? now,
  }) : _http = client ?? http.Client(),
       _now = now ?? DateTime.now;

  final Store _store;
  final ServiceConfig _config;
  final http.Client _http;
  final DateTime Function() _now;

  /// Someone who only looked at the first screen is not counted.
  final bool Function() ready;

  /// What is turned on here, at the time of sending.
  final ({String language, bool family, bool backup}) Function() about;

  /// The most days one phone tells about.
  static const most = 190;

  /// Kept on this device only, and never in a backup.
  Map<String, Object?> _state = {};
  Future<void> _saving = Future.value();
  Future<void>? _sending;
  String? _lastError;
  var _closed = false;

  /// Builds for trying things out never count in the real numbers.
  bool get available =>
      _config.ready &&
      (kReleaseMode || _config.project != serviceConfig.project);

  bool get on => available && _state['off'] != true;

  Future<void> load() async => _state = await _store.loadUsage();

  Future<void> _keep(Map<String, Object?> change) {
    _state = {..._state, ...change};
    final now = _state;
    if (!_closed) notifyListeners();
    return _saving = _saving
        .then((_) => _store.writeUsage(now))
        // It is only a count. The app goes on without it.
        .catchError((_) {});
  }

  /// Also deletes what this phone has sent, now or when it is online again.
  Future<void> turnOff() async {
    final id = _state['id'];
    await _sending;
    _state = {};
    await _keep({'off': true, 'forget': ?id});
    await check();
  }

  Future<void> turnOn() async {
    await _keep({'off': false});
    await check();
  }

  /// Counts that something went wrong, without what it was.
  void failed(Object error) {
    // A fault on screen comes back with every frame.
    final text = '$error';
    if (!on || !ready() || text == _lastError) return;
    _lastError = text;
    final fresh = _state['version'] != appVersion;
    final before = fresh ? 0 : _state['errors'] as int? ?? 0;
    unawaited(
      _keep({
        'version': appVersion,
        'errors': before >= 999 ? before : before + 1,
      }),
    );
  }

  /// To call when the app is opened or comes back.
  Future<void> check() =>
      _sending ??= _check().whenComplete(() => _sending = null);

  Future<void> _check() async {
    if (!available) return;
    if (_state['forget'] case final String id) {
      if (await _commit({'delete': _name(id)})) {
        await _keep({'forget': null});
      }
    }
    if (!on || !ready()) return;
    final today = dayKey(_now());
    final days = [
      ...'${_state['days'] ?? ''}'.split(',').where((d) => d.isNotEmpty),
    ];
    if (!days.contains(today)) {
      days.add(today);
      await _keep({
        'id': _state['id'] ?? newId(),
        'since': _state['since'] ?? today,
        'days': days
            .skip(days.length > most ? days.length - most : 0)
            .join(','),
      });
    }
    if (_state['sent'] == today) return;
    if (_state['version'] != appVersion) {
      await _keep({'version': appVersion, 'errors': 0});
    }
    // It may have been turned off in the meantime.
    if (_state case {
      'id': final String id,
      'since': final String since,
      'days': final String days,
    } when on) {
      final (:language, :family, :backup) = about();
      final ok = await _commit({
        'update': {
          'name': _name(id),
          'fields': {
            'since': {'stringValue': since},
            'days': {'stringValue': days},
            'version': {'stringValue': appVersion},
            'kind': {'stringValue': _kind},
            'language': {'stringValue': language},
            'family': {'booleanValue': family},
            'backup': {'booleanValue': backup},
            'errors': {'integerValue': '${_state['errors'] ?? 0}'},
          },
        },
        'updateTransforms': [
          {'fieldPath': 't', 'setToServerValue': 'REQUEST_TIME'},
        ],
      });
      if (ok) await _keep({'sent': today});
    }
  }

  static String get _kind => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'iphone',
    TargetPlatform.android when !kIsWeb => 'android',
    _ => 'web',
  };

  String _name(String id) =>
      'projects/${_config.project}/databases/(default)/documents/phones/$id';

  /// False when it did not get through. Then it is tried again later.
  Future<bool> _commit(Map<String, Object?> write) async {
    try {
      final reply = await _http
          .post(
            Uri.parse(
              '${_config.firestore}/v1/projects/${_config.project}/databases/'
              '(default)/documents:commit?key=${_config.apiKey}',
            ),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'writes': [write],
            }),
          )
          .timeout(const Duration(seconds: 20));
      return reply.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
