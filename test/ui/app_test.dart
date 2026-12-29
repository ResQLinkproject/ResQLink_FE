import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:resqlink_app/data/api/api_client.dart';
import 'package:resqlink_app/data/ble/fake_device.dart';
import 'package:resqlink_app/data/session.dart';
import 'package:resqlink_app/state/controllers.dart';
import 'package:resqlink_app/ui/app.dart';
import 'package:resqlink_app/ui/widgets.dart';

/// 서버 흉내.
class Backend {
  Map<String, dynamic>? user;
  final devices = <Map<String, dynamic>>[];
  bool offline = false, expired = false;

  http.Response _ok([Object? data]) => http.Response.bytes(
    utf8.encode(jsonEncode({'success': true, 'message': '', 'data': data, 'userId': 'USER-001', 'accessToken': 't'})),
    200,
  );

  Future<http.Response> handle(http.Request r) async {
    if (offline) throw http.ClientException('offline');
    if (expired) return http.Response('{"success":false,"error":{"code":"UNAUTHORIZED","message":""}}', 401);
    final body = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;
    switch ('${r.method} ${r.url.path}') {
      case 'POST /api/users':
        user = {...body, 'userId': 'USER-001'}..remove('password');
      case 'PATCH /api/users/USER-001':
        user!.addAll(body);
      case 'GET /api/users/USER-001':
        return _ok(user);
      case 'GET /api/devices':
        return _ok(devices);
      case 'POST /api/devices':
        devices.add({...body, 'connected': true, 'lastSeenAt': '2026-12-29T09:00:00+09:00'});
        return _ok(devices.last);
      case 'DELETE /api/devices/RQ-0001':
        devices.clear();
      case 'GET /api/devices/RQ-0001/event':
        return _ok([
          for (final (i, t) in ['EMERGENCY_REPORT_SIMULATED', 'GUARDIAN_NOTIFIED', 'NO_RESPONSE', 'ALARM_DETECTED', 'LOW_BATTERY'].indexed)
            {'eventId': 'EVENT-00${9 - i}', 'eventType': t, 'occurredAt': i < 4 ? '2026-12-22T00:52:00Z' : '2026-12-20T05:10:00Z'},
        ]);
    }
    return _ok();
  }
}

void main() {
  late Backend backend;
  late FakeDevice fake;

  setUpAll(() async {
    Future<void> font(String family, List<String> paths) async {
      final loader = FontLoader(family);
      for (final p in paths) {
        loader.addFont(File(p).readAsBytes().then(ByteData.sublistView));
      }
      await loader.load();
    }

    await font('Pretendard', [for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Pretendard-$w.otf']);
    await font('MaterialIcons', ['${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/materialicons-regular.otf']);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ApiClient> launch(WidgetTester tester, {bool loggedIn = false, double textScale = 1, Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 34, bottom: 14);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    backend = Backend();
    fake = FakeDevice();
    if (loggedIn) {
      backend.user = {
        'userId': 'USER-001', 'name': '홍길동', 'age': 75, 'phoneNumber': '010-0000-0000', 'address': '대전 유성구 OO로 10, 101동 1001호',
        'guardians': [
          {'name': '김철수', 'phoneNumber': '010-0000-0001', 'relationship': '자녀'},
          {'name': '김영희', 'phoneNumber': '010-0000-0002', 'relationship': '자녀'},
        ],
      };
      backend.devices.add({'deviceId': 'RQ-0001', 'name': '침실', 'connected': true, 'lastSeenAt': '2026-12-29T09:00:00+09:00'});
    }
    final api = ApiClient(MockClient(backend.handle), MemorySessionStore(), baseUrl: 'https://example.invalid');
    if (loggedIn) await api.store.save(const Session('USER-001', 't'));
    final session = SessionController(api);
    await session.restore();
    await tester.pumpWidget(ResQLinkApp(api: api, session: session, transport: () => fake));
    await settle(tester);
    return api;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    fake.dispose();
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).last;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await settle(tester);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    debugDisableShadows = false;
    tester.binding.rootElement!.visitChildren(_repaint);
    await tester.pump();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screens/$name.png'));
    debugDisableShadows = true;
  }

  testWidgets('가입부터 장치 설정까지', (tester) async {
    await launch(tester);
    await shot(tester, '01-첫화면');
    await tap(tester, '시작하기');
    await tap(tester, '다음');
    expect(find.text('비어 있어요. 채워주세요.'), findsOneWidget);
    for (final (i, value) in ['홍길동', '75', '대전 유성구 OO로 10, 101동 1001호', '01012345678', 'password1'].indexed) {
      await tester.enterText(find.byType(TextField), value);
      if (i == 3) await shot(tester, '02-가입');
      await tap(tester, '다음');
    }
    await tester.enterText(find.byType(TextField).at(0), '김철수');
    await tester.enterText(find.byType(TextField).at(1), '01000000001');
    await tap(tester, '가입하기');
    expect(find.text('어떤 사이인지 골라주세요.'), findsOneWidget);
    await tap(tester, '자녀');
    await shot(tester, '03-보호자');
    await tap(tester, '가입하기');
    expect(backend.user!['phoneNumber'], '010-1234-5678');

    expect(find.text('아직 연결된\n장치가 없어요'), findsOneWidget);
    await shot(tester, '04-홈-장치없음');
    await tap(tester, '장치 연결하기');
    await shot(tester, '05-장치찾기');
    await tap(tester, '연결하기');
    expect(find.bySemanticsLabel(RegExp('버튼을 3초 동안')), findsWidgets);
    expect(backend.devices, isEmpty);
    await shot(tester, '06-설정모드-꺼짐');
    fake.enterSetup();
    await tap(tester, '연결하기');
    expect(backend.devices.single['name'], '침실');
    expect(backend.devices.single['pairingCode'], FakeDevice.pairingCode);

    fake.registrationDelay = const Duration(seconds: 5);
    await tap(tester, '듣기 시작');
    await shot(tester, '07-감지기-듣는중');
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(find.text('화재감지기 소리를\n기억했어요'), findsOneWidget);
    await tap(tester, '다음');

    await shot(tester, '08-검사-안내');
    await tap(tester, '시작하기');
    for (var i = 0; find.text('소리가 들리나요?').evaluate().isNotEmpty; i++) {
      if (i == 4) await shot(tester, '09-검사');
      final p = fake.preview;
      // 높은 소리일수록 안 들리는 사람
      final heard = p != null && p.volume >= (p.frequency <= 400 ? 18 : p.frequency <= 520 ? 9 : p.frequency / 45);
      await tap(tester, heard ? '들려요' : '안 들려요');
    }
    expect(find.text('520 Hz 소리로\n깨워드릴게요'), findsOneWidget);
    await shot(tester, '10-결과');
    await tap(tester, '다음');
    await shot(tester, '11-크기');
    await tap(tester, '장치에서 들어보기');
    expect(fake.preview?.volume, 80);
    await tester.drag(find.byType(Slider), const Offset(300, 0));
    await tap(tester, '이 소리로 정하기');
    expect((fake.output.frequency, fake.output.volume), (520, 100));
    await shot(tester, '12-완료');
    await tap(tester, '확인');
    expect(find.text('장치가 연결돼 있어요'), findsOneWidget);
    await close(tester);
  });

  testWidgets('홈, 내 정보, 보호자, 기록', (tester) async {
    await launch(tester, loggedIn: true);
    await shot(tester, '13-홈');
    await tap(tester, '불이 나면 연락할 사람');
    await shot(tester, '14-연락할사람');
    await tap(tester, '김영희');
    await tap(tester, '지우기');
    await shot(tester, '15-지우기확인');
    await tap(tester, '지우기');
    expect(backend.user!['guardians'], hasLength(1));
    expect(find.text('김영희'), findsNothing);
    await tester.tap(find.byTooltip('뒤로'));
    await settle(tester);
    await tester.tap(find.byTooltip('내 정보'));
    await settle(tester);
    await shot(tester, '16-내정보');
    await tap(tester, '침실 장치');
    await tap(tester, '지난 기록');
    expect(find.text('화재 경보가 울렸어요'), findsOneWidget);
    await shot(tester, '17-기록');
    await tester.tap(find.byTooltip('뒤로'));
    await settle(tester);
    await tap(tester, '연결 끊기');
    await tap(tester, '연결 끊기');
    expect(backend.devices, isEmpty);
    await close(tester);
  });

  testWidgets('끊긴 장치와 확인 실패를 연결됨으로 보여주지 않는다', (tester) async {
    await launch(tester, loggedIn: true);
    backend.devices.single['connected'] = false;
    await tester.pump(const Duration(seconds: 30));
    await settle(tester);
    expect(find.text('장치 연결이\n끊어졌어요'), findsOneWidget);
    await shot(tester, '18-홈-끊김');
    backend.offline = true;
    await tester.pump(const Duration(seconds: 30));
    await settle(tester);
    expect(find.text('장치 상태를\n확인하지 못했어요'), findsOneWidget);
    backend
      ..offline = false
      ..devices.single['connected'] = true;
    await tap(tester, '다시 확인하기');
    expect(find.text('장치가 연결돼 있어요'), findsOneWidget);
    await close(tester);
  });

  testWidgets('로그인이 만료되면 어느 화면에 있든 첫 화면으로', (tester) async {
    await launch(tester, loggedIn: true);
    await tester.tap(find.byTooltip('내 정보'));
    await settle(tester);
    backend.expired = true;
    await tester.pump(const Duration(seconds: 30));
    await settle(tester);
    expect(find.text('이미 가입했어요'), findsOneWidget);
    await close(tester);
  });

  testWidgets('설정 중 연결이 끊기면 다시 연결하게 한다', (tester) async {
    await launch(tester, loggedIn: true);
    fake.enterSetup();
    await tap(tester, '경보음 바꾸기');
    await tap(tester, '연결하기');
    await tap(tester, '시작하기');
    await fake.disconnect();
    await settle(tester);
    expect(find.text('장치와 연결이\n끊어졌어요'), findsOneWidget);
    await tap(tester, '다시 연결하기');
    await tap(tester, '연결하기');
    expect(find.text('잘 들리는 소리를\n찾아드릴게요'), findsOneWidget);
    await close(tester);
  });

  testWidgets('작은 폰에서 글씨를 키워도 넘치지 않는다', (tester) async {
    await launch(tester, loggedIn: true, textScale: 2, size: const Size(360, 640));
    fake.enterSetup();
    await tap(tester, '불이 나면 연락할 사람');
    await tap(tester, '김철수');
    await tester.tap(find.byTooltip('뒤로'));
    await settle(tester);
    await tester.tap(find.byTooltip('뒤로'));
    await settle(tester);
    await tap(tester, '경보음 바꾸기');
    await tap(tester, '연결하기');
    await tap(tester, '시작하기');
    while (find.text('소리가 들리나요?').evaluate().isNotEmpty) {
      await tap(tester, '안 들려요');
    }
    await tap(tester, '기본 소리로 정하기');
    await tap(tester, '이 소리로 정하기');
    expect(find.text('준비가 끝났어요'), findsOneWidget);
    await close(tester);
  });

  testWidgets('내 장치가 아니면 설정하지 않는다', (tester) async {
    await launch(tester, loggedIn: true);
    backend.devices.single['deviceId'] = 'RQ-0002';
    await tester.pump(const Duration(seconds: 30));
    await settle(tester);
    await tap(tester, '경보음 바꾸기');
    await tap(tester, '연결하기');
    expect(find.bySemanticsLabel(RegExp('RQ-0002를 골라주세요')), findsOneWidget);
    expect(backend.devices, hasLength(1));
    await close(tester);
  });

  test('전화번호에 하이픈을 넣는다', () {
    expect(PhoneFormatter.format('01012345678'), '010-1234-5678');
    expect(PhoneFormatter.format('0111234567'), '011-123-4567');
    expect(PhoneFormatter.format('021234567'), '02-123-4567');
    expect(PhoneFormatter.format('0101'), '010-1');
  });
}

void _repaint(Element e) {
  e.renderObject?.markNeedsPaint();
  e.visitChildren(_repaint);
}
