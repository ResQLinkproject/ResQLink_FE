import 'dart:convert';

import '../../domain/models.dart';

typedef Peripheral = ({String id, String name});

abstract interface class BleTransport {
  Future<List<Peripheral>> scan();
  Future<void> connect(String id);
  Future<void> disconnect();
  Stream<bool> get connection;
  Future<void> write(List<int> bytes);
  Stream<List<int>> get notifications;
}

class Lines {
  final _bytes = <int>[];
  bool _overflow = false;
  void reset() {
    _bytes.clear();
    _overflow = false;
  }

  Iterable<Json> add(List<int> bytes) sync* {
    for (final byte in bytes) {
      if (byte != 10) {
        if (_bytes.length == 512) {
          _overflow = true;
        } else {
          _bytes.add(byte);
        }
        continue;
      }
      final line = _overflow ? null : _bytes.toList();
      reset();
      if (line == null) continue;
      try {
        final value = jsonDecode(utf8.decode(line));
        if (value is Json) yield value;
      } on FormatException {
        continue;
      }
    }
  }
}
