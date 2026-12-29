import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../../domain/models.dart';
import 'transport.dart';

class FakeDevice implements BleTransport {
  final _connection = StreamController<bool>.broadcast();
  final _notifications = StreamController<List<int>>.broadcast();
  final _lines = Lines();
  static const id = 'RQ-0001';

  /// 서버의 시험용 키(application-test.yml)로 만든 값.
  static const pairingCode = '4cfdb01293816ebb';
  bool connected = false, busy = false, alarmRegistered = false, silent = false;
  String? registrationError;
  bool storageError = false;
  int chunkSize = 7;
  OutputSetting output = const OutputSetting(520, 80);
  OutputSetting? preview;
  Timer? _registration, _sound, _mode;
  bool setupMode = false;
  void Function(List<int>)? onWrite;
  Duration registrationDelay = const Duration(milliseconds: 50);
  void enterSetup() {
    setupMode = true;
    _mode?.cancel();
    _mode = Timer(const Duration(minutes: 5), () => setupMode = false);
  }

  @override
  Stream<bool> get connection => _connection.stream;
  @override
  Stream<List<int>> get notifications => _notifications.stream;
  @override
  Future<List<Peripheral>> scan() async => [(id: id, name: id)];
  @override
  Future<void> connect(String target) async {
    if (target != id) throw StateError('device');
    connected = true;
    _connection.add(true);
  }

  @override
  Future<void> disconnect() async {
    connected = false;
    _registration?.cancel();
    _sound?.cancel();
    preview = null;
    _lines.reset();
    _connection.add(false);
  }

  void dispose() {
    _mode?.cancel();
    disconnect();
    _connection.close();
    _notifications.close();
  }

  void emit(List<int> bytes) => _notifications.add(bytes);
  void _send(Json j) {
    final bytes = utf8.encode('${jsonEncode(j)}\n');
    for (var i = 0; i < bytes.length; i += chunkSize) {
      emit(bytes.sublist(i, min(i + chunkSize, bytes.length)));
    }
  }

  @override
  Future<void> write(List<int> bytes) async {
    if (!connected || bytes.length > 20) throw StateError('write');
    onWrite?.call(bytes);
    if (!silent) {
      for (final j in _lines.add(bytes)) {
        _handle(j);
      }
    }
  }

  void _handle(Json j) {
    final type = j['type'];
    void reply([String? error, Json? data]) => _send({
      'id': j['id'],
      'type': type,
      'success': error == null,
      'code': ?error,
      ...?data,
    });
    if (busy) return reply('BUSY');
    if (type == 'device.info') {
      return reply(null, {
        'deviceId': id,
        'firmware': '1.0',
        'alarmRegistered': alarmRegistered,
      });
    }
    if (type == 'output.get') return reply(null, output.toJson());
    if (!setupMode) return reply('SETUP_MODE_REQUIRED');
    switch (type) {
      case 'pairing.get':
        return reply(null, {'pairingCode': pairingCode});
      case 'output.set':
      case 'output.preview':
        if (j['frequency'] is! int || j['volume'] is! int) {
          return reply('INVALID_VALUE');
        }
        final value = OutputSetting.fromJson(j);
        if (!value.valid(preview: type == 'output.preview')) {
          return reply('INVALID_VALUE');
        }
        if (type == 'output.set') {
          if (storageError) return reply('STORAGE_ERROR');
          output = value;
        } else {
          preview = value;
          _sound?.cancel();
          _sound = Timer(const Duration(seconds: 2), () => preview = null);
        }
      case 'output.stop':
        _sound?.cancel();
        preview = null;
      case 'alarm.register':
        if (_registration?.isActive == true) return reply('BUSY');
        _registration = Timer(registrationDelay, () {
          final code = storageError ? 'STORAGE_ERROR' : registrationError;
          if (code == null) alarmRegistered = true;
          _send({
            'type': 'alarm.registered',
            'success': code == null,
            'code': ?code,
          });
        });
      case 'alarm.cancel':
        _registration?.cancel();
      default:
        return reply('UNKNOWN_TYPE');
    }
    reply();
  }
}
