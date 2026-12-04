import '../../../core/models/json_helpers.dart';

class ChannelMember {
  const ChannelMember({
    required this.username,
    this.displayName,
    this.role = 'member',
  });
  final String username;
  final String? displayName;

  /// 서버 값: owner 또는 member.
  final String role;
  bool get isOwner => role == 'owner';
  String get label => displayName ?? username;

  factory ChannelMember.fromJson(Map<String, dynamic> json) => ChannelMember(
    username: jsonString(json['username']),
    displayName: jsonStringOrNull(json['displayName']),
    role: jsonString(json['role'], 'member'),
  );
}
