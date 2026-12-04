import '../../../core/models/json_helpers.dart';

class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.action,
    required this.actorUsername,
    this.actorDisplayName,
    this.targetId,
    this.createdAt = '',
  });
  final String id;
  final String action;
  final String actorUsername;
  final String? actorDisplayName;
  final String? targetId;

  /// 서버가 준 ISO 8601 문자열 그대로.
  final String createdAt;
  String get actorLabel => actorDisplayName ?? actorUsername;

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) => AuditLogEntry(
    id: jsonString(json['id']),
    action: jsonString(json['action']),
    actorUsername: jsonString(json['actorUsername']),
    actorDisplayName: jsonStringOrNull(json['actorDisplayName']),
    targetId: jsonStringOrNull(json['targetId']),
    createdAt: jsonString(json['createdAt']),
  );
}

class StorageSnapshot {
  const StorageSnapshot({
    this.chatBytes = 0,
    this.driveBytes = 0,
    this.actualHostBytes = 0,
    this.availableDiskBytes,
  });
  final int chatBytes;
  final int driveBytes;
  final int actualHostBytes;

  /// 서버가 남은 공간을 알 수 없으면 null.
  final int? availableDiskBytes;

  factory StorageSnapshot.fromJson(Map<String, dynamic> json) {
    final usage = jsonMap(json['usage']) ?? const <String, dynamic>{};
    return StorageSnapshot(
      chatBytes: jsonInt(usage['chatBytes']),
      driveBytes: jsonInt(usage['driveBytes']),
      actualHostBytes: jsonInt(json['actualHostBytes']),
      availableDiskBytes: json['availableDiskBytes'] == null
          ? null
          : jsonInt(json['availableDiskBytes']),
    );
  }
}

/// 서버 기능 점검 한 줄. [label]은 화면에 보이는 이름이다.
class ServerCheck {
  const ServerCheck(this.label, this.status);
  final String label;
  final String status;
}
