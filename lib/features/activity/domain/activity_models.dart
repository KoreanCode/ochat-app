import '../../../core/models/json_helpers.dart';

class OchatNotification {
  const OchatNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.preview,
    this.channelId,
    this.messageId,
    this.isRead = false,
    this.createdAt,
  });
  final String id;

  /// 서버 값: mention, dm, channel, ai 등.
  final String type;
  final String title;
  final String preview;
  final String? channelId;
  final String? messageId;
  final bool isRead;
  final DateTime? createdAt;

  factory OchatNotification.fromJson(Map<String, dynamic> json) =>
      OchatNotification(
        id: jsonString(json['id']),
        type: jsonString(json['type']),
        title: jsonString(json['title'], '알림'),
        preview: jsonString(
          json['preview'] ?? json['message'] ?? json['body'] ?? json['content'],
        ),
        channelId: jsonStringOrNull(json['channelId']),
        messageId: jsonStringOrNull(json['messageId']),
        isRead: json['isRead'] == true,
        createdAt: jsonDate(json['createdAt']),
      );
}

class AttendanceRecord {
  const AttendanceRecord({
    required this.date,
    required this.username,
    this.displayName,
    this.clockIn,
    this.clockOut,
  });

  /// 서버가 준 날짜 문자열(YYYY-MM-DD) 그대로.
  final String date;
  final String username;
  final String? displayName;
  final DateTime? clockIn;
  final DateTime? clockOut;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) =>
      AttendanceRecord(
        date: jsonString(json['date']),
        username: jsonString(json['username']),
        displayName: jsonStringOrNull(json['displayName']),
        clockIn: jsonDate(json['clockIn']),
        clockOut: jsonDate(json['clockOut']),
      );
}
