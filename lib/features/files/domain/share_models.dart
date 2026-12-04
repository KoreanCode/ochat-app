import '../../../core/models/json_helpers.dart';

class SharePermission {
  const SharePermission({
    required this.principalType,
    this.principalId,
    this.displayName,
    this.role = 'viewer',
  });

  /// 서버 값: user 또는 everyone 등.
  final String principalType;
  final String? principalId;
  final String? displayName;

  /// 서버 값: viewer, editor, owner.
  final String role;
  String get label {
    for (final value in [displayName, principalId]) {
      if (value != null && value.trim().isNotEmpty) return value;
    }
    return '모든 사용자';
  }

  bool get isUser => principalType == 'user';
  bool get isOwner => role == 'owner';

  factory SharePermission.fromJson(Map<String, dynamic> json) =>
      SharePermission(
        principalType: jsonString(json['principalType']),
        principalId: jsonStringOrNull(json['principalId']),
        displayName: jsonStringOrNull(json['displayName']),
        role: jsonString(json['role'], 'viewer'),
      );
}

class ShareSettings {
  const ShareSettings({
    this.mode = 'inherit',
    this.canManage = false,
    this.canOwn = false,
    this.direct = const [],
    this.inherited = const [],
  });

  /// 일반 액세스: inherit, everyone-editor, everyone-viewer, restricted.
  final String mode;
  final bool canManage;
  final bool canOwn;
  final List<SharePermission> direct;
  final List<SharePermission> inherited;

  factory ShareSettings.fromJson(Map<String, dynamic> json) => ShareSettings(
    mode: jsonString(json['mode'], 'inherit'),
    canManage: json['canManage'] == true,
    canOwn: json['canOwn'] == true,
    direct: jsonList(json['direct'], SharePermission.fromJson),
    inherited: jsonList(json['inherited'], SharePermission.fromJson),
  );
}

const shareRoleLabels = {'viewer': '뷰어', 'editor': '편집자', 'owner': '소유자'};
