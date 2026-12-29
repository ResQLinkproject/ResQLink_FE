import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:resqlink_app/data/ble/ble_client.dart';
import 'package:resqlink_app/data/ble/fake_device.dart';
import 'package:resqlink_app/domain/models.dart';

Matcher fails(String code) =>
    throwsA(isA<BleException>().having((e) => e.code, 'code', code));
void main() {
  late FakeDevice fake;
  late BleClient ble;
  setUp(() async {
    fake = FakeDevice();
    ble = BleClient(fake);
    await fake.connect(FakeDevice.id);
  });
  tearDown(() async {
    await ble.dispose();
    fake.dispose();
  });
  test('설정 모드, 음량, 저장 실패와 복구', () async {
    expect((await ble.info()).alarmRegistered, false);
    const v = OutputSetting(300, 50);
    await expectLater(ble.setOutput(v), fails('SETUP_MODE_REQUIRED'));
    fake.enterSetup();
    await ble.setOutput(v);
    await ble.preview(const OutputSetting(3000, 10));
    expect(fake.preview?.volume, 10);
    await ble.stop();
    expect(fake.preview, isNull);
    await expectLater(
      ble.setOutput(const OutputSetting(520, 49)),
      fails('INVALID_VALUE'),
    );
    await expectLater(
      ble.preview(const OutputSetting(3001, 10)),
      fails('INVALID_VALUE'),
    );
    fake.storageError = true;
    await expectLater(
      ble.setOutput(const OutputSetting(520, 80)),
      fails('STORAGE_ERROR'),
    );
    expect((await ble.getOutput()).frequency, 300);
    fake.busy = true;
    await expectLater(ble.info(), fails('BUSY'));
  });
  test('등록 실패, 성공, 취소', () async {
    fake.enterSetup();
    fake.registrationError = 'NOT_ENOUGH_AUDIO';
    await expectLater(ble.registerAlarm(), fails('NOT_ENOUGH_AUDIO'));
    fake.registrationError = null;
    await ble.registerAlarm();
    expect((await ble.info()).alarmRegistered, true);
    final cancelled = expectLater(ble.registerAlarm(), fails('CANCELLED'));
    await ble.cancelAlarm();
    await cancelled;
  });
  test('UTF-8 분할, 잘못된 줄과 초과 줄 무시, 역순 응답', () async {
    fake.silent = true;
    final a = ble.info();
    final b = ble.getOutput();
    final line = jsonEncode({
      'id': 1,
      'type': 'device.info',
      'success': true,
      'deviceId': '가',
      'firmware': '한글',
      'alarmRegistered': false,
    });
    fake.emit([
      255,
      10,
      ...utf8.encode(
        'bad\n[]\n${' ' * 513}${line.replaceAll('한글', '오류')}\n{"id":2,"type":"output.get","success":true,"frequency":300,"volume":90}\n',
      ),
    ]);
    for (final byte in utf8.encode('$line\n')) {
      fake.emit([byte]);
    }
    expect((await b).frequency, 300);
    expect((await a).firmware, '한글');
  });
  test('모든 대기 요청 해제', () async {
    fake.silent = true;
    final both = Future.wait([
      expectLater(ble.info(), fails('DISCONNECTED')),
      expectLater(ble.getOutput(), fails('DISCONNECTED')),
    ]);
    await fake.disconnect();
    await both;
  });
  testWidgets('응답과 등록 제한 시간', (tester) async {
    // setUp에서 만든 객체는 가짜 시계 밖에 있어서 여기서 새로 만든다.
    final fake = FakeDevice();
    final ble = BleClient(fake);
    await fake.connect(FakeDevice.id);
    fake.silent = true;
    final first = expectLater(ble.info(), fails('TIMEOUT'));
    await tester.pump(const Duration(seconds: 5));
    await first;
    final next = expectLater(ble.registerAlarm(), fails('TIMEOUT'));
    fake.emit(utf8.encode('{"id":2,"type":"alarm.register","success":true}\n'));
    await tester.pump();
    fake.silent = false;
    fake.enterSetup();
    final sent = <int>[];
    fake.onWrite = sent.addAll;
    await tester.pump(const Duration(seconds: 60));
    await next;
    await tester.pump();
    expect(utf8.decode(sent), contains('alarm.cancel'));
    await tester.pump(const Duration(minutes: 5));
  });
}
