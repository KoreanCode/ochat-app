/// 이 기기에 저장하는 알림 수신 설정. 키는 푸시 동기화(`NativePush`)와 같다.
enum NotificationFlag {
  enabled('settings.notifications.enabled', true),
  sound('settings.notifications.sound', true),
  mentions('settings.notifications.mentions', true),
  directMessages('settings.notifications.dm', true),
  channelMessages('settings.notifications.channel', false),

  /// 정해진 시간대에만 알림을 받는다.
  quietHours('settings.notifications.dnd', false);

  const NotificationFlag(this.key, this.fallback);
  final String key;
  final bool fallback;
}

class NotificationPreferences {
  const NotificationPreferences({
    this.flags = const {},
    this.start = '09:00',
    this.end = '18:00',
  });
  final Map<NotificationFlag, bool> flags;

  /// 알림을 받는 시간대의 시작과 끝(`HH:mm`).
  final String start;
  final String end;

  bool operator [](NotificationFlag flag) => flags[flag] ?? flag.fallback;

  NotificationPreferences copyWith({
    Map<NotificationFlag, bool>? flags,
    String? start,
    String? end,
  }) => NotificationPreferences(
    flags: flags ?? this.flags,
    start: start ?? this.start,
    end: end ?? this.end,
  );
}
