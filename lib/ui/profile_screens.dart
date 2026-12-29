import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../domain/validation.dart';
import '../state/controllers.dart';
import 'app.dart';
import 'guardian_form.dart';
import 'widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.profile, required this.devices, required this.onConnect});
  final ProfileController profile;
  final DevicesController devices;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([profile, devices]),
    builder: (context, _) {
      final user = profile.user;
      return StepPage(
        title: '내 정보',
        error: user == null ? profile.error : null,
        actions: [
          if (user == null) AppButton('다시 불러오기', busy: profile.loading, onTap: profile.load),
          Center(
            child: TextButton(
              onPressed: Services.of(context).session.logout,
              style: TextButton.styleFrom(foregroundColor: AppColors.sub, minimumSize: const Size(120, 52)),
              child: const Text('로그아웃', style: TextStyle(fontFamily: 'Pretendard', fontSize: 17, fontWeight: FontWeight.w500)),
            ),
          ),
        ],
        children: [
          const SizedBox(height: 16),
          if (user != null) ...[
            MenuRow(
              icon: Icons.person_rounded,
              title: '${user.name}, ${user.age}세',
              sub: user.address,
              onTap: () => context.push(EditProfileScreen(profile: profile)),
            ),
            MenuRow(
              icon: Icons.call_rounded,
              title: '불이 나면 연락할 사람',
              sub: user.guardians.map((g) => g.name).join(', '),
              onTap: () => context.push(GuardiansScreen(profile: profile)),
            ),
          ],
          for (final d in devices.devices)
            MenuRow(
              icon: Icons.notifications_rounded,
              title: '침실 장치',
              sub: d.deviceId,
              onTap: () => context.push(DeviceScreen(device: d, devices: devices)),
            ),
          if (devices.devices.isEmpty && devices.error == null)
            MenuRow(icon: Icons.notifications_rounded, title: '장치 연결하기', sub: '침대 옆에 두는 장치', onTap: onConnect),
        ],
      );
    },
  );
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});
  final ProfileController profile;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final _user = widget.profile.user!;
  late final _name = TextEditingController(text: _user.name);
  late final _age = TextEditingController(text: '${_user.age}');
  late final _address = TextEditingController(text: _user.address);
  String? _nameError, _ageError, _addressError;
  bool _submitted = false;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _nameError = Validation.field(_name.text);
      _ageError = Validation.age(_age.text);
      _addressError = Validation.field(_address.text, 200);
    });
    if (_nameError != null || _ageError != null || _addressError != null) return;
    _submitted = true;
    final ok = await widget.profile.edit(name: _name.text.trim(), age: int.parse(_age.text), address: _address.text.trim());
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.profile,
    builder: (context, _) => StepPage(
      title: '내 정보 고치기',
      error: _submitted ? widget.profile.error : null,
      actions: [AppButton('저장하기', busy: widget.profile.loading, onTap: _save)],
      children: [
        AppField(label: '이름', controller: _name, error: _nameError),
        AppField(label: '나이', controller: _age, number: true, maxLength: 3, error: _ageError),
        AppField(label: '주소', controller: _address, maxLength: 200, error: _addressError),
      ],
    ),
  );
}

class GuardiansScreen extends StatelessWidget {
  const GuardiansScreen({super.key, required this.profile});
  final ProfileController profile;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: profile,
    builder: (context, _) {
      final guardians = profile.user!.guardians;
      return StepPage(
        title: '불이 나면\n연락할 사람',
        sub: '모두에게 동시에 전화와 문자를 보내요.\n119에는 자동으로 신고되지 않아요.',
        actions: [
          if (guardians.length < 5) AppButton('연락할 사람 추가하기', onTap: () => context.push(EditGuardianScreen(profile: profile))),
        ],
        children: [
          const SizedBox(height: 20),
          for (final (i, g) in guardians.indexed)
            MenuRow(
              icon: Icons.person_rounded,
              title: g.name,
              sub: '${g.relationship}, ${g.phoneNumber}',
              onTap: () => context.push(EditGuardianScreen(profile: profile, index: i)),
            ),
        ],
      );
    },
  );
}

class EditGuardianScreen extends StatefulWidget {
  const EditGuardianScreen({super.key, required this.profile, this.index});
  final ProfileController profile;

  /// 없으면 새로 추가한다.
  final int? index;

  @override
  State<EditGuardianScreen> createState() => _EditGuardianScreenState();
}

class _EditGuardianScreenState extends State<EditGuardianScreen> {
  late final List<Guardian> _all = widget.profile.user!.guardians;
  late final _input = GuardianInput(widget.index == null ? null : _all[widget.index!]);
  bool _submitted = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit(List<Guardian> guardians) async {
    _submitted = true;
    if (await widget.profile.edit(guardians: guardians) && mounted) Navigator.pop(context);
  }

  void _save() {
    final Guardian? g = _input.validate();
    if (g == null) return setState(() {});
    _submit(widget.index == null ? [..._all, g] : ([..._all]..[widget.index!] = g));
  }

  Future<void> _delete() async {
    final name = _all[widget.index!].name;
    final ok = await confirm(context, title: '$name님을 지울까요?', body: '불이 나도 $name님에게는 연락이 가지 않아요.', action: '지우기');
    if (ok) await _submit([..._all]..removeAt(widget.index!));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.profile,
    builder: (context, _) {
      final busy = widget.profile.loading;
      return StepPage(
        title: widget.index == null ? '누구에게\n연락할까요?' : '연락할 사람 고치기',
        error: _submitted ? widget.profile.error : null,
        actions: [
          if (widget.index != null && _all.length > 1) AppButton('지우기', soft: true, onTap: busy ? null : _delete),
          AppButton('저장하기', busy: busy, onTap: _save),
        ],
        children: [GuardianFields(input: _input, onChanged: () => setState(() {}))],
      );
    },
  );
}

class DeviceScreen extends StatelessWidget {
  const DeviceScreen({super.key, required this.device, required this.devices});
  final Device device;
  final DevicesController devices;

  Future<void> _unlink(BuildContext context) async {
    final ok = await confirm(
      context,
      title: '장치 연결을 끊을까요?',
      body: '불이 나도 보호자에게 연락이 가지 않고, 지난 기록도 볼 수 없어요.',
      action: '연결 끊기',
    );
    if (ok && await devices.unlink(device.deviceId) && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: devices,
    builder: (context, _) => StepPage(
      title: '침실 장치',
      sub: device.deviceId,
      error: devices.error,
      children: [
        const SizedBox(height: 16),
        MenuRow(icon: Icons.history_rounded, title: '지난 기록', onTap: () => context.push(HistoryScreen(deviceId: device.deviceId))),
        MenuRow(icon: Icons.link_off_rounded, title: '연결 끊기', onTap: devices.loading ? null : () => _unlink(context)),
      ],
    ),
  );
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.deviceId});
  final String deviceId;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final _c = EventsController(Services.of(context).api, widget.deviceId);

  @override
  void initState() {
    super.initState();
    _c.load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static (String, String?) _text(EventType type) => switch (type) {
    EventType.alarmDetected => ('화재 경보가 울렸어요', null),
    EventType.falseAlarmResponse => ('장치 버튼을 눌렀어요', null),
    EventType.noResponse => ('응답이 없었어요', null),
    EventType.guardianNotified => ('보호자에게 연락했어요', null),
    EventType.guardianNotifyFailed => ('보호자에게 연락하지 못했어요', null),
    EventType.guardianConfirmed => ('보호자가 연락을 확인했어요', null),
    EventType.emergencyReportSimulated => ('119 모의 신고를 남겼어요', '실제로 신고되지는 않았어요'),
    EventType.deviceError => ('장치에 이상이 있어요', null),
    EventType.communicationError => ('장치 연결이 끊겼어요', null),
    EventType.lowBattery => ('배터리가 부족해요', null),
    EventType.unknown => ('새로운 기록이 있어요', '앱을 업데이트하면 볼 수 있어요'),
  };

  static String _day(DateTime t) => '${t.year}년 ${t.month}월 ${t.day}일';
  static String _time(DateTime t) => '${t.hour < 12 ? '오전' : '오후'} ${(t.hour + 11) % 12 + 1}:${'${t.minute}'.padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _c,
    builder: (context, _) {
      final rows = <Widget>[];
      String? day;
      for (final e in _c.events) {
        final t = e.occurredAt.toLocal();
        if (_day(t) != day) {
          day = _day(t);
          rows.add(Padding(
            padding: const EdgeInsets.only(top: 28, bottom: 4),
            child: Text(day, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.sub)),
          ));
        }
        final (title, note) = _text(e.eventType);
        rows.add(MenuRow(title: title, sub: note == null ? _time(t) : '${_time(t)}, $note'));
      }
      return StepPage(
        title: '지난 기록',
        error: _c.error,
        actions: [
          if (_c.error != null)
            AppButton('다시 불러오기', busy: _c.loading, onTap: () => _c.load(more: _c.events.isNotEmpty))
          else if (_c.events.isNotEmpty && _c.hasMore)
            AppButton('더 보기', soft: true, busy: _c.loading, onTap: () => _c.load(more: true)),
        ],
        children: [
          if (_c.events.isEmpty && _c.loading)
            const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator(color: AppColors.blue)))
          else if (_c.events.isEmpty && _c.error == null)
            const Padding(padding: EdgeInsets.only(top: 10), child: Text('아직 기록이 없어요', style: bodyStyle)),
          ...rows,
        ],
      );
    },
  );
}
