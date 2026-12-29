import 'package:flutter/material.dart';

import '../data/api/api_client.dart';
import '../data/ble/transport.dart';
import '../state/controllers.dart';
import 'auth_screens.dart';
import 'home_screen.dart';
import 'widgets.dart';

/// 화면들이 함께 쓰는 것.
class Services extends InheritedWidget {
  const Services({super.key, required this.api, required this.session, required this.transport, required super.child});
  final ApiClient api;
  final SessionController session;

  /// 설정 화면을 열 때마다 새로 연결한다.
  final BleTransport Function() transport;

  static Services of(BuildContext context) => context.getInheritedWidgetOfExactType<Services>()!;

  @override
  bool updateShouldNotify(Services oldWidget) => false;
}

class ResQLinkApp extends StatefulWidget {
  const ResQLinkApp({super.key, required this.api, required this.session, required this.transport});
  final ApiClient api;
  final SessionController session;
  final BleTransport Function() transport;

  @override
  State<ResQLinkApp> createState() => _ResQLinkAppState();
}

class _ResQLinkAppState extends State<ResQLinkApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late String? _userId = widget.session.session?.userId;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_sessionChanged);
  }

  void _sessionChanged() {
    final id = widget.session.session?.userId;
    if (id == _userId) return;
    // 로그인하거나 만료되면 위에 쌓인 화면을 걷어내고 첫 화면을 바꾼다.
    _navigator.currentState?.popUntil((r) => r.isFirst);
    setState(() => _userId = id);
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Services(
    api: widget.api,
    session: widget.session,
    transport: widget.transport,
    child: MaterialApp(
      title: 'ResQLink',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      navigatorKey: _navigator,
      home: _userId == null ? const WelcomeScreen() : HomeScreen(key: ValueKey(_userId)),
    ),
  );
}
