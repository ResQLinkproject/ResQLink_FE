import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../domain/validation.dart';
import 'app.dart';
import 'art.dart';
import 'guardian_form.dart';
import 'widgets.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => StepPage(
    canPop: false,
    title: '잠든 사이 불이 나도\n깨워드릴게요',
    sub: '화재감지기가 울리면 침대 옆 장치가\n잘 들리는 소리로 다시 울려요.',
    actions: [
      AppButton('시작하기', onTap: () => context.push(const SignUpScreen())),
      AppButton('이미 가입했어요', soft: true, onTap: () => context.push(const LoginScreen())),
    ],
    children: const [SizedBox(height: 44), Center(child: DeviceArt(size: 250))],
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController(), _password = TextEditingController();
  String? _phoneError, _passwordError;
  bool _submitted = false;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  void _login() {
    setState(() {
      _phoneError = Validation.mobile(_phone.text);
      _passwordError = _password.text.isEmpty ? '비밀번호를 입력해 주세요.' : null;
    });
    if (_phoneError != null || _passwordError != null) return;
    _submitted = true;
    Services.of(context).session.login(_phone.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final session = Services.of(context).session;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => StepPage(
        title: '다시 만나서\n반가워요',
        error: _submitted ? session.error : null,
        actions: [AppButton('로그인', busy: session.loading, onTap: _login)],
        children: [
          AppField(label: '휴대전화 번호', controller: _phone, phone: true, autofocus: true, hint: '010-0000-0000', error: _phoneError, autofill: AutofillHints.telephoneNumber),
          AppField(label: '비밀번호', controller: _password, secret: true, maxLength: 64, error: _passwordError, autofill: AutofillHints.password, onDone: _login),
        ],
      ),
    );
  }
}

/// 한 화면에 하나씩 묻는 가입.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  static const _last = 5;
  final _name = TextEditingController(), _age = TextEditingController(), _address = TextEditingController();
  final _phone = TextEditingController(), _password = TextEditingController();
  final _guardian = GuardianInput();
  int _step = 0;
  String? _error;
  bool _submitted = false;

  @override
  void dispose() {
    for (final c in [_name, _age, _address, _phone, _password]) {
      c.dispose();
    }
    _guardian.dispose();
    super.dispose();
  }

  void _next() {
    final error = switch (_step) {
      0 => Validation.field(_name.text, '이름'),
      1 => Validation.age(_age.text),
      2 => Validation.field(_address.text, '주소', 200),
      3 => Validation.mobile(_phone.text),
      4 => Validation.password(_password.text),
      _ => null,
    };
    if (error != null) return setState(() => _error = error);
    if (_step < _last) {
      return setState(() {
        _error = null;
        _step++;
      });
    }
    final Guardian? guardian = _guardian.validate();
    if (guardian == null) return setState(() {});
    _submitted = true;
    Services.of(context).session.register(
      name: _name.text.trim(),
      age: int.parse(_age.text),
      phoneNumber: _phone.text,
      password: _password.text,
      address: _address.text.trim(),
      guardians: [guardian],
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = Services.of(context).session;
    final (title, sub, fields) = switch (_step) {
      0 => ('장치를 쓰실 분의\n이름을 알려주세요', '보호자에게 연락할 때 이 이름으로 알려요', <Widget>[
        AppField(key: const ValueKey(0), label: '이름', controller: _name, autofocus: true, error: _error, onDone: _next),
      ]),
      1 => ('나이가\n어떻게 되세요?', null, <Widget>[
        AppField(key: const ValueKey(1), label: '나이', controller: _age, number: true, maxLength: 3, autofocus: true, error: _error, onDone: _next),
      ]),
      2 => ('장치를 두는 집\n주소를 알려주세요', '불이 나면 보호자에게 문자로 보내요', <Widget>[
        AppField(key: const ValueKey(2), label: '주소', controller: _address, hint: '동, 호수까지 적어주세요', maxLength: 200, autofocus: true, error: _error, autofill: AutofillHints.fullStreetAddress, onDone: _next),
      ]),
      3 => ('휴대전화 번호를\n알려주세요', '로그인할 때 써요', <Widget>[
        AppField(key: const ValueKey(3), label: '휴대전화 번호', controller: _phone, phone: true, hint: '010-0000-0000', autofocus: true, error: _error, autofill: AutofillHints.telephoneNumber, onDone: _next),
      ]),
      4 => ('비밀번호를\n정해주세요', '8자 이상이면 돼요', <Widget>[
        AppField(key: const ValueKey(4), label: '비밀번호', controller: _password, secret: true, maxLength: 64, autofocus: true, error: _error, autofill: AutofillHints.newPassword, onDone: _next),
      ]),
      _ => ('불이 나면 누구에게\n연락할까요?', '전화와 문자를 보내요. 가입한 뒤에 더 추가할 수 있어요.', <Widget>[
        GuardianFields(key: const ValueKey(5), input: _guardian, onChanged: () => setState(() {})),
      ]),
    };
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (popped || session.loading) return;
        setState(() {
          _error = null;
          _submitted = false;
          _step--;
        });
      },
      child: ListenableBuilder(
        listenable: session,
        builder: (context, _) => StepPage(
          title: title,
          sub: sub,
          error: _submitted ? session.error : null,
          actions: [AppButton(_step == _last ? '가입하기' : '다음', busy: session.loading, onTap: _next)],
          children: fields,
        ),
      ),
    );
  }
}
