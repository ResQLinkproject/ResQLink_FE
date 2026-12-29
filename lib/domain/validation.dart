import 'models.dart';

class Validation {
  static String? phone(String? input) =>
      RegExp(r'^0(?:2|[0-9]{2})(?:[0-9]{7,8}|-[0-9]{3,4}-[0-9]{4})$')
          .hasMatch(input ?? '')
      ? null
      : '전화번호를 확인해주세요.';
  static String? mobile(String? input) =>
      RegExp(r'^01[016789](?:[0-9]{7,8}|-[0-9]{3,4}-[0-9]{4})$')
          .hasMatch(input ?? '')
      ? null
      : '휴대전화 번호를 확인해주세요.';
  static String? password(String? input) {
    final n = input?.runes.length ?? 0;
    return n >= 8 && n <= 64 ? null : '8자 이상 64자 이하로 정해주세요.';
  }

  static String? age(String? input) {
    final n = int.tryParse(input ?? '', radix: 10);
    return n != null && n >= 0 && n <= 130
        ? null
        : '나이를 확인해주세요.';
  }

  static String? field(String? input, [int max = 30]) =>
      input == null || input.trim().isEmpty
      ? '비어 있어요. 채워주세요.'
      : (input.runes.length > max ? '$max자까지 쓸 수 있어요.' : null);
  static String? guardians(List<Guardian> list) {
    if (list.isEmpty || list.length > 5) return '보호자는 1명에서 5명까지 등록할 수 있어요.';
    for (final g in list) {
      final error =
          field(g.name) ??
          phone(g.phoneNumber) ??
          field(g.relationship);
      if (error != null) return error;
    }
    return null;
  }
}
