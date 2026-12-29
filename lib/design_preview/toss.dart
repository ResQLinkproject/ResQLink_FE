import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/hearing_test.dart';
import 'common.dart';

const _ink = Color(0xFF191F28), _sub = Color(0xFF5B6673), _fill = Color(0xFFF2F4F6), _blue = Color(0xFF2272EB);

final cleanDesign = DesignSet(
  '전체 흐름',
  baseTheme(ColorScheme.fromSeed(seedColor: _blue, primary: _blue), Colors.white),
  const [_Connect(), _Register(), TuneFlow(), _Home()],
);

/// 캡처용: 높은 소리일수록 안 들리는 사람의 답변.
bool _sampleEar(int hz, int volume) => volume >= (hz <= 400 ? 18 : hz <= 520 ? 9 : hz / 45);

final tuneDesign = DesignSet('경보음 찾기', cleanDesign.theme, const [
  TuneFlow(),
  TuneFlow(initialStep: 1, sampleTones: 6),
  TuneFlow(initialStep: 2, sampleTones: 99),
  TuneFlow(initialStep: 3, sampleTones: 99),
]);

class _Page extends StatelessWidget {
  const _Page({required this.title, this.sub, required this.children, required this.actions});
  final String title;
  final String? sub;
  final List<Widget> children, actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 56, child: Align(alignment: Alignment.centerLeft, child: Icon(Icons.arrow_back_ios_new_rounded, size: 22, color: _ink))),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12, width: double.infinity),
                    Text(title, style: const TextStyle(fontSize: 28, height: 1.35, fontWeight: FontWeight.w700, color: _ink, letterSpacing: -.4)),
                    if (sub != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(sub!, style: const TextStyle(fontSize: 18, height: 1.45, color: _sub))),
                    ...children,
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    ),
  );
}

class _Button extends StatelessWidget {
  const _Button(this.label, {this.soft = false, this.tall = false, this.onTap});
  final String label;
  final bool soft, tall;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onTap ?? () {},
      style: FilledButton.styleFrom(
        backgroundColor: soft ? const Color(0xFFE8F1FE) : _blue,
        foregroundColor: soft ? const Color(0xFF1B5FC7) : Colors.white,
        minimumSize: Size(0, tall ? 76 : 60),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: TextStyle(fontFamily: 'Pretendard', fontSize: tall ? 22 : 19, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    ),
  );
}

class _Connect extends StatelessWidget {
  const _Connect();

  @override
  Widget build(BuildContext context) => _Page(
    title: '연결할 장치를\n골라주세요',
    sub: '장치의 버튼을 3초 누르면 여기에 나타나요',
    actions: const [_Button('연결하기')],
    children: [
      const SizedBox(height: 32),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
        decoration: BoxDecoration(color: const Color(0xFFE8F1FE), borderRadius: BorderRadius.circular(20)),
        child: const Row(
          children: [
            DeviceArt(size: 72, light: _blue),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ResQLink 0001', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: _ink)),
                  SizedBox(height: 3),
                  Text('바로 옆에 있어요', style: TextStyle(fontSize: 17, color: _sub)),
                ],
              ),
            ),
            Icon(Icons.check_circle_rounded, color: _blue, size: 30),
          ],
        ),
      ),
      const SizedBox(height: 24),
      const Row(
        children: [
          SizedBox.square(dimension: 20, child: CircularProgressIndicator(value: .7, strokeWidth: 3, color: _blue)),
          SizedBox(width: 12),
          Text('다른 장치를 찾고 있어요', style: TextStyle(fontSize: 17, color: _sub)),
        ],
      ),
    ],
  );
}

class _Register extends StatelessWidget {
  const _Register();

  @override
  Widget build(BuildContext context) => const _Page(
    title: '화재감지기의\n테스트 버튼을 눌러주세요',
    sub: '장치가 감지기 소리를 듣고 기억해요',
    actions: [_Button('취소', soft: true)],
    children: [
      SizedBox(height: 48),
      Center(child: DetectorArt(size: 300, wave: _blue)),
      SizedBox(height: 28),
      Center(child: Text('소리를 듣고 있어요', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: _blue))),
    ],
  );
}

/// 경보음 찾기: 안내, 듣기 검사, 결과, 크기 맞추기.
class TuneFlow extends StatefulWidget {
  const TuneFlow({super.key, this.sampleTones = 0, this.initialStep = 0});

  /// 캡처용 시작 상태.
  final int sampleTones, initialStep;

  @override
  State<TuneFlow> createState() => _TuneFlowState();
}

class _TuneFlowState extends State<TuneFlow> {
  late int step = widget.initialStep;
  late HearingTest test = HearingTest();
  int volume = 80;

  @override
  void initState() {
    super.initState();
    while (!test.isDone && test.thresholds.length < widget.sampleTones) {
      test.answer(heard: !test.isSilent && _sampleEar(test.hz, test.volume));
    }
  }

  void _restart() => setState(() {
    test = HearingTest();
    step = 1;
  });

  void _answer(bool heard) => setState(() {
    test.answer(heard: heard);
    if (test.isDone) step = 2;
  });

  @override
  Widget build(BuildContext context) => switch (step) {
    0 => _intro(),
    1 => _listen(),
    2 => _result(),
    _ => _volume(context),
  };

  Widget _intro() => _Page(
    title: '잘 들리는 소리를\n찾아드릴게요',
    sub: '장치에서 나는 소리를 듣고\n들리는지만 알려주세요. 3분쯤 걸려요.',
    actions: [_Button('시작하기', onTap: _restart)],
    children: [
      const SizedBox(height: 28),
      const Center(child: DeviceArt(size: 200, light: _blue)),
      const SizedBox(height: 32),
      for (final (icon, text) in const [
        (Icons.bed_rounded, '평소 자는 자리에 누워주세요'),
        (Icons.hearing_disabled_rounded, '보청기를 쓰면 빼고 해주세요'),
        (Icons.tv_off_rounded, 'TV를 끄고 조용히 해주세요'),
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 27, color: const Color(0xFF6B7684)),
              const SizedBox(width: 14),
              Expanded(child: Text(text, style: const TextStyle(fontSize: 18, color: _ink, fontWeight: FontWeight.w500))),
            ],
          ),
        ),
    ],
  );

  Widget _listen() => _Page(
    title: '소리가 들리나요?',
    sub: '아주 작게 들려도 들린 거예요',
    actions: [
      Row(
        children: [
          Expanded(child: _Button('안 들려요', soft: true, tall: true, onTap: () => _answer(false))),
          const SizedBox(width: 10),
          Expanded(child: _Button('들려요', tall: true, onTap: () => _answer(true))),
        ],
      ),
    ],
    children: [
      const SizedBox(height: 26),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(value: test.progress, minHeight: 8, color: _blue, backgroundColor: const Color(0xFFE5E8EB)),
      ),
      const SizedBox(height: 10),
      Text(
        test.isFineStage ? '잘 들리는 소리를 자세히 찾고 있어요' : '여러 높이의 소리를 들려드리고 있어요',
        style: const TextStyle(fontSize: 17, color: _sub),
      ),
      const SizedBox(height: 34),
      Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (final (d, a) in const [(290.0, .08), (244.0, .12), (200.0, .18)])
              Container(width: d, height: d, decoration: BoxDecoration(shape: BoxShape.circle, color: _blue.withValues(alpha: a))),
            const DeviceArt(size: 150, light: _blue),
          ],
        ),
      ),
      const SizedBox(height: 18),
      Center(
        child: TextButton.icon(
          onPressed: () {},
          style: TextButton.styleFrom(foregroundColor: const Color(0xFF4E5968), minimumSize: const Size(140, 52)),
          icon: const Icon(Icons.replay_rounded, size: 24),
          label: const Text('다시 듣기', style: TextStyle(fontFamily: 'Pretendard', fontSize: 18, fontWeight: FontWeight.w600)),
        ),
      ),
    ],
  );

  Widget _result() {
    final best = test.recommendedHz;
    final (title, sub) = switch (test) {
      HearingTest(heardNothing: true) => ('들리는 소리를\n찾지 못했어요', '장치를 더 가까이 두고 다시 해보세요'),
      HearingTest(isReliable: false) => ('한 번 더\n해볼까요?', '소리가 안 났을 때도 들린다고 하셨어요.\n확실히 들릴 때만 눌러주세요.'),
      _ => ('$best Hz 소리로\n깨워드릴게요', '검사한 소리 중에서 골랐어요'),
    };
    final ok = !test.heardNothing && test.isReliable;
    return _Page(
      title: title,
      sub: sub,
      actions: [
        _Button('다시 검사하기', soft: ok, onTap: _restart),
        const SizedBox(height: 10),
        _Button(ok ? '다음' : '기본 소리로 정하기', soft: !ok, onTap: () => setState(() => step = 3)),
      ],
      children: [
        const SizedBox(height: 32),
        SizedBox(height: 270, width: double.infinity, child: CustomPaint(painter: _ProfilePainter(test, ok ? best : null))),
        const SizedBox(height: 14),
        const Text('선이 높을수록 작은 소리도 잘 들려요', style: TextStyle(fontSize: 16, color: _sub)),
      ],
    );
  }

  Widget _volume(BuildContext context) => _Page(
    title: '소리 크기를\n정해주세요',
    sub: '자다가도 깰 만큼 크게 맞춰주세요',
    actions: const [_Button('장치에서 들어보기', soft: true), SizedBox(height: 10), _Button('이 소리로 정하기')],
    children: [
      const SizedBox(height: 64),
      Center(
        child: Text('$volume', style: const TextStyle(fontSize: 84, height: 1, fontWeight: FontWeight.w700, color: _ink, letterSpacing: -3)),
      ),
      const SizedBox(height: 40),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 12,
          activeTrackColor: _blue,
          inactiveTrackColor: const Color(0xFFE5E8EB),
          thumbColor: Colors.white,
          overlayShape: SliderComponentShape.noOverlay,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 18, elevation: 4),
        ),
        child: SizedBox(
          height: 52,
          child: Slider(padding: EdgeInsets.zero, value: volume.toDouble(), min: 50, max: 100, onChanged: (v) => setState(() => volume = v.round())),
        ),
      ),
      const SizedBox(height: 8),
      const Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('작게', style: TextStyle(fontSize: 17, color: _sub)),
          Text('크게', style: TextStyle(fontSize: 17, color: _sub)),
        ],
      ),
    ],
  );
}

/// 이퀄라이저처럼 주파수별 청력을 곡선으로 그린다.
class _ProfilePainter extends CustomPainter {
  _ProfilePainter(this.test, this.best);
  final HearingTest test;
  final int? best;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 46.0, bottom = 34.0, side = 18.0;
    final h = size.height - top - bottom;
    final lo = math.log(HearingTest.candidates.first), hi = math.log(HearingTest.candidates.last);
    double x(int hz) => side + (size.width - side * 2) * (math.log(hz) - lo) / (hi - lo);
    Offset at(int hz) => Offset(x(hz), top + h * (1 - test.sensitivity(hz)));
    void label(String text, Offset center, TextStyle style) {
      final p = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
      p.paint(canvas, Offset((center.dx - p.width / 2).clamp(0, size.width - p.width), center.dy - p.height / 2));
    }

    final line = Paint()
      ..color = const Color(0xFFE5E8EB)
      ..strokeWidth = 1.5;
    for (var i = 0; i <= 3; i++) {
      canvas.drawLine(Offset(0, top + h * i / 3), Offset(size.width, top + h * i / 3), line);
    }
    final points = [for (final hz in test.thresholds.keys.toList()..sort()) at(hz)];
    final curve = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i], m = (a.dx + b.dx) / 2;
      curve.cubicTo(m, a.dy, m, b.dy, b.dx, b.dy);
    }
    final area = Path.from(curve)
      ..lineTo(points.last.dx, top + h)
      ..lineTo(points.first.dx, top + h)
      ..close();
    canvas.drawPath(area, Paint()..color = _blue.withValues(alpha: .12));
    canvas.drawPath(
      curve,
      Paint()
        ..color = _blue
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4,
    );
    for (final p in points) {
      canvas.drawCircle(p, 5.5, Paint()..color = _blue);
      canvas.drawCircle(p, 3, Paint()..color = Colors.white);
    }
    if (best case final hz?) {
      final p = at(hz);
      canvas.drawCircle(p, 12, Paint()..color = _blue);
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      label('$hz Hz', p - const Offset(0, 30), const TextStyle(fontFamily: 'Pretendard', fontSize: 20, fontWeight: FontWeight.w700, color: _blue));
    }
    const axis = TextStyle(fontFamily: 'Pretendard', fontSize: 16, color: _sub);
    label('낮은 소리', Offset(0, size.height - 12), axis);
    label('높은 소리', Offset(size.width, size.height - 12), axis);
  }

  @override
  bool shouldRepaint(_ProfilePainter old) => old.test != test || old.best != best;
}

class _Home extends StatelessWidget {
  const _Home();

  Widget _row(IconData icon, String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 13),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: _fill, borderRadius: BorderRadius.circular(15)),
          child: Icon(icon, color: const Color(0xFF4E5968), size: 25),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, color: _sub)),
              const SizedBox(height: 1),
              Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: _ink)),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded, color: Color(0xFF8B95A1), size: 26),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              height: 60,
              child: Row(
                children: [
                  Expanded(child: Text('홍길동님 댁', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: _ink))),
                  Icon(Icons.person_rounded, size: 29, color: Color(0xFF6B7684)),
                ],
              ),
            ),
            const Spacer(flex: 2),
            const Center(child: DeviceArt(size: 230, light: _blue)),
            const SizedBox(height: 22),
            const Center(child: Text('장치가 연결돼 있어요', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: _ink, letterSpacing: -.4))),
            const Spacer(flex: 3),
            _row(Icons.volume_up_rounded, '경보음', '520 Hz, 크기 80'),
            _row(Icons.sensors_rounded, '화재감지기 소리', '등록됨'),
            _row(Icons.call_rounded, '불이 나면 연락할 사람', '김철수 외 1명'),
          ],
        ),
      ),
    ),
  );
}
