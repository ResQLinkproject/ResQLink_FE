import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:resqlink_app/data/api/api_client.dart';
import 'package:resqlink_app/data/session.dart';
import 'package:resqlink_app/domain/models.dart';

/// 실제 서버와 앱 코드가 맞는지 본다. 서버를 켜고 LIVE_API=http://localhost:8091,
/// LIVE_DEVICE와 LIVE_CODE(장치 번호와 등록 코드)를 주고 실행한다.
void main() {
  final base = Platform.environment['LIVE_API'];
  test('가입부터 기록 조회까지', () async {
    final api = ApiClient(http.Client(), MemorySessionStore(), baseUrl: base!);
    final n = DateTime.now().millisecondsSinceEpoch % 100000000;
    final phone = '010${'$n'.padLeft(8, '0')}';
    final deviceId = Platform.environment['LIVE_DEVICE'] ?? 'RQ-$n';
    await api.register(name: '시험', age: 75, phoneNumber: phone, password: 'password1', address: '대전', guardians: const [Guardian('보호자', '010-0000-0001', '자녀')]);
    await api.edit(age: 76);
    final me = await api.profile();
    expect((me.age, me.guardians.single.relationship), (76, '자녀'));
    await expectLater(
      ApiClient(http.Client(), MemorySessionStore(), baseUrl: base).login(phone, 'wrong-password'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVALID_CREDENTIALS')),
    );
    await expectLater(api.link(deviceId, '침실', 'wrong'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVALID_PAIRING_CODE')));
    expect((await api.link(deviceId, '침실', Platform.environment['LIVE_CODE']!)).deviceId, deviceId);
    expect(await api.devices(), hasLength(1));
    if (Platform.environment['LIVE_DEVICE'] != null) {
      // 가짜 장치가 연결 뒤에 경보를 울린다.
      stdout.writeln('READY');
      var types = <EventType>[];
      for (var i = 0; i < 60 && !types.contains(EventType.guardianNotified); i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        types = [for (final e in await api.events(deviceId)) e.eventType];
      }
      expect(types, containsAll([EventType.alarmDetected, EventType.noResponse, EventType.guardianNotified, EventType.emergencyReportSimulated]));
      expect((await api.devices()).single.connected, isTrue);
    }
    await api.unlink(deviceId);
    expect(await api.devices(), isEmpty);
  }, skip: base == null ? 'LIVE_API가 없음' : false, timeout: const Timeout(Duration(minutes: 2)));
}
