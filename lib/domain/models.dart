typedef Json = Map<String, dynamic>;

class Guardian {
  final String name, phoneNumber, relationship;
  const Guardian(this.name, this.phoneNumber, this.relationship);
  Guardian.fromJson(Json j)
    : this(j['name'], j['phoneNumber'], j['relationship']);
  Json toJson() => {
    'name': name,
    'phoneNumber': phoneNumber,
    'relationship': relationship,
  };
}

class User {
  final String userId, name, phoneNumber, address;
  final int age;
  final List<Guardian> guardians;
  User({
    required this.userId,
    required this.name,
    required this.phoneNumber,
    required this.address,
    required this.age,
    required List<Guardian> guardians,
  }) : guardians = List.unmodifiable(guardians);
  User.fromJson(Json j)
    : this(
        userId: j['userId'],
        name: j['name'],
        phoneNumber: j['phoneNumber'],
        address: j['address'],
        age: j['age'],
        guardians: (j['guardians'] as List)
            .cast<Json>()
            .map(Guardian.fromJson)
            .toList(),
      );
}

class Device {
  final String deviceId, name;
  final bool connected;
  final DateTime? lastSeenAt;
  const Device(this.deviceId, this.name, this.connected, this.lastSeenAt);
  Device.fromJson(Json j)
    : this(
        j['deviceId'],
        j['name'],
        j['connected'],
        j['lastSeenAt'] == null ? null : DateTime.parse(j['lastSeenAt']),
      );
}

enum EventType {
  alarmDetected,
  falseAlarmResponse,
  noResponse,
  guardianNotified,
  guardianNotifyFailed,
  guardianConfirmed,
  emergencyReportSimulated,
  deviceError,
  communicationError,
  lowBattery,
  unknown;

  static EventType parse(String value) => values.firstWhere(
    (e) =>
        e.name
            .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}')
            .toUpperCase() ==
        value,
    orElse: () => unknown,
  );
}

class DeviceEvent {
  final String eventId;
  final EventType eventType;
  final DateTime occurredAt;
  const DeviceEvent(this.eventId, this.eventType, this.occurredAt);
  DeviceEvent.fromJson(Json j)
    : this(
        j['eventId'],
        EventType.parse(j['eventType']),
        DateTime.parse(j['occurredAt']),
      );
}

class OutputSetting {
  final int frequency, volume;
  const OutputSetting(this.frequency, this.volume);
  OutputSetting.fromJson(Json j) : this(j['frequency'], j['volume']);
  Json toJson() => {'frequency': frequency, 'volume': volume};
  bool valid({bool preview = false}) =>
      frequency >= 300 &&
      frequency <= 3000 &&
      volume >= (preview ? 10 : 50) &&
      volume <= 100;
}
