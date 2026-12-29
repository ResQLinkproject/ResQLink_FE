import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../domain/models.dart';
import '../session.dart';

class ApiException implements Exception {
  final String code, message;
  final int? status;
  const ApiException(this.code, this.message, [this.status]);
  @override
  String toString() => message;
}

class ApiClient {
  final http.Client client;
  final SessionStore store;
  final String baseUrl;
  final _session = ValueNotifier<Session?>(null);
  ValueListenable<Session?> get session => _session;
  ApiClient(
    this.client,
    this.store, {
    this.baseUrl = const String.fromEnvironment('API_BASE_URL'),
  });
  Future<void> restore() async {
    try {
      _session.value = await store.read();
    } catch (_) {
      throw const ApiException('STORAGE', '로그인 정보를 읽지 못했어요.');
    }
  }

  Future<void> logout() async {
    _session.value = null;
    try {
      await store.clear();
    } catch (_) {
      throw const ApiException('STORAGE', '로그아웃하지 못했어요.');
    }
  }

  Future<T> _call<T>(
    String method,
    String path,
    T Function(Json) parse, {
    Json? body,
    bool auth = true,
    Map<String, String>? query,
  }) async {
    final current = session.value;
    if (auth && current == null) {
      throw const ApiException('UNAUTHORIZED', '로그인해주세요.');
    }
    int? status;
    try {
      final base = Uri.tryParse(baseUrl);
      // 개발 중에는 PC에서 띄운 http 서버에도 붙을 수 있어야 한다.
      final secure =
          base?.scheme == 'https' || (kDebugMode && base?.scheme == 'http');
      if (base == null || !secure || base.host.isEmpty) {
        throw const ApiException('BASE_URL', '서버 주소 설정을 확인해주세요.');
      }
      final uri = base.replace(
        path:
            '${base.path.replaceFirst(RegExp(r'/$'), '')}/api/${path.replaceFirst('{user}', Uri.encodeComponent(current?.userId ?? ''))}',
        queryParameters: query,
      );
      final request = http.Request(method, uri)..followRedirects = false;
      if (auth) {
        request.headers['Authorization'] = 'Bearer ${current!.accessToken}';
      }
      if (body != null) {
        request.headers['Content-Type'] = 'application/json; charset=utf-8';
        request.bodyBytes = utf8.encode(jsonEncode(body));
      }
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
      status = response.statusCode;
      final j = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      if (j['success'] == false) {
        final e = j['error'] as Json;
        final String code = e['code'];
        if (auth &&
            status == 401 &&
            code == 'UNAUTHORIZED' &&
            identical(current, session.value)) {
          await logout();
        }
        final msg = e['message'];
        throw ApiException(
          code,
          msg is String && RegExp('[가-힣]').hasMatch(msg)
              ? msg
              : '요청을 처리하지 못했어요.',
          status,
        );
      }
      if (status < 200 || status >= 300 || j['success'] != true) {
        throw const FormatException();
      }
      if (auth && !identical(current, session.value)) {
        throw ApiException('SESSION_CHANGED', '로그인 정보가 바뀌었어요.', status);
      }
      return parse(j);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('TIMEOUT', '서버가 대답하지 않아요.');
    } catch (_) {
      if (status == null) {
        throw const ApiException('OFFLINE', '인터넷 연결을 확인해주세요.');
      }
      throw ApiException('INVALID_RESPONSE', '서버에 문제가 생겼어요.', status);
    }
  }

  Future<void> _authenticate(String path, Json body) async {
    final value = await _call(
      'POST',
      path,
      Session.fromJson,
      auth: false,
      body: body,
    );
    try {
      await store.save(value);
    } catch (_) {
      throw const ApiException('STORAGE', '로그인 정보를 저장하지 못했어요.');
    }
    _session.value = value;
  }

  Future<void> login(String phoneNumber, String password) => _authenticate(
    'auth/login',
    {'phoneNumber': phoneNumber, 'password': password},
  );
  Future<void> register({
    required String name,
    required int age,
    required String phoneNumber,
    required String password,
    required String address,
    required List<Guardian> guardians,
  }) => _authenticate('users', {
    'name': name,
    'age': age,
    'phoneNumber': phoneNumber,
    'password': password,
    'address': address,
    'guardians': guardians,
  });
  Future<User> profile() =>
      _call('GET', 'users/{user}', (j) => User.fromJson(j['data']));
  Future<void> edit({
    String? name,
    int? age,
    String? address,
    List<Guardian>? guardians,
  }) => _call(
    'PATCH',
    'users/{user}',
    (_) {},
    body: {
      'name': ?name,
      'age': ?age,
      'address': ?address,
      'guardians': ?guardians,
    },
  );
  Future<Device> link(String deviceId, String name, String pairingCode) => _call(
    'POST',
    'devices',
    (j) => Device.fromJson(j['data']),
    body: {'deviceId': deviceId, 'name': name, 'pairingCode': pairingCode},
  );
  Future<void> unlink(String id) =>
      _call('DELETE', 'devices/${Uri.encodeComponent(id)}', (_) {});
  Future<List<Device>> devices() => _call(
    'GET',
    'devices',
    (j) => (j['data'] as List).cast<Json>().map(Device.fromJson).toList(),
  );
  Future<List<DeviceEvent>> events(
    String id, {
    String? before,
    int limit = 50,
  }) {
    if (limit < 1 || limit > 100) {
      throw const ApiException('INVALID_REQUEST', '한 번에 100개까지 볼 수 있어요.');
    }
    return _call(
      'GET',
      'devices/${Uri.encodeComponent(id)}/event',
      (j) =>
          (j['data'] as List).cast<Json>().map(DeviceEvent.fromJson).toList(),
      query: {'before': ?before, 'limit': '$limit'},
    );
  }
}
