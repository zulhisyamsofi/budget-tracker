import 'dart:convert';
import 'dart:io';

import 'package:budget_tracker/data/family/service.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:budget_tracker/data/usage.dart';
import 'package:budget_tracker/data/version.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'family_test.dart' show Line, config;

/// The usage count, against the Firebase emulators with the real rules.
void main() {
  if (Platform.environment['FIRESTORE_EMULATOR_HOST'] == null) {
    test('usage rules', () {}, skip: 'Needs the Firebase emulators');
    return;
  }
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime(2026, 12, 25, 9);
  late Store store;
  setUp(() => store = Store(NativeDatabase.memory()));
  final root =
      '${config.firestore}/v1/projects/${config.project}/databases/(default)'
      '/documents';
  final line = Line();
  Future<int> status(
    String path, {
    String method = 'GET',
    Object? body,
    String? token,
  }) async {
    final request = http.Request(method, Uri.parse('$root$path'));
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) request.body = jsonEncode(body);
    return (await line.send(request)).statusCode;
  }

  Usage real() => Usage(
    store,
    config,
    client: line,
    now: () => now,
    ready: () => true,
    about: () => (language: 'en', family: false, backup: true),
  );

  Future<String> path() async => '/phones/${(await store.loadUsage())['id']}';

  test('takes a count, hides it, and lets the phone take it back', () async {
    final u = real();
    await u.load();
    await u.check();
    expect((await store.loadUsage())['sent'], '2026-12-25');
    final own = await path();
    // "owner" passes the rules by, only in the emulator.
    expect(await status(own, token: 'owner'), 200);
    expect(await status(own), 403);
    expect(await status('/phones'), 403);
    expect(await status('/families'), 403);
    final someone = Service(config, client: line, onSignIn: (_, _) async {});
    await someone.signIn();
    await expectLater(someone.list('phones'), throwsA(isA<ServiceError>()));
    await expectLater(someone.list('families'), throwsA(isA<ServiceError>()));
    await expectLater(
      someone.commit([
        Write.create('admins/${someone.uid}', {'a': 'b'}),
      ]),
      throwsA(isA<ServiceError>()),
    );
    await u.turnOff();
    expect(await status(own, token: 'owner'), 404);
  });

  test('a full list of days gets through', () async {
    await store.writeUsage({
      'ok': true,
      'shown': true,
      'id': 'a' * 32,
      'since': '2026-01-01',
      'days': [
        for (var i = 0; i < Usage.most; i++) dayKey(DateTime(2026, 1, 1 + i)),
      ].join(','),
      'errors': 999,
      'version': appVersion,
    });
    final u = real();
    await u.load();
    await u.check();
    expect((await store.loadUsage())['sent'], '2026-12-25');
  });

  test('refuses anything that is not a count', () async {
    Object write(Map<String, Object> change) => {
      'writes': [
        {
          'update': {
            'name':
                'projects/${config.project}/databases/(default)/documents'
                '/phones/${'b' * 32}',
            'fields': {
              'since': {'stringValue': '2026-12-25'},
              'days': {'stringValue': '2026-12-25'},
              'version': {'stringValue': '1.0.0'},
              'kind': {'stringValue': 'web'},
              'language': {'stringValue': 'en'},
              'family': {'booleanValue': true},
              'backup': {'booleanValue': true},
              'errors': {'integerValue': '0'},
              ...change,
            },
          },
          'updateTransforms': [
            {'fieldPath': 't', 'setToServerValue': 'REQUEST_TIME'},
          ],
        },
      ],
    };
    Future<int> send(Map<String, Object> change) =>
        status(':commit', method: 'POST', body: write(change));
    expect(await send({}), 200);
    for (final bad in <Map<String, Object>>[
      {
        'name': {'stringValue': 'Ali'},
      },
      {
        'days': {'stringValue': 'Lunch 18'},
      },
      {
        'version': {'stringValue': '<b>1</b>'},
      },
      {
        'kind': {'stringValue': 'toaster'},
      },
      {
        'errors': {'integerValue': '1000'},
      },
      {
        'family': {'stringValue': 'yes'},
      },
    ]) {
      expect(await send(bad), 403, reason: '$bad');
    }
  });
}
