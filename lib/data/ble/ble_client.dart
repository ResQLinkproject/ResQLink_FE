import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../../domain/models.dart';
import 'transport.dart';

class BleException implements Exception {
  final String code;
  const BleException(this.code);
  String get message => switch (code) {
    'SETUP_MODE_REQUIRED' => '장치 버튼을 3초 동안 눌러주세요.',
    'INVALID_VALUE' => '이 소리는 쓸 수 없어요.',
    'STORAGE_ERROR' => '장치에 저장하지 못했어요.',
    'BUSY' => '장치가 다른 일을 하고 있어요.',
    'NOT_ENOUGH_AUDIO' => '소리를 충분히 듣지 못했어요.',
    'TIMEOUT' => '장치가 대답하지 않아요.',
    'CANCELLED' => '등록을 취소했어요.',
    'BLUETOOTH_OFF' => '휴대폰 블루투스를 켜주세요.',
    'PERMISSION' => '휴대폰 설정에서 ResQLink의 근처 기기 권한을 허용해주세요.',
    'CONNECT_FAILED' => '연결하지 못했어요. 장치 가까이에서 다시 해주세요.',
    'DISCONNECTED' => '장치와 연결이 끊어졌어요.',
    _ => '장치가 요청을 처리하지 못했어요.',
  };
  @override
  String toString() => message;
}

typedef DeviceInfo = ({String deviceId, String firmware, bool alarmRegistered});

class BleClient {
  final BleTransport transport;
  final _lines = Lines();
  final _pending = <int, ({String type, Completer<Json> reply})>{};
  int _id = 0;
  Future<void> _writes = Future.value();
  Completer<Json>? _result;
  late final StreamSubscription<bool> _states;
  late final StreamSubscription<List<int>> _rx;
  BleClient(this.transport) {
    _states = transport.connection.listen(
      (v) {
        if (!v) _lost();
      },
      onDone: _lost,
      onError: (_) => _lost(),
    );
    _rx = transport.notifications.listen(
      (bytes) {
        for (final j in _lines.add(bytes)) {
          _receive(j);
        }
      },
      onDone: _lost,
      onError: (_) => _lost(),
    );
  }
  void _lost() {
    _lines.reset();
    for (final item in _pending.values) {
      item.reply.completeError(const BleException('DISCONNECTED'));
    }
    _pending.clear();
    _writes = Future.value();
    _finish('DISCONNECTED');
  }

  void _finish(String code) {
    final r = _result;
    if (r != null && !r.isCompleted) {
      r.complete({'success': false, 'code': code});
    }
  }

  void _receive(Json j) {
    if (j['success'] is! bool ||
        j['success'] == false && j['code'] is! String) {
      return;
    }
    final id = j['id'];
    if (!j.containsKey('id') && j['type'] == 'alarm.registered') {
      final r = _result;
      if (r != null && !r.isCompleted) r.complete(j);
      return;
    }
    if (id is! int || _pending[id]?.type != j['type']) return;
    if (j['success'] == true) {
      if (j['type'] == 'device.info' &&
          (j['deviceId'] is! String ||
              j['firmware'] is! String ||
              j['alarmRegistered'] is! bool)) {
        return;
      }
      if (j['type'] == 'pairing.get' && j['pairingCode'] is! String) return;
      if (j['type'] == 'output.get' &&
          (j['frequency'] is! int || j['volume'] is! int)) {
        return;
      }
    }
    _pending.remove(id)!.reply.complete(j);
  }

  Json _checked(Json j) {
    if (j['success'] != true) throw BleException(j['code']);
    return j;
  }

  Future<Json> _request(String type, [OutputSetting? value]) async {
    final id = ++_id;
    final bytes = utf8.encode(
      '${jsonEncode({'id': id, 'type': type, ...?value?.toJson()})}\n',
    );
    final reply = Completer<Json>();
    _pending[id] = (type: type, reply: reply);
    // 동시에 요청해도 서로 다른 줄의 패킷이 섞이지 않게 한다.
    _writes = _writes.then((_) async {
      try {
        for (var i = 0; i < bytes.length; i += 20) {
          if (!_pending.containsKey(id)) return;
          await transport
              .write(bytes.sublist(i, min(i + 20, bytes.length)))
              .timeout(const Duration(seconds: 5));
        }
      } catch (_) {
        _pending
            .remove(id)
            ?.reply
            .completeError(const BleException('WRITE_FAILED'));
      }
    });
    try {
      return _checked(
        await reply.future.timeout(
          const Duration(seconds: 5),
          onTimeout: () => throw const BleException('TIMEOUT'),
        ),
      );
    } finally {
      _pending.remove(id);
    }
  }

  Future<DeviceInfo> info() async {
    final j = await _request('device.info');
    return (
      deviceId: j['deviceId'] as String,
      firmware: j['firmware'] as String,
      alarmRegistered: j['alarmRegistered'] as bool,
    );
  }

  /// 장치 버튼을 누른 사람만 읽을 수 있는 등록 코드.
  Future<String> pairingCode() async =>
      (await _request('pairing.get'))['pairingCode'] as String;

  Future<OutputSetting> getOutput() async =>
      OutputSetting.fromJson(await _request('output.get'));
  Future<void> _output(OutputSetting v, bool preview) async {
    if (!v.valid(preview: preview)) throw const BleException('INVALID_VALUE');
    await _request(preview ? 'output.preview' : 'output.set', v);
  }

  Future<void> setOutput(OutputSetting v) => _output(v, false);
  Future<void> preview(OutputSetting v) => _output(v, true);
  Future<void> stop() async {
    await _request('output.stop');
  }

  Future<void> registerAlarm() async {
    if (_result != null) throw const BleException('BUSY');
    final result = _result = Completer<Json>();
    try {
      await _request('alarm.register');
      _checked(
        await result.future.timeout(
          const Duration(seconds: 60),
          onTimeout: () {
            // 그냥 두면 장치가 계속 듣고 있어 다음 등록이 BUSY로 거절된다.
            unawaited(_request('alarm.cancel').then((_) {}, onError: (_) {}));
            throw const BleException('TIMEOUT');
          },
        ),
      );
    } finally {
      _result = null;
    }
  }

  Future<void> cancelAlarm() async {
    await _request('alarm.cancel');
    _finish('CANCELLED');
  }

  Future<void> dispose() async {
    _lost();
    await _states.cancel();
    await _rx.cancel();
    await transport.disconnect();
  }
}
