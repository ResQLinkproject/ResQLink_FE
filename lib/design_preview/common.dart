import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 시안 비교용 화면 묶음. 시안이 정해지면 이 폴더는 지운다.
class DesignSet {
  const DesignSet(this.name, this.theme, this.screens);
  final String name;
  final ThemeData theme;

  /// 장치 연결, 감지기 소리 등록, 경보음 맞추기, 홈 순서.
  final List<Widget> screens;
}

ThemeData baseTheme(ColorScheme scheme, Color background) => ThemeData(
  colorScheme: scheme,
  scaffoldBackgroundColor: background,
  fontFamily: 'Pretendard',
);

/// 침대 옆 장치. 가운데 큰 버튼, 둘레에 LED 12개.
class DeviceArt extends StatelessWidget {
  const DeviceArt({
    super.key,
    required this.size,
    this.light = const Color(0xFF3182F6),
    this.body = const Color(0xFFFDFDFE),
    this.shade = const Color(0xFFD9DEE5),
    this.button = const Color(0xFFFF5A4D),
  });
  final double size;
  final Color light, body, shade, button;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _DevicePainter(light, body, shade, button),
  );
}

class _DevicePainter extends CustomPainter {
  _DevicePainter(this.light, this.body, this.shade, this.button);
  final Color light, body, shade, button;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s * .47);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(s / 2, s * .93), width: s * .7, height: s * .09),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .03),
    );
    final outer = Rect.fromCenter(center: center, width: s * .86, height: s * .86);
    Paint fill(Rect r, Color a, Color b) => Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [a, b],
      ).createShader(r);
    final shape = RRect.fromRectAndRadius(outer, Radius.circular(s * .27));
    canvas.drawRRect(shape.shift(Offset(0, s * .025)), Paint()..color = Color.lerp(shade, Colors.black, .12)!);
    canvas.drawRRect(shape, fill(outer, body, shade));
    canvas.drawCircle(center, s * .345, Paint()..color = Color.lerp(shade, Colors.black, .06)!);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final p = center + Offset(math.sin(a), -math.cos(a)) * s * .3;
      canvas.drawCircle(
        p,
        s * .04,
        Paint()
          ..color = light.withValues(alpha: .35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .02),
      );
      canvas.drawCircle(p, s * .024, Paint()..color = light);
    }
    final cap = Rect.fromCircle(center: center, radius: s * .2);
    canvas.drawCircle(center + Offset(0, s * .018), s * .2, Paint()..color = Color.lerp(button, Colors.black, .28)!);
    canvas.drawCircle(center, s * .2, fill(cap, Color.lerp(button, Colors.white, .3)!, button));
  }

  @override
  bool shouldRepaint(_DevicePainter old) => old.light != light || old.body != body;
}

/// 천장에 달린 화재감지기와 퍼지는 소리.
class DetectorArt extends StatelessWidget {
  const DetectorArt({super.key, required this.size, required this.wave, this.shade = const Color(0xFFDDE1E7)});
  final double size;
  final Color wave, shade;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _DetectorPainter(wave, shade));
}

class _DetectorPainter extends CustomPainter {
  _DetectorPainter(this.wave, this.shade);
  final Color wave, shade;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, c = size.center(Offset.zero);
    for (final (r, a) in [(.5, .10), (.4, .16), (.31, .26)]) {
      canvas.drawCircle(c, s * r, Paint()..color = wave.withValues(alpha: a));
    }
    final rect = Rect.fromCircle(center: c, radius: s * .22);
    canvas.drawCircle(c + Offset(0, s * .02), s * .22, Paint()..color = Color.lerp(shade, Colors.black, .2)!);
    canvas.drawCircle(
      c,
      s * .22,
      Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white, shade]).createShader(rect),
    );
    final vent = Paint()
      ..color = const Color(0xFF8B939E)
      ..strokeWidth = s * .014
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 16; i++) {
      final d = Offset.fromDirection(i * math.pi / 8);
      canvas.drawLine(c + d * s * .135, c + d * s * .175, vent);
    }
    canvas.drawCircle(c, s * .075, Paint()..color = Colors.white);
    canvas.drawCircle(c, s * .022, Paint()..color = const Color(0xFFFF4D3D));
  }

  @override
  bool shouldRepaint(_DetectorPainter old) => old.wave != wave;
}
