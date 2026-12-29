import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/api/api_client.dart';
import '../data/ble/ble_client.dart';
import '../data/ble/transport.dart';
import '../data/session.dart';
import '../domain/hearing_test.dart';
import '../domain/models.dart';
import '../domain/validation.dart';

abstract class Controller extends ChangeNotifier {
  final ApiClient api;
  Controller(this.api);
  bool loading = false, _disposed = false;
  String? error;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (loading || _disposed) return false;
    loading = true;
    error = null;
    _notify();
    try {
      await action();
      return true;
    } on ApiException catch (e) {
      error = e.message;
    } on BleException catch (e) {
      error = e.message;
    } catch (_) {
      error = '작업을 완료하지 못했습니다. 다시 시도해 주세요.';
    } finally {
      loading = false;
      _notify();
    }
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

void _validate(String? message) {
  if (message != null) throw ApiException('INVALID_REQUEST', message);
}

class SessionController extends Controller {
  SessionController(super.api) {
    api.session.addListener(_notify);
  }
  Session? get session => api.session.value;
  Future<bool> restore() => _run(api.restore);
  Future<bool> logout() => _run(api.logout);
  Future<bool> login(String phoneNumber, String password) =>
      _run(() => api.login(phoneNumber, password));
  Future<bool> register({
    required String name,
    required int age,
    required String phoneNumber,
    required String password,
    required String address,
    required List<Guardian> guardians,
  }) => _run(() {
    _validate(
      Validation.mobile(phoneNumber) ??
          Validation.password(password) ??
          Validation.age('$age') ??
          Validation.field(name, '이름') ??
          Validation.field(address, '주소', 200) ??
          Validation.guardians(guardians),
    );
    return api.register(
      name: name,
      age: age,
      phoneNumber: phoneNumber,
      password: password,
      address: address,
      guardians: guardians,
    );
  });
  @override
  void dispose() {
    api.session.removeListener(_notify);
    super.dispose();
  }
}

class ProfileController extends Controller {
  ProfileController(super.api);
  User? user;
  Future<bool> load() => _run(() async {
    user = await api.profile();
  });
  Future<bool> edit({
    String? name,
    int? age,
    String? address,
    List<Guardian>? guardians,
  }) => _run(() async {
    if (name != null) _validate(Validation.field(name, '이름'));
    if (age != null) _validate(Validation.age('$age'));
    if (address != null) _validate(Validation.field(address, '주소', 200));
    if (guardians != null) _validate(Validation.guardians(guardians));
    await api.edit(
      name: name,
      age: age,
      address: address,
      guardians: guardians,
    );
    user = await api.profile();
  });
}

class DevicesController extends Controller {
  DevicesController(super.api);
  List<Device> devices = const [];
  Future<bool> load() => _run(() async {
    devices = await api.devices();
  });
  Future<bool> link(String id, String name) => _run(() async {
    final device = await api.link(id, name);
    devices = [device, ...devices.where((d) => d.deviceId != id)];
  });
  Future<bool> unlink(String id) => _run(() async {
    await api.unlink(id);
    devices = devices.where((d) => d.deviceId != id).toList();
  });
}

class EventsController extends Controller {
  final String deviceId;
  final int limit;
  EventsController(super.api, this.deviceId, {this.limit = 50});
  List<DeviceEvent> events = const [];
  bool hasMore = true;
  Future<bool> load({bool more = false}) => _run(() async {
    if (more && !hasMore) return;
    final page = await api.events(
      deviceId,
      limit: limit,
      before: more && events.isNotEmpty ? events.last.eventId : null,
    );
    events = more ? [...events, ...page] : page;
    hasMore = page.length == limit;
  });
}

class SetupController extends Controller {
  final BleClient ble;
  late final StreamSubscription<bool> _states;
  SetupController(super.api, this.ble) {
    _states = ble.transport.connection.listen((connected) {
      if (!connected) {
        _reset();
        _notify();
      }
    });
  }
  List<Peripheral> found = const [];
  DeviceInfo? info;
  HearingTest? test;
  OutputSetting? output;
  Device? linked;
  bool playing = false;
  void _reset() {
    info = null;
    test = null;
    output = null;
    linked = null;
    playing = false;
  }

  bool scanning = false;
  String? scanError;

  /// 찾는 동안에도 이미 나온 장치에 연결할 수 있도록 loading과 따로 둔다.
  Future<bool> scan() async {
    if (scanning || _disposed) return false;
    scanning = true;
    _notify();
    try {
      found = await ble.transport.scan();
      scanError = null;
      return true;
    } on BleException catch (e) {
      scanError = e.message;
    } catch (_) {
      scanError = '장치를 찾지 못했습니다. 다시 시도해 주세요.';
    } finally {
      scanning = false;
      _notify();
    }
    return false;
  }

  Future<bool> connect(String id) => _run(() async {
    _reset();
    await ble.transport.connect(id);
    final details = await ble.info();
    output = await ble.getOutput();
    info = details;
  });
  Future<bool> disconnect() async {
    try {
      await ble.transport.disconnect();
      _reset();
      _notify();
      return true;
    } catch (_) {
      error = '연결을 해제하지 못했습니다.';
      _notify();
      return false;
    }
  }

  DeviceInfo get _device => info ?? (throw const BleException('DISCONNECTED'));
  Future<bool> registerAlarm() => _run(() async {
    final d = _device;
    await ble.registerAlarm();
    info = (deviceId: d.deviceId, firmware: d.firmware, alarmRegistered: true);
  });
  Future<bool> cancelAlarm() async {
    try {
      await ble.cancelAlarm();
      return true;
    } catch (_) {
      error = '등록을 취소하지 못했습니다.';
      _notify();
      return false;
    }
  }

  Future<void> _play() async {
    playing = false;
    final t = test;
    if (t == null || t.isDone) return;
    // 무음 문항도 같은 장치 왕복과 화면 상태를 거친다.
    if (t.isSilent) {
      await ble.stop();
    } else {
      await ble.preview(OutputSetting(t.hz, t.volume));
    }
    playing = true;
  }

  Future<bool> startTest() => _run(() async {
    test = HearingTest();
    await _play();
  });
  Future<bool> replay() => _run(_play);
  Future<bool> answer(bool heard) => _run(() async {
    if (!playing) throw const BleException('INVALID_VALUE');
    await ble.stop();
    test!.answer(heard: heard);
    await _play();
  });
  Future<bool> preview(OutputSetting value) => _run(() => ble.preview(value));
  Future<bool> setOutput(OutputSetting value) => _run(() async {
    await ble.setOutput(value);
    output = value;
  });
  Future<bool> link(String name) => _run(() async {
    linked = await api.link(_device.deviceId, name);
  });
  @override
  void dispose() {
    _states.cancel();
    unawaited(ble.dispose());
    super.dispose();
  }
}
