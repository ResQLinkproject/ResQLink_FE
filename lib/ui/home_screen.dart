import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../state/controllers.dart';
import 'app.dart';
import 'art.dart';
import 'profile_screens.dart';
import 'setup_flow.dart';
import 'widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final _api = Services.of(context).api;
  late final _profile = ProfileController(_api), _devices = DevicesController(_api);
  bool _loaded = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  Future<void> _refresh() async {
    await Future.wait([_devices.load(), if (_profile.user == null) _profile.load()]);
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _profile.dispose();
    _devices.dispose();
    super.dispose();
  }

  Future<void> _setup(SetupGoal goal) async {
    await context.push(SetupFlow(goal: goal, known: _devices.devices));
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_profile, _devices]),
    builder: (context, _) {
      final user = _profile.user;
      final devices = _devices.devices;
      final failed = _devices.error != null;
      final empty = devices.isEmpty && !failed;
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 12, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        user == null ? '' : '${user.name}님 댁',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.ink),
                      ),
                    ),
                    IconButton(
                      tooltip: '내 정보',
                      iconSize: 29,
                      constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
                      onPressed: () => context.push(ProfileScreen(profile: _profile, devices: _devices, onAddDevice: () => _setup(SetupGoal.all))),
                      icon: const Icon(Icons.person_rounded, color: AppColors.icon),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: !_loaded
                    ? const Center(child: CircularProgressIndicator(color: AppColors.blue, semanticsLabel: '불러오는 중'))
                    : RefreshIndicator(
                        color: AppColors.blue,
                        onRefresh: _refresh,
                        child: LayoutBuilder(
                          builder: (context, box) => SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minHeight: box.maxHeight - 16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const SizedBox(height: 8),
                                  _Status(devices: devices, error: _devices.error),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 24),
                                    child: Column(
                                      children: [
                                        if (failed)
                                          AppButton('다시 확인하기', soft: true, busy: _devices.loading, onTap: _refresh)
                                        else if (empty)
                                          AppButton('장치 연결하기', onTap: () => _setup(SetupGoal.all))
                                        else ...[
                                          MenuRow(icon: Icons.volume_up_rounded, title: '경보음 바꾸기', onTap: () => _setup(SetupGoal.sound)),
                                          MenuRow(icon: Icons.sensors_rounded, title: '화재감지기 소리 다시 등록하기', onTap: () => _setup(SetupGoal.detector)),
                                        ],
                                        if (!empty && user != null)
                                          MenuRow(
                                            icon: Icons.call_rounded,
                                            title: '불이 나면 연락할 사람',
                                            sub: user.guardians.length == 1
                                                ? user.guardians.first.name
                                                : '${user.guardians.first.name} 외 ${user.guardians.length - 1}명',
                                            onTap: () => context.push(GuardiansScreen(profile: _profile)),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Status extends StatelessWidget {
  const _Status({required this.devices, required this.error});
  final List<Device> devices;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final lost = devices.where((d) => !d.connected).toList();
    final ok = error == null && devices.isNotEmpty && lost.isEmpty;
    // 확인하지 못했을 때 마지막 상태를 보여주면 괜찮다고 오해할 수 있다.
    final (title, sub) = switch (null) {
      _ when error != null => ('장치 상태를\n확인하지 못했어요', error),
      _ when devices.isEmpty => ('아직 연결된\n장치가 없어요', '침대 옆에 둘 장치를 연결해 주세요'),
      _ when lost.isEmpty => (devices.length == 1 ? '장치가 연결돼 있어요' : '장치 ${devices.length}대가\n연결돼 있어요', null),
      _ when lost.first.lastSeenAt == null => ('장치 신호를\n기다리고 있어요', '장치의 전원을 확인해 주세요'),
      _ => ('${lost.first.name} 장치가\n연결되지 않았어요', '전원이 켜져 있는지 확인해 주세요'),
    };
    return Column(
      children: [
        DeviceArt(size: 230, light: ok ? AppColors.blue : const Color(0xFFB0B8C1)),
        const SizedBox(height: 22),
        Semantics(
          liveRegion: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, height: 1.35, fontWeight: FontWeight.w700, color: AppColors.ink, letterSpacing: -.4),
          ),
        ),
        if (sub != null) Padding(padding: const EdgeInsets.only(top: 8), child: WordText(sub, textAlign: TextAlign.center, style: bodyStyle)),
      ],
    );
  }
}
