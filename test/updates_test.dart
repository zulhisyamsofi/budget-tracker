import 'dart:convert';
import 'dart:io';

import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/updates.dart';
import 'package:budget_tracker/data/version.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _releases = 'https://github.com/zulhisyamsofi/budget-tracker/releases/';

Map<String, Object?> release(
  String tag, {
  String url = '${_releases}download/x/app.apk',
  String state = 'uploaded',
}) => {
  'tag_name': tag,
  'assets': [
    {'state': 'uploaded', 'browser_download_url': '${_releases}notes.txt'},
    {'state': state, 'browser_download_url': url},
  ],
};

void main() {
  test('the version is the same in both places', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('\nversion: $appVersion+'),
    );
  });

  test('only a newer version that can be downloaded counts', () {
    for (final tag in ['v0.5.1', '0.6.0', 'v0.10.0', 'v1.0.0']) {
      expect(newerApk(release(tag), '0.5.0'), isNotNull, reason: tag);
    }
    for (final tag in ['v0.5.0', 'v0.4.9', 'v0.4.10', 'newest', 'v1.0']) {
      expect(newerApk(release(tag), '0.5.0'), isNull, reason: tag);
    }
    expect(newerApk({'tag_name': 'v1.0.0', 'assets': []}, '0.5.0'), isNull);
    expect(newerApk(release('v1.0.0', state: 'starter'), '0.5.0'), isNull);
    expect(
      newerApk(release('v1.0.0', url: 'https://example.com/a.apk'), '0.5.0'),
      isNull,
    );
    expect(newerApk('no', '0.5.0'), isNull);
  });

  test(
    'asks once an hour, again after being offline, only on Android',
    () async {
      var asked = 0, offline = true;
      var now = DateTime(2026, 12, 23, 10);
      final updates = Updates(
        clock: () => now,
        client: MockClient((_) async {
          asked++;
          if (offline) throw const SocketException('No connection');
          return http.Response(jsonEncode(release('v99.0.0')), 200);
        }),
      );
      await updates.check();
      expect(updates.found, isNull);
      offline = false;
      await updates.check();
      await updates.check();
      expect(asked, 2);
      expect(updates.found, isNotNull);
      now = now.add(const Duration(hours: 1));
      await updates.check();
      expect(asked, 3);

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      now = now.add(const Duration(hours: 1));
      await updates.check();
      debugDefaultTargetPlatformOverride = null;
      expect(asked, 3);
    },
  );

  test('someone without a family stays offline', () async {
    final data = Controller(
      Store(NativeDatabase.memory()),
      client: MockClient((_) async => fail('went online')),
    );
    await data.load();
    await data.lookForUpdate();
  });
}
