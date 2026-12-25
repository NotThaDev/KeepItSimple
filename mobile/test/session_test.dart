import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/api/saved_responses.dart';
import 'package:keepitsimple/api/session.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late SavedResponses responses;
  late String userId;

  late HttpServer server;
  late Uri url;
  late int refreshes;
  late int logouts;
  late String validAccess;
  // Per-test override; returns true when it answered the request itself.
  late Future<bool> Function(HttpRequest) intercept;

  Future<void> reply(HttpRequest request, int status, [Object? body, String? tokens]) async {
    final response = request.response..statusCode = status;
    if (tokens != null) {
      response.cookies.addAll([Cookie('kis_access', 'a$tokens'), Cookie('kis_refresh', 'r$tokens')]);
    }
    if (body != null) response.write(body is String ? body : jsonEncode(body));
    await response.close();
  }

  Future<void> handle(HttpRequest request) async {
    expect(request.headers.value('user-agent'), 'KeepItSimple/1.0 (iPhone)');
    if (await intercept(request)) return;
    switch (request.uri.path) {
      case '/api/auth/login':
        await reply(request, 204, null, '1');
      case '/api/auth/refresh':
        refreshes++;
        validAccess = 'a2';
        await reply(request, 204, null, '2');
      case '/api/auth/logout':
        logouts++;
        await reply(request, 204);
      default:
        if (request.headers.value('authorization') != 'Bearer $validAccess') {
          await reply(request, 401);
        } else if (request.uri.path == '/api/auth/me') {
          await reply(request, 200, {'id': userId, 'userName': 'ann', 'email': null, 'pictureVersion': null});
        } else {
          await reply(request, 200, {'ok': true});
        }
    }
  }

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    refreshes = logouts = 0;
    validAccess = 'a1';
    userId = '1';
    dir = await Directory.systemTemp.createTemp('kis');
    responses = SavedResponses(path: '${dir.path}/test.db');
    intercept = (_) async => false;
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen(handle);
    url = Uri.parse('http://127.0.0.1:${server.port}');
  });
  tearDown(() async {
    await server.close(force: true);
    // Answers are saved without waiting: let the queue finish before its folder goes away.
    await responses.clear();
    await dir.delete(recursive: true);
  });

  Session newSession() => Session(
    timeout: const Duration(seconds: 1),
    shortTimeout: const Duration(milliseconds: 500),
    responses: responses,
  );

  String owner([String id = '1']) => '${url.origin}|$id';

  Future<Session> loggedIn() async {
    final session = newSession();
    await session.login(url, 'ann', 'pw');
    return session;
  }

  Future<Session> reloaded() async {
    final session = newSession();
    await session.load();
    return session;
  }

  Matcher apiError(ApiErrorKind kind) => throwsA(isA<ApiException>().having((e) => e.kind, 'kind', kind));

  void onPath(String path, Future<void> Function(HttpRequest) answer) {
    intercept = (request) async {
      if (request.uri.path != path) return false;
      await answer(request);
      return true;
    };
  }

  test('login stores the session and load restores it', () async {
    await loggedIn();
    final session = await reloaded();
    expect(session.isLoggedIn, isTrue);
    expect(session.server, url);
    expect(session.user!.userName, 'ann');
    expect(session.user!.email, '');
    expect(await session.get('/api/data'), {'ok': true});
  });

  test('corrupt storage means logged out', () async {
    FlutterSecureStorage.setMockInitialValues({'session': '{nope'});
    expect((await reloaded()).isLoggedIn, isFalse);
  });

  final failures = <(int, Object?, LoginFailure, int)>[
    (401, null, LoginFailure.wrongCredentials, 0),
    (403, {'code': 'email_not_confirmed'}, LoginFailure.emailNotConfirmed, 0),
    (403, null, LoginFailure.passwordExpired, 0),
    (423, {'retryAfterSeconds': 30}, LoginFailure.locked, 30),
    (500, null, LoginFailure.unreachable, 0),
    (204, null, LoginFailure.notKeepItSimple, 0),
    (302, null, LoginFailure.notKeepItSimple, 0),
    (404, null, LoginFailure.notKeepItSimple, 0),
    (200, '<html>', LoginFailure.notKeepItSimple, 0),
  ];
  for (final (status, body, failure, seconds) in failures) {
    test('login $status gives ${failure.name}', () async {
      onPath('/api/auth/login', (r) => reply(r, status, body));
      await expectLater(
        loggedIn(),
        throwsA(
          isA<LoginException>()
              .having((e) => e.failure, 'failure', failure)
              .having((e) => e.retryAfterSeconds, 'seconds', seconds),
        ),
      );
    });
  }

  test('login stores nothing when /me fails', () async {
    onPath('/api/auth/me', (r) => reply(r, 500));
    await expectLater(
      loggedIn(),
      throwsA(isA<LoginException>().having((e) => e.failure, 'f', LoginFailure.unreachable)),
    );
    expect((await reloaded()).server, isNull);
  });

  test('parallel 401s cause one refresh, and the new tokens are stored', () async {
    final session = await loggedIn();
    validAccess = 'a2';
    final results = await Future.wait([for (var i = 0; i < 3; i++) session.get('/api/data')]);
    expect(results, hasLength(3));
    expect(refreshes, 1);
    expect(await const FlutterSecureStorage().read(key: 'session'), contains('"refresh":"r2"'));
  });

  test('a lost refresh answer is retried with the same token', () async {
    final session = await loggedIn();
    validAccess = 'a2';
    final cookies = <String?>[];
    intercept = (request) async {
      if (request.uri.path != '/api/auth/refresh') return false;
      cookies.add(request.headers.value('cookie'));
      if (cookies.length > 1) return false;
      (await request.response.detachSocket(writeHeaders: false)).destroy();
      return true;
    };
    expect(await session.get('/api/data'), {'ok': true});
    expect(cookies, ['kis_refresh=r1', 'kis_refresh=r1']);
  });

  test('second 401 is unauthorized and keeps tokens', () async {
    final session = await loggedIn();
    onPath('/api/data', (r) => reply(r, 401));
    await expectLater(session.get('/api/data'), apiError(ApiErrorKind.unauthorized));
    expect(session.isLoggedIn, isTrue);
  });

  test('unreachable server keeps tokens', () async {
    final session = await loggedIn();
    await server.close(force: true);
    await expectLater(session.get('/api/data'), apiError(ApiErrorKind.unreachable));
    expect((await reloaded()).isLoggedIn, isTrue);
  });

  test('no answer times out as unreachable', () async {
    final session = await loggedIn();
    onPath('/api/data', (_) async {});
    await expectLater(session.get('/api/data'), apiError(ApiErrorKind.unreachable));
  });

  test('5xx keeps tokens, also on refresh', () async {
    final session = await loggedIn();
    onPath('/api/data', (r) => reply(r, 503));
    await expectLater(session.get('/api/data'), apiError(ApiErrorKind.unreachable));
    validAccess = 'a2';
    onPath('/api/auth/refresh', (r) => reply(r, 500));
    await expectLater(session.get('/api/other'), apiError(ApiErrorKind.unreachable));
    expect((await reloaded()).isLoggedIn, isTrue);
  });

  test('refresh 401 logs out but keeps the server', () async {
    final session = await loggedIn();
    var notified = 0;
    session.addListener(() => notified++);
    validAccess = 'a2';
    onPath('/api/auth/refresh', (r) => reply(r, 401));
    await expectLater(session.get('/api/data'), apiError(ApiErrorKind.unauthorized));
    expect(session.isLoggedIn, isFalse);
    expect(session.user, isNull);
    expect(notified, 1);
    final next = await reloaded();
    expect(next.isLoggedIn, isFalse);
    expect(next.server, url);
  });

  test('logout during a refresh does not bring the session back', () async {
    final session = await loggedIn();
    validAccess = 'a2';
    final arrived = Completer<void>();
    final release = Completer<void>();
    onPath('/api/auth/refresh', (r) async {
      arrived.complete();
      await release.future;
      await reply(r, 204, null, '2');
    });
    final pending = expectLater(session.get('/api/data'), apiError(ApiErrorKind.unauthorized));
    await arrived.future;
    await session.logout();
    release.complete();
    await pending;
    expect(session.isLoggedIn, isFalse);
    expect((await reloaded()).isLoggedIn, isFalse);
  });

  test('logout tells the server, and clears tokens even when it is down', () async {
    var session = await loggedIn();
    await session.logout();
    expect(logouts, 1);
    session = await loggedIn();
    await server.close(force: true);
    await session.logout();
    expect(session.isLoggedIn, isFalse);
    final next = await reloaded();
    expect(next.isLoggedIn, isFalse);
    expect(next.server, url);
  });

  test('non-JSON 200 is unreachable, other statuses are rejected', () async {
    final session = await loggedIn();
    onPath('/api/data', (r) => reply(r, 200, '<html>'));
    await expectLater(session.get('/api/data'), apiError(ApiErrorKind.unreachable));
    onPath('/api/data', (r) => reply(r, 400, {'title': 'bad'}));
    await expectLater(
      session.get('/api/data'),
      throwsA(
        isA<ApiException>().having((e) => e.status, 'status', 400).having((e) => e.body, 'body', {'title': 'bad'}),
      ),
    );
  });

  test('get saves the answer, readable after a restart with the server down', () async {
    final before = DateTime.now().subtract(const Duration(seconds: 1));
    await (await loggedIn()).get('/api/data');
    await server.close(force: true);
    final session = await reloaded();
    final hit = (await session.saved('/api/data'))!;
    expect(hit.data, {'ok': true});
    expect(hit.savedAt.isAfter(before), isTrue);
    expect(await session.saved('/api/other'), isNull);
  });

  test('logout clears saved data, also an answer received right before', () async {
    final session = await loggedIn();
    await session.get('/api/data');
    await session.logout();
    expect(await responses.read(owner(), '/api/data'), isNull);
    expect(await session.saved('/api/data'), isNull);
  });

  test('session expiry keeps saved data for the same user', () async {
    final session = await loggedIn();
    await session.get('/api/data');
    validAccess = 'a2';
    onPath('/api/auth/refresh', (r) => reply(r, 401));
    await expectLater(session.get('/api/other'), apiError(ApiErrorKind.unauthorized));
    expect(await session.saved('/api/data'), isNull);
    validAccess = 'a1';
    await session.login(url, 'ann', 'pw');
    expect((await session.saved('/api/data'))!.data, {'ok': true});
  });

  test('login as another user removes the data of the first', () async {
    final session = await loggedIn();
    await session.get('/api/data');
    userId = '2';
    await session.login(url, 'bob', 'pw');
    expect(await responses.read(owner(), '/api/data'), isNull);
    expect(await session.saved('/api/data'), isNull);
  });

  test('a month path is saved under the current year', () async {
    final session = await loggedIn();
    await session.get('/api/data?month=1');
    final year = DateTime.now().toUtc().year;
    expect(await responses.read(owner(), '/api/data?month=1#$year'), isNotNull);
    expect(await responses.read(owner(), '/api/data?month=1'), isNull);
    expect(await session.saved('/api/data?month=1'), isNotNull);
  });

  test('parseServerAddress', () {
    expect(parseServerAddress('192.168.1.2:5000'), isNull);
    expect(parseServerAddress('nas.local'), isNull);
    expect(parseServerAddress('ftp://nas'), isNull);
    expect(parseServerAddress(''), isNull);
    expect(parseServerAddress('http://'), isNull);
    expect(parseServerAddress(' http://192.168.1.2:5000 ').toString(), 'http://192.168.1.2:5000');
    expect(parseServerAddress('https://kis.home').toString(), 'https://kis.home');
    expect(parseServerAddress('https://u:p@kis.home/app/x?q=1#f').toString(), 'https://kis.home');
    expect(parseServerAddress('http://kis.home///').toString(), 'http://kis.home');
  });
}
