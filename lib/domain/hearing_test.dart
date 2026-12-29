import 'dart:math';

/// 주파수별로 "들리는 가장 작은 소리"를 찾아 경보음 주파수를 추천하는 검사.
///
/// 1단계에서 300~3000Hz를 넓게 재고, 2단계에서 가장 잘 들린 주파수의 양옆을
/// 재면서 더 잘 들리는 쪽으로 옮겨간다. 그래서 사람마다 묻는 소리가 달라진다.
///
/// 크기는 순음 청력검사처럼 들리면 두 칸 줄이고 안 들리면 한 칸 키우며,
/// 안 들리다가 다시 들린 크기를 그 주파수의 결과로 삼는다.
class HearingTest {
  HearingTest({Random? random}) {
    final r = random ?? Random();
    _silentAt = {for (final start in [2, 9, 16]) start + r.nextInt(5)};
  }

  static const defaultHz = 520;
  static const candidates = [300, 400, 520, 650, 800, 1000, 1300, 1600, 2000, 2500, 3000];

  /// 음이 차례로 올라가면 예측하고 답하기 쉬워서 섞어 둔다.
  static const wideOrder = [520, 2000, 300, 1000, 3000];
  static const maxFineTones = 4;

  /// 들려주는 출력 크기(%). 한 칸에 약 3dB씩 커진다.
  static const levels = [10, 14, 20, 28, 40, 56, 80];
  static const _firstLevel = 4;

  /// 520Hz 경보음은 수면 중 각성 효과가 연구로 확인됐다. 다른 주파수가
  /// 이만큼(약 6dB) 확실히 더 잘 들릴 때만 바꾼다.
  static const _clearlyBetter = 2;

  /// 검사를 마친 주파수의 최소 가청 단계([levels]의 인덱스). 끝까지 못 들으면 null.
  final Map<int, int?> thresholds = {};

  late final Set<int> _silentAt;
  int _plays = 0;
  int _falseYes = 0;
  int? _hz = wideOrder.first;
  int _level = _firstLevel;
  bool _missed = false;

  bool get isDone => _hz == null;
  bool get isFineStage => thresholds.length >= wideOrder.length;

  /// 일부러 소리를 내지 않는 차례. 장치에 재생 요청을 보내지 말고 답만 받는다.
  bool get isSilent => !isDone && _silentAt.contains(_plays);

  int get hz => _hz ?? (throw StateError('검사가 이미 끝났습니다.'));
  int get volume => levels[_level];
  double get progress => isDone ? 1 : thresholds.length / (wideOrder.length + maxFineTones);

  /// 소리가 없을 때도 들린다고 답했으면 결과를 믿기 어렵다.
  bool get isReliable => _falseYes < 2;

  void answer({required bool heard}) {
    if (isDone) throw StateError('검사가 이미 끝났습니다.');
    final silent = isSilent;
    _plays++;
    if (silent) {
      if (heard) _falseYes++;
      return;
    }
    if (heard) {
      if (_missed || _level == 0) return _finishTone(_level);
      _level = max(0, _level - 2);
    } else {
      _missed = true;
      if (_level == levels.length - 1) return _finishTone(null);
      _level++;
    }
  }

  void _finishTone(int? threshold) {
    thresholds[hz] = threshold;
    _level = _firstLevel;
    _missed = false;
    _hz = _nextHz();
  }

  int? _nextHz() {
    if (!isFineStage) return wideOrder[thresholds.length];
    if (thresholds.length >= wideOrder.length + maxFineTones || heardNothing) return null;
    final i = candidates.indexOf(_bestHz);
    for (final n in [i - 1, i + 1]) {
      if (n >= 0 && n < candidates.length && !thresholds.containsKey(candidates[n])) return candidates[n];
    }
    return null;
  }

  int _score(int hz) => thresholds[hz] ?? levels.length;

  int get _bestHz => thresholds.keys.reduce((best, hz) {
    if (_score(hz) != _score(best)) return _score(hz) < _score(best) ? hz : best;
    return (hz - defaultHz).abs() < (best - defaultHz).abs() ? hz : best;
  });

  bool get heardNothing => thresholds.isNotEmpty && thresholds.values.every((t) => t == null);

  int get recommendedHz {
    if (!isDone) throw StateError('검사가 아직 끝나지 않았습니다.');
    final best = _bestHz;
    return _score(defaultHz) - _score(best) >= _clearlyBetter ? best : defaultHz;
  }

  /// 0(안 들림)~1(가장 작은 소리도 들림). 결과 그래프용.
  double sensitivity(int hz) => (levels.length - _score(hz)) / levels.length;
}
