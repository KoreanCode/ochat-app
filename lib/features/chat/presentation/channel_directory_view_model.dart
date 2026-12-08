import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/ochat_api.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/presentation/session_guard.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../data/channel_repository.dart';
import 'channel_settings_view_model.dart';

final channelDirectoryProvider = NotifierProvider.autoDispose
    .family<ChannelDirectoryViewModel, ChannelDirectoryState, OchatSession>(
      ChannelDirectoryViewModel.new,
    );

/// 채널, DM, 안 읽은 수, 접속자, 사용자 프로필 목록.
class ChannelDirectoryState {
  const ChannelDirectoryState({
    this.channels = const [],
    this.directChannels = const [],
    this.unreadCounts = const {},
    this.onlineUsernames = const {},
    this.users = const {},
    this.error,
  });
  final List<OchatChannel> channels;
  final List<OchatDmChannel> directChannels;
  final Map<String, int> unreadCounts;
  final Set<String> onlineUsernames;

  /// username 기준 프로필.
  final Map<String, OchatUser> users;
  final String? error;

  int get unreadTotal => unreadCounts.values.fold(0, (sum, n) => sum + n);
  String? avatarOf(String username) => users[username]?.avatar;
  OchatChannel? channel(String? id) =>
      channels.where((c) => c.id == id).firstOrNull;
  bool hasDirect(String? id) => directChannels.any((c) => c.id == id);

  ChannelDirectoryState copyWith({
    List<OchatChannel>? channels,
    List<OchatDmChannel>? directChannels,
    Map<String, int>? unreadCounts,
    Set<String>? onlineUsernames,
    Map<String, OchatUser>? users,
    String? error,
    bool clearError = false,
  }) => ChannelDirectoryState(
    channels: channels ?? this.channels,
    directChannels: directChannels ?? this.directChannels,
    unreadCounts: unreadCounts ?? this.unreadCounts,
    onlineUsernames: onlineUsernames ?? this.onlineUsernames,
    users: users ?? this.users,
    error: clearError ? null : error ?? this.error,
  );
}

class ChannelDirectoryViewModel
    extends AutoDisposeFamilyNotifier<ChannelDirectoryState, OchatSession>
    with SessionGuard<ChannelDirectoryState, OchatSession> {
  static const _connectionMessage = '서버 연결을 확인해주세요.';

  late ChannelRepository _channels;

  /// build마다 새로 만든다. Notifier는 build가 다시 돌아도 같은 객체라
  /// [alive]가 다시 true가 된다. 비동기 메서드는 시작할 때 이 값을 잡아 두고,
  /// await 뒤에는 [_current]로 그 사이 build가 다시 돌지 않았는지 확인한다.
  Object _build = Object();

  /// [token]을 잡은 뒤로 폐기되지도, build가 다시 돌지도 않았다.
  bool _current(Object token) => alive && identical(token, _build);

  @override
  OchatSession get session => arg;

  @override
  ChannelDirectoryState build(OchatSession arg) {
    _channels = ref.watch(channelRepositoryProvider(arg));
    _build = Object();
    bind();
    return const ChannelDirectoryState();
  }

  /// 폐기된 뒤에는 상태를 쓰지 않는다.
  void _write(ChannelDirectoryState Function(ChannelDirectoryState) change) {
    if (alive) state = change(state);
  }

  @override
  void reportError(String message) => _write((s) => s.copyWith(error: message));

  void clearError() => _write((s) => s.copyWith(clearError: true));

  /// 서버 주소가 있을 때만 [load]를 실행한다. 401이면 로그아웃하고, 그 밖의
  /// 실패는 오류 문구로 알린다. 성공하면 true. [load]는 시작할 때 잡은
  /// [_build]를 받아 await 뒤에 [_current]로 확인한다.
  Future<bool> _fetch(
    Future<void> Function(Object token) load, {
    bool useServerMessage = false,
  }) async {
    final token = _build;
    if (session.serverUrl == null) return false;
    try {
      await load(token);
      return true;
    } on ApiUnauthorizedException catch (error) {
      await failureMessage(session, error);
    } on ApiException catch (error) {
      if (_current(token)) {
        reportError(useServerMessage ? error.message : _connectionMessage);
      }
    } catch (_) {
      if (_current(token)) reportError(_connectionMessage);
    }
    return false;
  }

  Future<void> refreshOnline() => _fetch((token) async {
    final online = await _channels.onlineUsernames();
    if (_current(token)) setOnline(online);
  });

  void setOnline(Set<String> usernames) {
    if (!alive || setEquals(state.onlineUsernames, usernames)) return;
    _write((s) => s.copyWith(onlineUsernames: usernames));
  }

  Future<void> refreshDirect() => _fetch((token) async {
    final direct = await _channels.directChannels();
    if (_current(token)) _write((s) => s.copyWith(directChannels: direct));
  });

  Future<void> refreshUnread() => _fetch((token) async {
    final counts = await _channels.unreadCounts();
    if (!_current(token) || mapEquals(state.unreadCounts, counts)) return;
    _write((s) => s.copyWith(unreadCounts: counts));
  });

  /// 채널 목록을 다시 받는다. 성공하면 true.
  Future<bool> refreshChannels() => _fetch((token) async {
    final list = await _channels.channels();
    if (_current(token)) _write((s) => s.copyWith(channels: list));
  }, useServerMessage: true);

  /// 사용자 목록을 다시 받아 프로필 캐시를 채운다. 401 말고는 던진다.
  Future<List<OchatUser>> refreshUsers() async {
    final token = _build;
    if (session.serverUrl == null) return const [];
    try {
      final result = await _channels.users();
      if (_current(token)) {
        _write(
          (s) => s.copyWith(
            users: {for (final user in result) user.username: user},
          ),
        );
      }
      return result;
    } on ApiUnauthorizedException catch (error) {
      await failureMessage(session, error);
    }
    return const [];
  }

  /// 읽음 처리한 채널의 안 읽은 수를 지운다.
  void clearUnread(String channelId) => _write(
    (s) => s.copyWith(
      unreadCounts: Map<String, int>.from(s.unreadCounts)..remove(channelId),
    ),
  );

  /// 새 채널을 만들어 목록에 넣는다. 실패하면 null.
  Future<OchatChannel?> create(String name, {required bool isPrivate}) async {
    OchatChannel? created;
    await _fetch((token) async {
      final channel = await _channels.create(name, isPrivate: isPrivate);
      created = channel;
      if (!_current(token)) return;
      _write(
        (s) => s.copyWith(
          channels: [...s.channels.where((c) => c.id != channel.id), channel],
        ),
      );
    }, useServerMessage: true);
    return created;
  }

  /// [username]과의 DM 채널을 열고 그 채널 ID를 돌려준다. 실패하면 null.
  Future<String?> openDirect(String username) async {
    final token = _build;
    String? channelId;
    await _fetch((_) async {
      channelId = await _channels.openDirect(username);
    }, useServerMessage: true);
    if (channelId != null && _current(token)) await refreshDirect();
    return channelId;
  }

  /// [newIndex]는 옮길 항목을 뺀 뒤의 목록 기준 위치다(onReorderItem과 같다).
  /// 실패하면 호출한 쪽으로 던진다.
  Future<void> reorder(int oldIndex, int newIndex) async {
    if (!alive) return;
    final token = _build;
    final reordered = [...state.channels];
    reordered.insert(newIndex, reordered.removeAt(oldIndex));
    await _channels.reorder([for (final c in reordered) c.id]);
    if (_current(token)) _write((s) => s.copyWith(channels: reordered));
  }
}
