import 'package:flutter_test/flutter_test.dart';
import 'package:resqlink_app/domain/models.dart';
import 'package:resqlink_app/domain/validation.dart';

void main() {
  test('입력 경계값', () {
    const g = Guardian('가', '010-0000-0000', '자녀');
    expect(Validation.phone('01000000000'), isNull);
    expect(Validation.phone('010-00000000'), isNotNull);
    for (final n in [7, 8, 64, 65]) {
      expect(Validation.password('a' * n) == null, n == 8 || n == 64);
    }
    for (final n in [-1, 0, 130, 131]) {
      expect(Validation.age('$n') == null, n == 0 || n == 130);
    }
    for (final n in [0, 1, 5, 6]) {
      expect(Validation.guardians(List.filled(n, g)) == null, n == 1 || n == 5);
    }
    expect(
      Validation.guardians([Guardian('가' * 31, g.phoneNumber, '자녀')]),
      isNotNull,
    );
    expect(
      Validation.guardians([Guardian('가', g.phoneNumber, ' ')]),
      isNotNull,
    );
    expect(Validation.field('가' * 201, '주소', 200), isNotNull);
    expect(
      EventType.parse('EMERGENCY_REPORT_SIMULATED'),
      EventType.emergencyReportSimulated,
    );
  });
  test('본인 번호는 휴대전화만', () {
    expect(Validation.mobile('010-1234-5678'), isNull);
    expect(Validation.mobile('01012345678'), isNull);
    expect(Validation.mobile('02-123-4567'), isNotNull);
  });
}
