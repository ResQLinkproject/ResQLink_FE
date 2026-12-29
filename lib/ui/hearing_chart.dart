import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/hearing_test.dart';
import 'widgets.dart';

/// 이퀄라이저처럼 주파수별 청력을 곡선으로 그린다.
class HearingChart extends CustomPainter {
  HearingChart(this.test, this.best);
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
    canvas.drawPath(area, Paint()..color = AppColors.blue.withValues(alpha: .12));
    canvas.drawPath(
      curve,
      Paint()
        ..color = AppColors.blue
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4,
    );
    for (final p in points) {
      canvas.drawCircle(p, 5.5, Paint()..color = AppColors.blue);
      canvas.drawCircle(p, 3, Paint()..color = Colors.white);
    }
    if (best case final hz?) {
      final p = at(hz);
      canvas.drawCircle(p, 12, Paint()..color = AppColors.blue);
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      label('$hz Hz', p - const Offset(0, 30), const TextStyle(fontFamily: 'Pretendard', fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.blue));
    }
    const axis = TextStyle(fontFamily: 'Pretendard', fontSize: 16, color: AppColors.sub);
    label('낮은 소리', Offset(0, size.height - 12), axis);
    label('높은 소리', Offset(size.width, size.height - 12), axis);
  }

  @override
  bool shouldRepaint(HearingChart old) => old.test != test || old.best != best;
}
