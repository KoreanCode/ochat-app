import '../../core/api/ochat_api.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';
import '../../core/session/session_api.dart';
import 'data/message_repository.dart';

/// 채널, DM, 안 읽은 수, 접속자, 사용자 프로필 목록을 소유한다.
///
/// 어떤 채널을 보고 있는지는 모른다. 그 판단은 [ChatController]가 한다.
/// 값이 바뀌면 [onChanged]를, 조회에 실패하면 [onError]를 부른다.
class ChannelDirectory {
  ChannelDirectory(
    this._session, {
    required this.onChanged,
    required this.onError,
  });
  final OchatSession _session;
  final void Function() onChanged;
  final void Function(String message) onError;
  late final _repository = MessageRepository(SessionApi(_session));

  List<OchatChannel> channels = const [];
  List<OchatDmChannel> directChannels = const [];
  Map<String, int> unreadCounts = const {};
  Set<String> onlineUsernames = const {};
  final Map<String, OchatUser> _users = {};

  List<OchatUser> get users => _users.values.toList();
  String? avatarOf(String username) => _users[username]?.avatar;
  OchatChannel? channel(String? id) =>
      channels.where((c) => c.id == id).firstOrNull;
  bool hasDirect(String? id) => directChannels.any((c) => c.id == id);

  /// 서버 주소가 있을 때만 [load]를 실행한다. 401이면 로그아웃하고, 그 밖의
  /// 실패는 [onError]로 알린다. 성공하면 true.
  Future<bool> _fetch(
    Future<void> Function(String url) load, {
    String fallback = '서버 연결을 확인해주세요.',
    bool useServerMessage = false,
  }) async {
    final url = _session.serverUrl;
    if (url == null) return false;
    try {
      await load(url);
      return true;
    } on ApiUnauthorizedException {
      await _session.logout();
    } on ApiException catch (exception) {
      onError(useServerMessage ? exception.message : fallback);
    } catch (_) {
      onError(fallback);
    }
    return false;
  }

  Future<void> refreshOnline() => _fetch((url) async {
    onlineUsernames = await _session.api.onlineUsernames(url);
    onChanged();
  });

  void setOnline(Set<String> usernames) {
    onlineUsernames = usernames;
    onChanged();
  }

  Future<void> refreshDirect() => _fetch((url) async {
    directChannels = await _session.api.directChannels(url);
    onChanged();
  });

  Future<void> refreshUnread() => _fetch((url) async {
    unreadCounts = await _session.api.unreadChannelCounts(url);
    onChanged();
  });

  /// 채널 목록을 다시 받는다. 알림은 부르는 쪽이 한다.
  Future<bool> refreshChannels() => _fetch(
    (url) async => channels = await _session.api.channels(url),
    useServerMessage: true,
  );

  /// 사용자 목록을 다시 받아 프로필 캐시를 채운다.
  Future<List<OchatUser>> refreshUsers() async {
    var result = const <OchatUser>[];
    final url = _session.serverUrl;
    if (url == null) return result;
    try {
      result = await _session.api.users(url);
      _users
        ..clear()
        ..addEntries(result.map((user) => MapEntry(user.username, user)));
    } on ApiUnauthorizedException {
      await _session.logout();
    }
    return result;
  }

  /// 읽음 처리한 채널의 안 읽은 수를 지운다.
  void clearUnread(String channelId) {
    unreadCounts = Map<String, int>.from(unreadCounts)..remove(channelId);
    onChanged();
  }

  /// 새 채널을 만들어 목록에 넣는다. 실패하면 null.
  Future<OchatChannel?> create(String name, {required bool isPrivate}) async {
    OchatChannel? created;
    await _fetch((url) async {
      created = await _session.api.createChannel(
        url,
        name,
        isPrivate: isPrivate,
      );
      channels = [...channels.where((c) => c.id != created!.id), created!];
    }, useServerMessage: true);
    return created;
  }

  /// [username]과의 DM 채널을 열고 그 채널 ID를 돌려준다. 실패하면 null.
  Future<String?> openDirect(String username) async {
    String? channelId;
    await _fetch((url) async {
      channelId = await _session.api.openDirectMessage(url, username);
    }, useServerMessage: true);
    if (channelId != null) await refreshDirect();
    return channelId;
  }

  /// [newIndex]는 옮길 항목을 뺀 뒤의 목록 기준 위치다(onReorderItem과 같다).
  Future<void> reorder(int oldIndex, int newIndex) async {
    final reordered = [...channels];
    reordered.insert(newIndex, reordered.removeAt(oldIndex));
    await _repository.reorderChannels([for (final c in reordered) c.id]);
    channels = reordered;
    onChanged();
  }
}
