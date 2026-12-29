import 'models.dart';

class Validation {
  static String? phone(String? input) =>
      RegExp(r'^0(?:2|[0-9]{2})(?:[0-9]{7,8}|-[0-9]{3,4}-[0-9]{4})$')
          .hasMatch(input ?? '')
      ? null
      : '전화번호를 확인해 주세요.';
  static String? mobile(String? input) =>
      RegExp(r'^01[016789](?:[0-9]{7,8}|-[0-9]{3,4}-[0-9]{4})$')
          .hasMatch(input ?? '')
      ? null
      : '휴대전화 번호를 확인해 주세요.';
  static String? password(String? input) {
    final n = input?.runes.length ?? 0;
    return n >= 8 && n <= 64 ? null : '비밀번호는 8~64자로 입력해 주세요.';
  }

  static String? age(String? input) {
    final n = int.tryParse(input ?? '', radix: 10);
    return n != null && n >= 0 && n <= 130
        ? null
        : '나이는 0~130 사이의 정수로 입력해 주세요.';
  }

  static String? field(String? input, String label, [int max = 30]) =>
      input == null || input.trim().isEmpty || input.runes.length > max
      ? '$label 항목은 1~$max자로 입력해 주세요.'
      : null;
  static String? guardians(List<Guardian> list) {
    if (list.isEmpty || list.length > 5) return '보호자를 1~5명 등록해 주세요.';
    for (final g in list) {
      final error =
          field(g.name, '보호자 이름') ??
          phone(g.phoneNumber) ??
          field(g.relationship, '관계');
      if (error != null) return error;
    }
    return null;
  }
}
