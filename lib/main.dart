import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'data/api/api_client.dart';
import 'data/ble/blue_transport.dart';
import 'data/ble/fake_device.dart';
import 'data/session.dart';
import 'state/controllers.dart';
import 'ui/app.dart';

/// 장치 없이 앱을 돌려볼 때: flutter run --dart-define=FAKE_DEVICE=true
const _fakeDevice = bool.fromEnvironment('FAKE_DEVICE');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiClient(http.Client(), SecureSessionStore());
  final session = SessionController(api);
  await session.restore();
  runApp(ResQLinkApp(
    api: api,
    session: session,
    transport: () => _fakeDevice ? (FakeDevice()..enterSetup()) : BlueTransport(),
  ));
}
