import 'dart:async';

import 'package:flutter/material.dart';

import '../data/ble/ble_client.dart';
import '../data/ble/transport.dart';
import '../domain/hearing_test.dart';
import '../domain/models.dart';
import '../state/controllers.dart';
import 'app.dart';
import 'art.dart';
import 'hearing_chart.dart';
import 'widgets.dart';

enum SetupGoal { all, sound, detector }

enum _Step { connect, name, detector, intro, listen, result, volume, done }

/// 장치 연결부터 경보음 맞추기까지. 연결을 유지해야 해서 한 화면 안에서 단계를 바꾼다.
class SetupFlow extends StatefulWidget {
  const SetupFlow({super.key, required this.goal, required this.known});
  final SetupGoal goal;

  /// 이미 내 계정에 있는 장치.
  final List<Device> known;

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> {
  static const _places = ['침실', '거실', '작은방', '기타'];
  late final SetupController _c = SetupController(Services.of(context).api, BleClient(Services.of(context).transport()));
  _Step _step = _Step.connect;
  Timer? _rescan;
  String? _picked;
  String _place = _places.first;
  bool _registered = false;
  int _plays = 0, _hz = HearingTest.defaultHz, _volume = 80;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _rescan?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    _rescan?.cancel();
    final ok = await _c.scan();
    if (!mounted || _step != _Step.connect) return;
    if (ok && _c.found.length == 1) setState(() => _picked ??= _c.found.first.id);
    if (ok) _rescan = Timer(const Duration(seconds: 1), _scan);
  }

  void _go(_Step step) => setState(() {
    _c.error = null;
    _step = step;
  });

  Future<void> _connect() async {
    if (!await _c.connect(_picked!) || !mounted) return;
    _rescan?.cancel();
    _volume = (_c.output?.volume ?? 80).clamp(50, 100);
    _registered = false;
    _go(widget.known.any((d) => d.deviceId == _c.info?.deviceId) ? _afterName : _Step.name);
  }

  _Step get _afterName => widget.goal == SetupGoal.sound ? _Step.intro : _Step.detector;

  Future<void> _link() async {
    if (await _c.link(_place) && mounted) _go(_afterName);
  }

  Future<void> _register() async {
    if (await _c.registerAlarm() && mounted) setState(() => _registered = true);
  }

  Future<void> _startTest() async {
    _go(_Step.listen);
    if (await _c.startTest() && mounted) setState(() => _plays++);
  }

  Future<void> _answer(bool heard) async {
    await _c.answer(heard);
    if (!mounted) return;
    if (_c.test?.isDone ?? false) return _go(_Step.result);
    setState(() => _plays++);
  }

  Future<void> _replay() async {
    if (await _c.replay() && mounted) setState(() => _plays++);
  }

  Future<void> _save() async {
    if (await _c.setOutput(OutputSetting(_hz, _volume)) && mounted) _go(_Step.done);
  }

  void _back() {
    if (_step == _Step.volume && _c.test != null) return _go(_Step.result);
    _go(_Step.intro);
  }

  bool get _inTest => const [_Step.listen, _Step.result, _Step.volume].contains(_step);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_inTest,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && !_c.loading) _back();
    },
    child: ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final offline = _c.info == null && _step != _Step.connect && _step != _Step.done;
        if (offline) return _disconnected();
        return switch (_step) {
          _Step.connect => _connectPage(),
          _Step.name => _namePage(),
          _Step.detector => _detectorPage(),
          _Step.intro => _introPage(),
          _Step.listen => _listenPage(),
          _Step.result => _resultPage(),
          _Step.volume => _volumePage(context),
          _Step.done => _donePage(),
        };
      },
    ),
  );

  Widget _disconnected() => StepPage(
    title: '장치와 연결이\n끊어졌어요',
    sub: '휴대폰을 장치 가까이 두고 다시 연결해 주세요',
    actions: [
      AppButton('다시 연결하기', onTap: () {
        _go(_Step.connect);
        _scan();
      }),
    ],
    children: const [SizedBox(height: 40), Center(child: DeviceArt(size: 200, light: Color(0xFFB0B8C1)))],
  );

  Widget _connectPage() => StepPage(
    title: '연결할 장치를\n골라주세요',
    sub: '장치의 버튼을 3초 누르고 기다려 주세요',
    error: _c.error ?? _c.scanError,
    actions: [
      if (_c.scanError != null)
        AppButton('다시 찾기', busy: _c.scanning, onTap: _scan)
      else
        AppButton('연결하기', busy: _c.loading, onTap: _picked == null ? null : _connect),
    ],
    children: [
      const SizedBox(height: 32),
      for (final p in _c.found) _deviceTile(p),
      if (_c.scanError == null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.blue)),
              const SizedBox(width: 12),
              Expanded(child: Text(_c.found.isEmpty ? '장치를 찾고 있어요' : '다른 장치를 찾고 있어요', style: const TextStyle(fontSize: 17, color: AppColors.sub))),
            ],
          ),
        ),
    ],
  );

  Widget _deviceTile(Peripheral p) {
    final selected = p.id == _picked;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? AppColors.blueSoft : AppColors.fill,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _c.loading ? null : () => setState(() => _picked = p.id),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
              child: Row(
                children: [
                  const DeviceArt(size: 72),
                  const SizedBox(width: 14),
                  Expanded(child: Text(p.name, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.ink))),
                  Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined, color: selected ? AppColors.blue : AppColors.faint, size: 30),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _namePage() => StepPage(
    title: '장치를 어디에\n두셨나요?',
    sub: '주무시는 자리 바로 옆이 가장 좋아요',
    error: _c.error,
    actions: [AppButton('다음', busy: _c.loading, onTap: _link)],
    children: [ChoiceButtons(label: '장소', options: _places, value: _place, onChanged: (v) => setState(() => _place = v))],
  );

  Widget _detectorPage() {
    if (_registered) {
      return StepPage(
        title: '화재감지기 소리를\n기억했어요',
        sub: '이제 이 소리가 나면 장치가 울려요',
        actions: [AppButton(widget.goal == SetupGoal.all ? '다음' : '완료', onTap: () => widget.goal == SetupGoal.all ? _go(_Step.intro) : Navigator.pop(context))],
        children: const [SizedBox(height: 48), Center(child: DetectorArt(size: 300, wave: AppColors.blue))],
      );
    }
    final listening = _c.loading;
    return StepPage(
      title: listening ? '화재감지기의\n테스트 버튼을 눌러주세요' : '화재감지기 소리를\n장치에 들려줄게요',
      sub: listening ? '1분 안에 눌러주세요' : '천장에 있는 화재감지기의 테스트 버튼을 누르면 장치가 그 소리를 기억해요.',
      error: listening ? null : _c.error,
      actions: [
        if (listening)
          AppButton('취소', soft: true, onTap: _c.cancelAlarm)
        else ...[
          AppButton(_c.error == null ? '듣기 시작' : '다시 듣기', onTap: _register),
          if (widget.goal == SetupGoal.all && _c.info!.alarmRegistered) AppButton('이미 등록했어요', soft: true, onTap: () => _go(_Step.intro)),
        ],
      ],
      children: [
        const SizedBox(height: 40),
        Center(child: DetectorArt(size: 300, wave: listening ? AppColors.blue : const Color(0xFFB0B8C1))),
        if (listening) ...[
          const SizedBox(height: 24),
          const Center(child: Text('소리를 듣고 있어요', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.blue))),
        ],
      ],
    );
  }

  Widget _introPage() => StepPage(
    title: '잘 들리는 소리를\n찾아드릴게요',
    sub: '장치에서 나는 소리를 듣고\n들리는지만 알려주세요. 3분쯤 걸려요.',
    actions: [AppButton('시작하기', onTap: _startTest)],
    children: [
      const SizedBox(height: 28),
      const Center(child: DeviceArt(size: 200)),
      const SizedBox(height: 32),
      for (final (icon, text) in const [
        (Icons.bed_rounded, '평소 자는 자리에 누워주세요'),
        (Icons.hearing_disabled_rounded, '보청기를 쓰면 빼고 해주세요'),
        (Icons.tv_off_rounded, 'TV를 끄고 조용히 해주세요'),
      ])
        _Tip(icon, text),
    ],
  );

  Widget _listenPage() {
    final test = _c.test;
    final ready = _c.playing && !_c.loading;
    return StepPage(
      title: '소리가 들리나요?',
      sub: '아주 작게 들려도 들린 거예요',
      error: _c.error,
      actions: [
        Row(
          children: [
            Expanded(child: AppButton('안 들려요', soft: true, tall: true, onTap: ready ? () => _answer(false) : null)),
            const SizedBox(width: 10),
            Expanded(child: AppButton('들려요', tall: true, onTap: ready ? () => _answer(true) : null)),
          ],
        ),
      ],
      children: [
        const SizedBox(height: 26),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: test?.progress ?? 0, minHeight: 8, color: AppColors.blue, backgroundColor: AppColors.track, semanticsLabel: '검사 진행'),
        ),
        const SizedBox(height: 10),
        Text(
          test?.isFineStage ?? false ? '잘 들리는 소리를 자세히 찾고 있어요' : '여러 높이의 소리를 들려드리고 있어요',
          style: const TextStyle(fontSize: 17, color: AppColors.sub),
        ),
        const SizedBox(height: 34),
        Center(child: _SoundRings(key: ValueKey(_plays))),
        const SizedBox(height: 18),
        Center(
          child: TextButton.icon(
            onPressed: _c.loading || test == null ? null : _replay,
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF4E5968), minimumSize: const Size(140, 52)),
            icon: const Icon(Icons.replay_rounded, size: 24),
            label: const Text('다시 듣기', style: TextStyle(fontFamily: 'Pretendard', fontSize: 18, fontWeight: FontWeight.w600)),
          ),
        ),
      ],
    );
  }

  Widget _resultPage() {
    final test = _c.test!;
    final ok = !test.heardNothing && test.isReliable;
    final best = ok ? test.recommendedHz : null;
    final (title, sub) = switch (test) {
      HearingTest(heardNothing: true) => ('들리는 소리를\n찾지 못했어요', '장치를 더 가까이 두고 다시 해보세요'),
      HearingTest(isReliable: false) => ('한 번 더\n해볼까요?', '소리가 안 났을 때도 들린다고 하셨어요.\n확실히 들릴 때만 눌러주세요.'),
      _ => ('$best Hz 소리로\n깨워드릴게요', '검사한 소리 중에서 골랐어요'),
    };
    return StepPage(
      title: title,
      sub: sub,
      actions: [
        AppButton('다시 검사하기', soft: ok, onTap: _startTest),
        AppButton(ok ? '다음' : '기본 소리로 정하기', soft: !ok, onTap: () {
          _hz = best ?? HearingTest.defaultHz;
          _go(_Step.volume);
        }),
      ],
      children: [
        const SizedBox(height: 32),
        SizedBox(height: 270, width: double.infinity, child: CustomPaint(painter: HearingChart(test, best))),
        const SizedBox(height: 14),
        const Text('선이 높을수록 작은 소리도 잘 들려요', style: TextStyle(fontSize: 16, color: AppColors.sub)),
      ],
    );
  }

  Widget _volumePage(BuildContext context) => StepPage(
    title: '소리 크기를\n정해주세요',
    sub: '자다가도 깰 만큼 크게 맞춰주세요',
    error: _c.error,
    actions: [
      AppButton('장치에서 들어보기', soft: true, onTap: _c.loading ? null : () => _c.preview(OutputSetting(_hz, _volume))),
      AppButton('이 소리로 정하기', onTap: _c.loading ? null : _save),
    ],
    children: [
      const SizedBox(height: 64),
      Center(
        child: ExcludeSemantics(
          child: Text('$_volume', style: const TextStyle(fontSize: 84, height: 1, fontWeight: FontWeight.w700, color: AppColors.ink, letterSpacing: -3)),
        ),
      ),
      const SizedBox(height: 40),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 12,
          activeTrackColor: AppColors.blue,
          inactiveTrackColor: AppColors.track,
          thumbColor: Colors.white,
          overlayShape: SliderComponentShape.noOverlay,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 18, elevation: 4),
        ),
        child: SizedBox(
          height: 52,
          child: Slider(
            padding: EdgeInsets.zero,
            value: _volume.toDouble(),
            min: 50,
            max: 100,
            semanticFormatterCallback: (v) => '소리 크기 ${v.round()}',
            onChanged: (v) => setState(() => _volume = v.round()),
          ),
        ),
      ),
      const SizedBox(height: 8),
      const Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('작게', style: TextStyle(fontSize: 17, color: AppColors.sub)),
          Text('크게', style: TextStyle(fontSize: 17, color: AppColors.sub)),
        ],
      ),
    ],
  );

  Widget _donePage() => StepPage(
    canPop: false,
    title: '준비가 끝났어요',
    sub: '장치가 울리면 이렇게 해주세요',
    actions: [AppButton('확인', onTap: () => Navigator.pop(context))],
    children: const [
      SizedBox(height: 28),
      Center(child: DeviceArt(size: 200)),
      SizedBox(height: 32),
      _Tip(Icons.directions_run_rounded, '불이 났다면 버튼은 그냥 두고 바로 대피하세요. 보호자에게는 저절로 연락이 가요'),
      _Tip(Icons.phone_disabled_rounded, '잘못 울린 거라면 버튼을 두 번 눌러주세요. 보호자에게 연락하지 않아요'),
      _Tip(Icons.volume_off_rounded, '한 번만 누르면 소리만 꺼지고 연락은 가요'),
    ],
  );
}

class _Tip extends StatelessWidget {
  const _Tip(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 27, color: AppColors.icon),
        const SizedBox(width: 14),
        Expanded(child: WordText(text, style: const TextStyle(fontSize: 18, height: 1.45, color: AppColors.ink, fontWeight: FontWeight.w500))),
      ],
    ),
  );
}

/// 소리를 들려줄 때마다 한 번 퍼진다. 무음 차례에도 똑같이 움직여야 답을 짐작할 수 없다.
class _SoundRings extends StatelessWidget {
  const _SoundRings({super.key});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0, end: 1),
    duration: const Duration(milliseconds: 1600),
    curve: Curves.easeOutQuart,
    builder: (context, t, device) => SizedBox.square(
      dimension: 290,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (final (d, a) in const [(290.0, .08), (244.0, .12), (200.0, .18)])
            Container(
              width: 150 + (d - 150) * t,
              height: 150 + (d - 150) * t,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.blue.withValues(alpha: a)),
            ),
          device!,
        ],
      ),
    ),
    child: const DeviceArt(size: 150),
  );
}
