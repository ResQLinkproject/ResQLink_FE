import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:resqlink_app/data/api/api_client.dart';
import 'package:resqlink_app/data/session.dart';

ApiClient api(MockClientHandler fn) => ApiClient(
  MockClient(fn),
  MemorySessionStore(),
  baseUrl: 'https://example.invalid',
);
Matcher fails(String code, int? status) => throwsA(
  isA<ApiException>()
      .having((e) => e.code, 'code', code)
      .having((e) => e.status, 'status', status),
);
void main() {
  test('보안 저장소 모의 구현으로 세션 복원과 삭제', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final store = SecureSessionStore();
    await store.save(const Session('u', 't'));
    expect((await SecureSessionStore().read())?.accessToken, 't');
    await store.clear();
    expect(await store.read(), isNull);
  });
  test('인증 요청에서만 세션 만료', () async {
    final client = api((r) async {
      final auth = r.url.path.endsWith('/u');
      expect(r.headers['Authorization'], auth ? 'Bearer t' : null);
      final code = auth ? 'UNAUTHORIZED' : 'INVALID_CREDENTIALS';
      return http.Response('{"success":false,"error":{"code":"$code"}}', 401);
    });
    await client.store.save(const Session('u', 't'));
    await client.restore();
    await expectLater(
      client.login('x', 'y'),
      fails('INVALID_CREDENTIALS', 401),
    );
    expect(client.session.value, isNotNull);
    await expectLater(client.profile(), fails('UNAUTHORIZED', 401));
    expect(client.session.value, isNull);
    expect(await client.store.read(), isNull);
  });
  test('오프라인과 비 JSON 응답', () async {
    await expectLater(
      api((_) async => throw http.ClientException('offline')).login('x', 'y'),
      fails('OFFLINE', null),
    );
    await expectLater(
      api((_) async => http.Response('<html>', 502)).login('x', 'y'),
      fails('INVALID_RESPONSE', 502),
    );
  });
  testWidgets('10초 제한', (tester) async {
    final done = expectLater(
      api((_) => Completer<http.Response>().future).login('x', 'y'),
      fails('TIMEOUT', null),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    await done;
  });
}
