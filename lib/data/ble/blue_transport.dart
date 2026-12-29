import 'dart:async';
import 'dart:io';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'ble_client.dart';
import 'transport.dart';

class BlueTransport implements BleTransport {
  final _connection = StreamController<bool>.broadcast();
  final _notifications = StreamController<List<int>>.broadcast();
  BluetoothDevice? _device;
  BluetoothCharacteristic? _tx;
  StreamSubscription<BluetoothConnectionState>? _states;
  StreamSubscription<List<int>>? _rx;
  @override
  Stream<bool> get connection => _connection.stream;
  @override
  Stream<List<int>> get notifications => _notifications.stream;
  @override
  Future<List<Peripheral>> scan() async {
    final state = await FlutterBluePlus.adapterState
        .firstWhere((s) => s != BluetoothAdapterState.unknown)
        .timeout(
          const Duration(seconds: 3),
          onTimeout: () => BluetoothAdapterState.unknown,
        );
    if (state == BluetoothAdapterState.unauthorized) {
      throw const BleException('PERMISSION');
    }
    if (state != BluetoothAdapterState.on) {
      if (!Platform.isAndroid) throw const BleException('BLUETOOTH_OFF');
      try {
        await FlutterBluePlus.turnOn();
      } catch (_) {
        throw const BleException('BLUETOOTH_OFF');
      }
    }
    final results = <String, Peripheral>{};
    final sub = FlutterBluePlus.onScanResults.listen((batch) {
      for (final item in batch) {
        final name = item.advertisementData.advName;
        final id = item.device.remoteId.str;
        if (name.startsWith('RQ') && name.length <= 8) {
          results[id] = (id: id, name: name);
        }
      }
    });
    try {
      try {
        await FlutterBluePlus.startScan(timeout: const Duration(seconds: 3));
      } catch (_) {
        throw const BleException('PERMISSION');
      }
      await FlutterBluePlus.isScanning.where((v) => !v).first;
      return results.values.toList();
    } finally {
      await sub.cancel();
    }
  }

  @override
  Future<void> connect(String id) async {
    await FlutterBluePlus.stopScan();
    if (_device != null) await disconnect();
    final device = _device = BluetoothDevice.fromId(id);
    try {
      await device.connect(license: License.nonprofit);
      _states = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          _tx = null;
          _connection.add(false);
        }
      });
      final service = (await device.discoverServices()).firstWhere(
        (s) => s.uuid == Guid('fff0'),
      );
      BluetoothCharacteristic find(String uuid) =>
          service.characteristics.firstWhere((c) => c.uuid == Guid(uuid));
      final rx = find('fff1');
      _rx = rx.onValueReceived.listen(_notifications.add);
      await rx.setNotifyValue(true);
      if (!device.isConnected) throw StateError('disconnected');
      _tx = find('fff2');
      _connection.add(true);
    } catch (_) {
      await disconnect();
      throw const BleException('CONNECT_FAILED');
    }
  }

  @override
  Future<void> write(List<int> bytes) => _tx!.write(bytes);
  @override
  Future<void> disconnect() async {
    _tx = null;
    _connection.add(false);
    await _states?.cancel();
    await _rx?.cancel();
    await _device?.disconnect();
    _device = null;
  }
}
