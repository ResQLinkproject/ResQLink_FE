import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../domain/validation.dart';
import 'widgets.dart';

class GuardianInput {
  GuardianInput([Guardian? g])
    : name = TextEditingController(text: g?.name),
      phone = TextEditingController(text: g?.phoneNumber),
      relationship = g?.relationship;
  final TextEditingController name, phone;
  String? relationship, nameError, phoneError, relationshipError;

  Guardian? validate() {
    nameError = Validation.field(name.text, '이름');
    phoneError = Validation.phone(phone.text);
    relationshipError = relationship == null ? '어떤 사이인지 골라주세요.' : null;
    if (nameError != null || phoneError != null || relationshipError != null) return null;
    return Guardian(name.text.trim(), phone.text, relationship!);
  }

  void dispose() {
    name.dispose();
    phone.dispose();
  }
}

class GuardianFields extends StatelessWidget {
  const GuardianFields({super.key, required this.input, required this.onChanged});
  static const relationships = ['자녀', '배우자', '형제자매', '친척', '이웃', '기타'];
  final GuardianInput input;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppField(label: '이름', controller: input.name, error: input.nameError),
      AppField(label: '전화번호', controller: input.phone, phone: true, hint: '010-0000-0000', error: input.phoneError),
      ChoiceButtons(
        label: '어떤 사이인가요?',
        options: [...relationships, if (input.relationship != null && !relationships.contains(input.relationship)) input.relationship!],
        value: input.relationship,
        onChanged: (v) {
          input.relationship = v;
          input.relationshipError = null;
          onChanged();
        },
      ),
      if (input.relationshipError != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(input.relationshipError!, style: const TextStyle(fontSize: 16, color: AppColors.red)),
        ),
    ],
  );
}
