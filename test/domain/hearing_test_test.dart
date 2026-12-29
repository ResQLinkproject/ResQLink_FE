import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:resqlink_app/domain/hearing_test.dart';

/// [minVolume]보다 작은 소리는 못 듣는 사람으로 검사를 끝까지 진행한다.
(HearingTest, int) run(int Function(int hz) minVolume, {bool alwaysYes = false}) {
  final test = HearingTest(random: Random(1));
  var plays = 0;
  while (!test.isDone) {
    test.answer(heard: alwaysYes || (!test.isSilent && test.volume >= minVolume(test.hz)));
    plays++;
  }
  return (test, plays);
}

void main() {
  test('넓게 잰 뒤 잘 들리는 쪽을 세밀하게 찾아간다', () {
    // 1300Hz가 가장 잘 들리고 멀어질수록 안 들리는 사람.
    final (t, _) = run((hz) => 10 + (hz - 1300).abs() ~/ 15);
    expect(t.thresholds.keys, containsAll([800, 1300]));
    expect(t.recommendedHz, 1300);
  });

  test('사람에 따라 2단계에서 묻는 소리가 달라진다', () {
    final low = run((hz) => hz <= 400 ? 10 : 70).$1.thresholds.keys.skip(5);
    final high = run((hz) => hz >= 2000 ? 10 : 70).$1.thresholds.keys.skip(5);
    expect(low, isNot(equals(high)));
  });

  test('노인성 난청처럼 높은 소리가 안 들리면 520Hz', () {
    expect(run((hz) => hz <= 800 ? 20 : 70).$1.recommendedHz, 520);
  });

  test('다른 주파수가 한 칸만 더 잘 들리면 520Hz를 유지한다', () {
    expect(run((hz) => hz == 1000 ? 14 : 20).$1.recommendedHz, 520);
  });

  test('전혀 못 들으면 1단계에서 끝내고 520Hz로 둔다', () {
    final (t, _) = run((_) => 999);
    expect(t.heardNothing, isTrue);
    expect(t.thresholds.length, 5);
    expect(t.recommendedHz, 520);
    expect(t.sensitivity(520), 0);
    expect(t.isReliable, isTrue);
  });

  test('소리가 없어도 들린다고 하면 믿기 어렵다고 알린다', () {
    expect(run((_) => 0, alwaysYes: true).$1.isReliable, isFalse);
  });

  test('어떤 청력이든 60번 안에 끝난다', () {
    for (var seed = 0; seed < 300; seed++) {
      final r = Random(seed);
      final ears = {for (final hz in HearingTest.candidates) hz: r.nextInt(100)};
      final (t, plays) = run((hz) => ears[hz]!);
      expect(plays, lessThanOrEqualTo(60));
      expect(HearingTest.candidates, contains(t.recommendedHz));
    }
  });
}
