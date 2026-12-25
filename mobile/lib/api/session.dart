import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/user.dart';
import 'saved_responses.dart';

enum ApiErrorKind { unreachable, unauthorized, rejected }

class ApiException implements Exception {
  const ApiException(this.kind, {this.status, this.body});

  final ApiErrorKind kind;
  final int? status;
  final Object? body;

  @override
  String toString() => 'ApiException(${kind.name}, $status)';
}

enum LoginFailure { wrongCredentials, emailNotConfirmed, passwordExpired, locked, unreachable, notKeepItSimple }

class LoginException implements Exception {
  const LoginException(this.failure, {this.retryAfterSeconds = 0});

  final LoginFailure failure;
  final int retryAfterSeconds;

  @override
  String toString() => 'LoginException(${failure.name})';
}

Uri? parseServerAddress(String input) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty || uri.port > 65535) {
    return null;
  }
  return Uri(scheme: uri.scheme, host: uri.host, port: uri.hasPort ? uri.port : null);
}

final session = Session();

const _key = 'session';
const _storage = FlutterSecureStorage(
  iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
);
const _unreachable = ApiException(ApiErrorKind.unreachable);
const _unauthorized = ApiException(ApiErrorKind.unauthorized);

/// Reads one API path: [Session.get], or the saved answers.
typedef Fetch = Future<dynamic> Function(String path);

typedef _Response = ({int status, String body, Map<String, String> cookies});

class Session extends ChangeNotifier {
  Session({
    this._timeout = const Duration(seconds: 10),
    this._shortTimeout = const Duration(seconds: 4),
    SavedResponses? responses,
  }) : _responses = responses ?? SavedResponses();

  final SavedResponses _responses;

  final Duration _timeout;
  final Duration _shortTimeout;

  Uri? _server;
  User? _user;
  String? _access;
  String? _refresh;
  Future<void>? _refreshing;
  Future<void> _writes = Future.value();
  // Bumped whenever the session is replaced, so late answers from the old one are dropped.
  int _generation = 0;

  Uri? get server => _server;
  User? get user => _user;
  bool get isLoggedIn => _refresh != null && _user != null;

  Future<void> load() async {
    try {
      final stored = jsonDecode((await _storage.read(key: _key))!) as Map<String, dynamic>;
      _server = parseServerAddress(stored['server'] as String);
      final access = stored['access'] as String;
      final refresh = stored['refresh'] as String;
      final user = User.fromJson(stored['user'] as Map<String, dynamic>);
      if (_server != null) {
        _access = access;
        _refresh = refresh;
        _user = user;
      }
    } catch (_) {
      // Nothing stored, logged out, or unreadable.
    }
    notifyListeners();
  }

  Future<void> login(Uri server, String username, String password) async {
    final _Response response;
    try {
      response = await _send(
        'POST',
        server.resolve('/api/auth/login'),
        _timeout,
        json: {'username': username, 'password': password},
      );
    } on ApiException {
      throw const LoginException(LoginFailure.unreachable);
    }

    final body = _tryDecode(response.body);
    final access = response.cookies['kis_access'];
    final refresh = response.cookies['kis_refresh'];
    switch (response.status) {
      case 401:
        throw const LoginException(LoginFailure.wrongCredentials);
      case 403:
        throw LoginException(
          body is Map && body['code'] == 'email_not_confirmed'
              ? LoginFailure.emailNotConfirmed
              : LoginFailure.passwordExpired,
        );
      case 423:
        final seconds = body is Map ? body['retryAfterSeconds'] : null;
        throw LoginException(LoginFailure.locked, retryAfterSeconds: seconds is int ? seconds : 0);
      case 204 when access != null && refresh != null:
        break;
      default:
        throw const LoginException(LoginFailure.notKeepItSimple);
    }

    final User user;
    try {
      final me = await _send(
        'GET',
        server.resolve('/api/auth/me'),
        _timeout,
        headers: {'Authorization': 'Bearer $access'},
      );
      if (me.status != 200) throw _unreachable;
      user = User.fromJson(jsonDecode(me.body) as Map<String, dynamic>);
    } catch (_) {
      throw const LoginException(LoginFailure.unreachable);
    }

    final generation = _replace();
    await _save(server, access, refresh, user);
    if (generation != _generation) return;
    _server = server;
    _access = access;
    _refresh = refresh;
    _user = user;
    // Queued before any page can save an answer for this user.
    final cleared = _responses.keepOnly(_owner);
    notifyListeners();
    await cleared;
  }

  Future<void> logout() async {
    final server = _server;
    final refresh = _refresh;
    _replace();
    final saved = _save(server);
    final cleared = _responses.clear();
    notifyListeners();
    await cleared;
    try {
      await saved;
    } catch (_) {
      // The server is still told below, which revokes the stored token.
    }
    if (server == null || refresh == null) return;
    try {
      await _send(
        'POST',
        server.resolve('/api/auth/logout'),
        _shortTimeout,
        headers: {'Cookie': 'kis_refresh=$refresh'},
      );
    } catch (_) {}
  }

  Future<dynamic> get(String path) async {
    final generation = _generation;
    for (var retried = false; ; retried = true) {
      if (!isLoggedIn) throw _unauthorized;
      final access = _access;
      final response = await _send(
        'GET',
        _server!.resolve(path),
        _timeout,
        headers: {'Authorization': 'Bearer $access'},
      );
      if (generation != _generation) throw _unauthorized;

      if (response.status == 401) {
        if (retried) throw _unauthorized;
        if (access == _access) {
          await (_refreshing ??= _refreshTokens(generation).whenComplete(() {
            if (generation == _generation) _refreshing = null;
          }));
          if (generation != _generation) throw _unauthorized;
        }
        continue;
      }

      final ok = response.status >= 200 && response.status < 300;
      if (!ok) {
        throw ApiException(ApiErrorKind.rejected, status: response.status, body: _tryDecode(response.body));
      }
      if (response.body.isEmpty) return null;
      final dynamic data;
      try {
        data = jsonDecode(response.body);
      } on FormatException {
        throw _unreachable;
      }
      // Not awaited: it is queued at once, so a later logout still clears it.
      unawaited(_responses.write(_owner, _savedKey(path), response.body));
      return data;
    }
  }

  /// The last answer [get] received for [path], or null when there is none for the current user.
  Future<({dynamic data, DateTime savedAt})?> saved(String path) async {
    if (!isLoggedIn) return null;
    final generation = _generation;
    final hit = await _responses.read(_owner, _savedKey(path));
    if (hit == null || generation != _generation) return null;
    final data = _tryDecode(hit.body);
    return data == null ? null : (data: data, savedAt: hit.savedAt);
  }

  String get _owner => '${_server!.origin}|${_user!.id}';

  // The API takes only a month of the current year, so last year's answer must not stand in for this one.
  String _savedKey(String path) => Uri.parse(path).queryParameters.containsKey('month')
      ? '$path#${DateTime.now().toUtc().year}'
      : path;

  Future<void> _refreshTokens(int generation) async {
    final server = _server!;
    Future<_Response> send() =>
        _send('POST', server.resolve('/api/auth/refresh'), _shortTimeout, headers: {'Cookie': 'kis_refresh=$_refresh'});

    _Response response;
    try {
      response = await send();
    } on ApiException {
      if (generation != _generation) return;
      // The answer may be lost after the server rotated; the used token still works for a few seconds.
      response = await send();
    }
    if (generation != _generation) return;

    if (response.status == 401) {
      _replace();
      final saved = _save(server);
      notifyListeners();
      await saved;
      throw _unauthorized;
    }
    final access = response.cookies['kis_access'];
    final refresh = response.cookies['kis_refresh'];
    if (response.status != 204 || access == null || refresh == null) {
      if (response.status >= 300) {
        throw ApiException(ApiErrorKind.rejected, status: response.status, body: _tryDecode(response.body));
      }
      throw _unreachable;
    }
    // Memory first: the old token is already used up, so a failed write must not leave it in use.
    _access = access;
    _refresh = refresh;
    await _save(server, access, refresh, _user);
  }

  int _replace() {
    _access = null;
    _refresh = null;
    _user = null;
    _refreshing = null;
    return ++_generation;
  }

  // One key, so tokens and user can't be half written; writes are chained so the latest one wins.
  Future<void> _save(Uri? server, [String? access, String? refresh, User? user]) {
    final value = jsonEncode({'server': server?.toString(), 'access': access, 'refresh': refresh, 'user': user});
    return _writes = _writes.catchError((_) {}).then((_) => _storage.write(key: _key, value: value));
  }

  Object? _tryDecode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  // Throws unreachable when there is no usable answer (network error, timeout or 5xx).
  Future<_Response> _send(
    String method,
    Uri url,
    Duration timeout, {
    Map<String, String> headers = const {},
    Object? json,
  }) async {
    // shortcut: one client per request, so a forced close aborts even a pending connect; share one if handshakes get slow.
    final client = HttpClient()..userAgent = 'KeepItSimple/1.0 (iPhone)';
    Future<_Response> run() async {
      final request = await client.openUrl(method, url);
      request.followRedirects = false;
      headers.forEach(request.headers.set);
      if (json != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(json)));
      }
      final response = await request.close();
      return (
        status: response.statusCode,
        cookies: {
          for (final cookie in response.cookies)
            if (cookie.value.isNotEmpty) cookie.name: cookie.value,
        },
        body: await utf8.decodeStream(response),
      );
    }

    try {
      final response = await run().timeout(timeout);
      if (response.status >= 500) throw _unreachable;
      return response;
    } on IOException {
      throw _unreachable;
    } on TimeoutException {
      throw _unreachable;
    } on FormatException {
      throw _unreachable;
    } finally {
      client.close(force: true);
    }
  }
}
