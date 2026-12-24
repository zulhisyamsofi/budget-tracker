import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

enum Trouble {
  /// No connection, or the service did not answer.
  offline,

  /// The access rules said no.
  denied,

  /// Today's free limit is used up, or too many tries.
  busy,

  /// The hidden ID no longer works.
  signedOut,
  other,
}

class ServiceError implements Exception {
  const ServiceError(this.trouble, [this.detail = '']);
  final Trouble trouble;
  final String detail;
  @override
  String toString() => 'ServiceError(${trouble.name} $detail)';
}

class Doc {
  const Doc(this.id, this.fields);
  final String id;
  final Map<String, Object?> fields;
}

/// One change in a [Service.commit].
class Write {
  const Write.set(this.path, Map<String, Object> this.fields, {this.stamp})
    : fresh = false;

  /// Fails when the document is already there.
  const Write.create(this.path, Map<String, Object> this.fields, {this.stamp})
    : fresh = true;
  const Write.delete(this.path) : fields = null, stamp = null, fresh = false;
  final String path;
  final Map<String, Object>? fields;

  /// A field that gets the server's time.
  final String? stamp;
  final bool fresh;
}

/// The little of Firebase this app needs, over plain web requests: a hidden ID
/// for this device, and reading and writing documents.
class Service {
  Service(
    this.config, {
    http.Client? client,
    this.refresh,
    this.uid,
    required this.onSignIn,
  }) : _http = client ?? http.Client();

  final ServiceConfig config;
  final http.Client _http;

  /// Saved by the caller, so the device keeps its ID.
  String? refresh, uid;
  final Future<void> Function(String uid, String refresh) onSignIn;

  String? _token;
  var _expires = DateTime.fromMillisecondsSinceEpoch(0);

  String get _root =>
      'projects/${config.project}/databases/(default)/documents';

  Future<Object?> _send(
    Uri url, {
    Object? body,
    bool form = false,
    String? token,
  }) async {
    final http.Response reply;
    final text = body == null || form ? '' : jsonEncode(body);
    try {
      final headers = {
        if (token != null) 'Authorization': 'Bearer $token',
        if (body != null && !form) 'Content-Type': 'application/json',
      };
      reply =
          await (body == null
                  ? _http.get(url, headers: headers)
                  : _http.post(url, headers: headers, body: form ? body : text))
              // A long backup needs more time on a slow connection.
              .timeout(Duration(seconds: 20 + text.length ~/ 20000));
    } catch (e) {
      throw ServiceError(Trouble.offline, '$e');
    }
    if (reply.statusCode == 200) {
      return jsonDecode(utf8.decode(reply.bodyBytes));
    }
    throw ServiceError(switch (reply.statusCode) {
      401 => Trouble.signedOut,
      403 => Trouble.denied,
      429 => Trouble.busy,
      >= 500 => Trouble.offline,
      _ => Trouble.other,
    }, '${reply.statusCode} ${reply.body}');
  }

  Future<String>? _signing;

  /// Family sharing and the backup may ask at the same time, and must not end
  /// up with two IDs.
  Future<String> _auth() =>
      _signing ??= _signInOrRefresh().whenComplete(() => _signing = null);

  Future<String> _signInOrRefresh() async {
    if (_token case final token? when DateTime.now().isBefore(_expires)) {
      return token;
    }
    final Map<String, Object?> reply;
    if (refresh == null) {
      reply =
          await _send(
                Uri.parse(
                  '${config.identity}/v1/accounts:signUp?key=${config.apiKey}',
                ),
                body: {'returnSecureToken': true},
              )
              as Map<String, Object?>;
      uid = reply['localId']! as String;
      refresh = reply['refreshToken']! as String;
      _token = reply['idToken']! as String;
      await onSignIn(uid!, refresh!);
    } else {
      try {
        reply =
            await _send(
                  Uri.parse('${config.token}/v1/token?key=${config.apiKey}'),
                  body: {
                    'grant_type': 'refresh_token',
                    'refresh_token': refresh!,
                  },
                  form: true,
                )
                as Map<String, Object?>;
      } on ServiceError catch (e) {
        // A 400 here means that the ID was deleted or is no longer valid.
        if (e.trouble == Trouble.other) {
          throw ServiceError(Trouble.signedOut, e.detail);
        }
        rethrow;
      }
      _token = reply['id_token']! as String;
      final next = reply['refresh_token'] as String?;
      if (next != null && next != refresh) {
        refresh = next;
        await onSignIn(uid!, next);
      }
    }
    final seconds = int.parse('${reply['expiresIn'] ?? reply['expires_in']}');
    _expires = DateTime.now().add(Duration(seconds: seconds - 120));
    return _token!;
  }

  /// This device's hidden ID, made when first needed.
  Future<String> signIn() async {
    await _auth();
    return uid!;
  }

  Uri _url(String path) =>
      Uri.parse('${config.firestore}/v1/${Uri.encodeFull('$_root$path')}');

  /// Null when there is no such document.
  Future<Doc?> get(String path) async {
    try {
      return _doc(await _send(_url('/$path'), token: await _auth()));
    } on ServiceError catch (e) {
      if (e.detail.startsWith('404')) return null;
      rethrow;
    }
  }

  /// Only the fields in [only], when given.
  Future<List<Doc>> list(String path, {List<String>? only}) async {
    final reply =
        await _send(
              _url('/$path').replace(
                queryParameters: {'pageSize': '300', 'mask.fieldPaths': ?only},
              ),
              token: await _auth(),
            )
            as Map<String, Object?>;
    return [for (final d in reply['documents'] as List? ?? []) _doc(d)];
  }

  /// Documents stamped after [since], oldest first.
  Future<List<Doc>> changes(
    String parent,
    String collection, {
    DateTime? since,
    int limit = 300,
  }) async {
    final reply =
        await _send(
              _url('/$parent:runQuery'),
              token: await _auth(),
              body: {
                'structuredQuery': {
                  'from': [
                    {'collectionId': collection},
                  ],
                  if (since != null)
                    'where': {
                      'fieldFilter': {
                        'field': {'fieldPath': 't'},
                        'op': 'GREATER_THAN',
                        'value': _encode(since),
                      },
                    },
                  'orderBy': [
                    {
                      'field': {'fieldPath': 't'},
                    },
                  ],
                  'limit': limit,
                },
              },
            )
            as List;
    return [
      for (final row in reply)
        if ((row as Map)['document'] case final doc?) _doc(doc),
    ];
  }

  /// All of these happen, or none.
  Future<void> commit(List<Write> writes) async {
    await _send(
      _url(':commit'),
      token: await _auth(),
      body: {
        'writes': [
          for (final w in writes)
            if (w.fields case final fields?)
              {
                'update': {
                  'name': '$_root/${w.path}',
                  'fields': {
                    for (final f in fields.entries) f.key: _encode(f.value),
                  },
                },
                if (w.stamp != null)
                  'updateTransforms': [
                    {'fieldPath': w.stamp, 'setToServerValue': 'REQUEST_TIME'},
                  ],
                if (w.fresh) 'currentDocument': {'exists': false},
              }
            else
              {'delete': '$_root/${w.path}'},
        ],
      },
    );
  }

  static Map<String, Object> _encode(Object value) => switch (value) {
    final String v => {'stringValue': v},
    final bool v => {'booleanValue': v},
    final int v => {'integerValue': '$v'},
    final DateTime v => {'timestampValue': v.toUtc().toIso8601String()},
    _ => throw ArgumentError.value(value),
  };

  static Doc _doc(Object? json) {
    final doc = json! as Map<String, Object?>;
    return Doc((doc['name']! as String).split('/').last, {
      for (final MapEntry(:key, :value)
          in (doc['fields'] as Map<String, Object?>? ?? {}).entries)
        key: switch (value) {
          {'stringValue': final String v} => v,
          {'booleanValue': final bool v} => v,
          {'integerValue': final String v} => int.parse(v),
          {'timestampValue': final String v} => _time(v),
          _ => null,
        },
    });
  }

  /// Dart keeps microseconds, the service up to nanoseconds.
  static DateTime _time(String text) => DateTime.parse(
    text.replaceFirstMapped(RegExp(r'(\.\d{6})\d+'), (m) => m[1]!),
  );
}
