import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/models.dart';

class Session {
  final String userId, accessToken;
  const Session(this.userId, this.accessToken);
  Session.fromJson(Json j) : this(j['userId'], j['accessToken']);
}

abstract interface class SessionStore {
  Future<Session?> read();
  Future<void> save(Session session);
  Future<void> clear();
}

class MemorySessionStore implements SessionStore {
  Session? _value;
  @override
  Future<Session?> read() async => _value;
  @override
  Future<void> save(Session session) async {
    _value = session;
  }

  @override
  Future<void> clear() async {
    _value = null;
  }
}

class SecureSessionStore implements SessionStore {
  static const _key = 'resqlink.session';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  @override
  Future<Session?> read() async {
    final value = await _storage.read(key: _key);
    return value == null ? null : Session.fromJson(jsonDecode(value));
  }

  @override
  Future<void> save(Session session) => _storage.write(
    key: _key,
    value: jsonEncode({
      'userId': session.userId,
      'accessToken': session.accessToken,
    }),
  );
  @override
  Future<void> clear() => _storage.delete(key: _key);
}
