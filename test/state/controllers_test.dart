import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:resqlink_app/data/api/api_client.dart';
import 'package:resqlink_app/data/ble/ble_client.dart';
import 'package:resqlink_app/data/ble/fake_device.dart';
import 'package:resqlink_app/data/session.dart';
import 'package:resqlink_app/domain/models.dart';
import 'package:resqlink_app/state/controllers.dart';

void main() {
  const guardian = Guardian('가', '010-0000-0000', '자녀');
  const device = {
    'deviceId': FakeDevice.id,
    'name': '방',
    'connected': false,
    'lastSeenAt': null,
  };
  final calls = <http.Request>[];
  late ApiClient api;
  setUp(() {
    calls.clear();
    api = ApiClient(
      MockClient((r) async {
        calls.add(r);
        final data = switch ('${r.method} ${r.url.path}') {
          'GET /api/users/u' => {
            'userId': 'u',
            'name': '가',
            'phoneNumber': guardian.phoneNumber,
            'age': 70,
            'address': '집',
            'guardians': [guardian],
          },
          'POST /api/devices' => device,
          'GET /api/devices' => [device],
          'GET /api/devices/RQ-0001/event' =>
            r.url.queryParameters.containsKey('before')
                ? []
                : [
                    {
                      'eventId': 'e',
                      'eventType': 'NEW',
                      'occurredAt': '2026-01-01T09:00:00+09:00',
                    },
                  ],
          _ => null,
        };
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'success': true,
              'userId': 'u',
              'accessToken': 't',
              'data': data,
            }),
          ),
          r.url.path == '/api/users' ? 201 : 200,
        );
      }),
      MemorySessionStore(),
      baseUrl: 'https://example.invalid',
    );
  });
  test('가입, 복원, 프로필 수정, 로그아웃', () async {
    final s = SessionController(api);
    final p = ProfileController(api);
    expect(
      await s.register(
        name: '가',
        age: 70,
        phoneNumber: guardian.phoneNumber,
        password: '12345678',
        address: '집',
        guardians: [guardian],
      ),
      true,
    );
    expect(jsonDecode(calls.first.body)['guardians'].first, guardian.toJson());
    expect(await s.restore(), true);
    expect(s.session?.userId, 'u');
    expect(await p.load(), true);
    expect(p.user?.guardians.single.name, '가');
    expect(await p.edit(age: 131), false);
    expect(p.error, isNotNull);
    expect(await p.edit(age: 70), true);
    expect(calls[calls.length - 2].method, 'PATCH');
    expect(jsonDecode(calls[calls.length - 2].body), {'age': 70});
    await s.logout();
    expect(s.session, isNull);
    expect(await p.load(), false);
    final pending = s.login('a', 'b');
    expect(s.loading, true);
    s.dispose();
    await pending;
  });
  test('장치 목록, 이름 변경, 이벤트 페이지, 해제', () async {
    await api.login('a', 'b');
    final d = DevicesController(api);
    expect(await d.load(), true);
    expect(d.devices.single.lastSeenAt, isNull);
    await d.link(FakeDevice.id, '방');
    expect(d.devices.single.connected, false);
    final e = EventsController(api, FakeDevice.id, limit: 1);
    expect(await e.load(), true);
    expect(e.events.single.eventType, EventType.unknown);
    await e.load(more: true);
    expect(calls.last.url.queryParameters, {'before': 'e', 'limit': '1'});
    expect(e.hasMore, false);
    await d.unlink(FakeDevice.id);
    expect(calls.last.method, 'DELETE');
    expect(d.devices, isEmpty);
  });
  test('설정 모드 진입, 무음 문항, 결과 저장 후 계정 연결', () async {
    await api.login('a', 'b');
    final fake = FakeDevice();
    final setup = SetupController(api, BleClient(fake));
    await setup.scan();
    expect(await setup.connect(setup.found.single.id), true);
    expect(await setup.registerAlarm(), false);
    fake.enterSetup();
    expect(await setup.registerAlarm(), true);
    expect(setup.info?.alarmRegistered, true);
    expect(await setup.startTest(), true);
    final t = setup.test!;
    var silent = 0;
    while (!t.isDone) {
      expect(setup.playing, true);
      if (t.isSilent) {
        silent++;
        expect(fake.preview, isNull);
      } else {
        expect(fake.preview?.frequency, t.hz);
      }
      expect(await setup.answer(true), true);
    }
    expect(silent, greaterThanOrEqualTo(2));
    expect(t.isReliable, false);
    expect(await setup.setOutput(OutputSetting(t.recommendedHz, 80)), true);
    expect(await setup.link('방'), true);
    expect(setup.linked?.deviceId, FakeDevice.id);
    await setup.disconnect();
    expect(setup.info, isNull);
    setup.dispose();
    await Future<void>.delayed(Duration.zero);
    fake.dispose();
  });
}
