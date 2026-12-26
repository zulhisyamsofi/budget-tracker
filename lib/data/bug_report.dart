import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'family/config.dart';
import 'language.dart';
import 'version.dart';

/// The longest description. The access rules have the same limit.
const longestReport = 700;

/// The largest screenshot, in bytes. The free Firebase plan has no room for
/// files, so it goes inside the report, which can't be much larger.
const largestPicture = 440000;

/// What went wrong. The person sees it translated, the developer in English.
/// The access rules have the same list.
const bugKinds = [
  'Wrong amount',
  'Not working',
  'Chat misread me',
  'Looks wrong',
  'Closes or freezes',
  'Something else',
];

/// Everything the developer gets, apart from the screenshot. Never records.
class BugReport {
  const BugReport({required this.kind, required this.text, required this.app});
  final String kind, text;

  /// The version, phone, language and layout, as shown to the person.
  final String app;
}

/// What the developer needs to know about the app, in English.
String aboutApp({
  required String phone,
  required bool grid,
  required bool family,
}) => [
  'Budget Tracker $appVersion',
  phone,
  language == Language.ms ? 'Malay' : 'English',
  grid ? 'Grid' : 'Chat',
  family ? 'Family side' : 'Personal side',
].join(', ');

/// Puts reports in Firebase, for the page in web/admin. Like the usage count,
/// they go without the hidden ID of family sharing.
class BugBox {
  BugBox(this._config, {http.Client? client, Random? random})
    : _http = client ?? http.Client(),
      _random = random ?? Random();
  final ServiceConfig _config;
  final http.Client _http;
  final Random _random;

  /// The box has this many places, so that nobody can fill up the free plan,
  /// which family sharing and backups need too. Deleting on the admin page
  /// makes room.
  static const places = 100;

  /// Builds for trying things out never send to the real one.
  bool get available =>
      _config.ready &&
      (kReleaseMode || _config.project != serviceConfig.project);

  /// False when it did not get through.
  Future<bool> put(BugReport report, [Uint8List? picture]) async {
    if (!available) return false;
    final fields = {
      'kind': {'stringValue': report.kind},
      'text': {'stringValue': report.text.trim()},
      'app': {'stringValue': report.app},
      if (picture != null) 'picture': {'stringValue': base64Encode(picture)},
    };
    // A place that is taken gives the same answer as a report that is refused.
    final free = [for (var i = 0; i < places; i++) i]..shuffle(_random);
    for (final place in free.take(5)) {
      try {
        final reply = await _http
            .post(
              Uri.parse(
                '${_config.firestore}/v1/projects/${_config.project}/databases/'
                '(default)/documents:commit?key=${_config.apiKey}',
              ),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'writes': [
                  {
                    'update': {
                      'name':
                          'projects/${_config.project}/databases/(default)/'
                          'documents/reports/${'$place'.padLeft(2, '0')}',
                      'fields': fields,
                    },
                    'updateTransforms': [
                      {'fieldPath': 't', 'setToServerValue': 'REQUEST_TIME'},
                    ],
                  },
                ],
              }),
            )
            .timeout(const Duration(seconds: 20));
        if (reply.statusCode == 200) return true;
        if (reply.statusCode != 403) return false;
      } catch (_) {
        return false;
      }
    }
    return false;
  }
}
