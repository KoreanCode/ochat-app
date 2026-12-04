import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/data/user_repository.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/presentation/session_guard.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../../core/session/session_providers.dart';
import '../data/channel_repository.dart';
import '../domain/channel_models.dart';

final channelRepositoryProvider = Provider.autoDispose
    .family<ChannelRepository, OchatSession>((ref, session) {
      ref.watch(sessionIdentityProvider(session));
      return ChannelRepository(SessionApi(session));
    });

typedef ChannelSettingsKey = ({
  OchatSession session,
  String channelId,
  bool isPrivate,
});

final channelSettingsViewModelProvider = NotifierProvider.autoDispose
    .family<ChannelSettingsViewModel, ChannelSettingsState, ChannelSettingsKey>(
      ChannelSettingsViewModel.new,
    );

class ChannelSettingsState {
  const ChannelSettingsState({
    this.members = const [],
    this.muted = false,
    this.busy = false,
    this.error,
  });
  final List<ChannelMember> members;
  final bool muted;
  final bool busy;

  /// 한 번 보여 주고 지우는 오류 문구.
  final String? error;

  ChannelSettingsState copyWith({
    List<ChannelMember>? members,
    bool? muted,
    bool? busy,
    String? error,
    bool clearError = false,
  }) => ChannelSettingsState(
    members: members ?? this.members,
    muted: muted ?? this.muted,
    busy: busy ?? this.busy,
    error: clearError ? null : error ?? this.error,
  );
}

class ChannelSettingsViewModel
    extends AutoDisposeFamilyNotifier<ChannelSettingsState, ChannelSettingsKey>
    with SessionGuard<ChannelSettingsState, ChannelSettingsKey> {
  late ChannelRepository _channels;

  @override
  OchatSession get session => arg.session;
  String get _id => arg.channelId;
  String? get _me => session.user?.username;

  /// 내가 이 채널의 방장인지.
  bool get isOwner => state.members.any((m) => m.username == _me && m.isOwner);

  @override
  ChannelSettingsState build(ChannelSettingsKey arg) {
    _channels = ref.watch(channelRepositoryProvider(arg.session));
    bind();
    scheduleMicrotask(() {
      if (alive) unawaited(attempt(_load));
    });
    return const ChannelSettingsState();
  }

  @override
  void reportError(String message) => state = state.copyWith(error: message);
  void clearError() => state = state.copyWith(clearError: true);

  Future<void> _load() async {
    final members = arg.isPrivate
        ? await _channels.members(_id)
        : const <ChannelMember>[];
    final muted = await _channels.isMuted(_id);
    if (alive) state = state.copyWith(members: members, muted: muted);
  }

  /// 변경 요청을 보내고 다시 불러온다. 진행 중에는 중복 요청을 막는다.
  Future<bool> _mutate(Future<void> Function() action) async {
    if (state.busy) return false;
    state = state.copyWith(busy: true, clearError: true);
    final ok = await attempt(() async {
      await action();
      if (alive) await _load();
    });
    if (alive) state = state.copyWith(busy: false);
    return ok;
  }

  Future<bool> toggleMuted() =>
      _mutate(() => _channels.setMuted(_id, !state.muted));
  Future<bool> setAlias(String alias) =>
      _mutate(() => _channels.setAlias(_id, alias));
  Future<bool> clearAlias() => _mutate(() => _channels.clearAlias(_id));
  Future<bool> rename(String name) =>
      _mutate(() => _channels.rename(_id, name));
  Future<bool> invite(String username) =>
      _mutate(() => _channels.invite(_id, [username]));
  Future<bool> transferOwner(String username) =>
      _mutate(() => _channels.transferOwner(_id, username));
  Future<bool> removeMember(String username) =>
      _mutate(() => _channels.removeMember(_id, username));

  /// 채널에서 나간다. 성공하면 true.
  Future<bool> leave() async {
    final me = _me;
    if (me == null) return false;
    return attempt(() => _channels.removeMember(_id, me));
  }

  /// 아직 멤버가 아닌 초대 후보. 실패하면 null.
  Future<List<OchatUser>?> inviteCandidates() async {
    List<OchatUser>? result;
    await attempt(() async {
      final users = await UserRepository(SessionApi(session)).people();
      result = users
          .where((u) => !state.members.any((m) => m.username == u.username))
          .toList();
    });
    return result;
  }
}
