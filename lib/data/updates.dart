import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'version.dart';

const _repo = 'zulhisyamsofi/budget-tracker';

/// Looks for a newer .apk on the GitHub Releases page. Only for Android: the
/// web app updates by itself.
class Updates extends ChangeNotifier {
  Updates({http.Client? client, DateTime Function()? clock})
    : _http = client ?? http.Client(),
      _clock = clock ?? DateTime.now;
  final http.Client _http;
  final DateTime Function() _clock;
  DateTime? _checked;
  var _checking = false;
  var _closed = false;

  /// Where to download the newer version, or null when there is none.
  Uri? found;

  /// Asks at most once an hour. GitHub allows 60 questions an hour from one
  /// connection.
  Future<void> check() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final now = _clock();
    final last = _checked;
    if (_checking ||
        last != null && now.difference(last) < const Duration(hours: 1)) {
      return;
    }
    _checking = true;
    try {
      final reply = await _http
          .get(Uri.https('api.github.com', '/repos/$_repo/releases/latest'))
          .timeout(const Duration(seconds: 20));
      _checked = now;
      if (reply.statusCode != 200) return; // Such as no release yet.
      found = newerApk(jsonDecode(utf8.decode(reply.bodyBytes)), appVersion);
      if (!_closed) notifyListeners();
    } catch (_) {
      // Offline, or an answer that makes no sense. It is asked again later.
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

/// The .apk in GitHub's description of a [release], if it is newer than
/// [current].
Uri? newerApk(Object? release, String current) {
  if (release case {
    'tag_name': final String tag,
    'assets': final List<Object?> assets,
  } when _newer(tag, current)) {
    for (final asset in assets) {
      if (asset
          case {'state': 'uploaded', 'browser_download_url': final String url}
          when url.startsWith('https://github.com/$_repo/releases/') &&
              url.endsWith('.apk')) {
        return Uri.parse(url);
      }
    }
  }
  return null;
}

bool _newer(String tag, String current) {
  final a = _numbers(tag), b = _numbers(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

List<int>? _numbers(String version) {
  final match = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$').firstMatch(version.trim());
  return match == null
      ? null
      : [for (var i = 1; i <= 3; i++) int.parse(match[i]!)];
}
