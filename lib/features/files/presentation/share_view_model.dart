import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/data/user_repository.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/presentation/session_guard.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../../core/session/session_providers.dart';
import '../data/share_repository.dart';
import '../domain/share_models.dart';

/// [type]은 서버 경로와 같은 `file` 또는 `folder`다.
typedef ShareKey = ({OchatSession session, String type, String id});

final shareRepositoryProvider = Provider.autoDispose
    .family<ShareRepository, ShareKey>((ref, key) {
      ref.watch(sessionIdentityProvider(key.session));
      return ShareRepository(
        SessionApi(key.session),
        type: key.type,
        id: key.id,
      );
    });

final shareViewModelProvider = NotifierProvider.autoDispose
    .family<ShareViewModel, ShareState, ShareKey>(ShareViewModel.new);

class ShareState {
  const ShareState({
    this.settings,
    this.busy = false,
    this.loadFailed = false,
    this.error,
  });

  /// 아직 불러오지 못했으면 null.
  final ShareSettings? settings;
  final bool busy;
  final bool loadFailed;
  final String? error;
  bool get canManage => settings?.canManage == true && !busy;
  bool get canOwn => settings?.canOwn == true && !busy;

  ShareState copyWith({
    ShareSettings? settings,
    bool? busy,
    bool? loadFailed,
    String? error,
    bool clearError = false,
  }) => ShareState(
    settings: settings ?? this.settings,
    busy: busy ?? this.busy,
    loadFailed: loadFailed ?? this.loadFailed,
    error: clearError ? null : error ?? this.error,
  );
}

class ShareViewModel extends AutoDisposeFamilyNotifier<ShareState, ShareKey>
    with SessionGuard<ShareState, ShareKey> {
  late ShareRepository _share;

  @override
  OchatSession get session => arg.session;

  @override
  ShareState build(ShareKey arg) {
    _share = ref.watch(shareRepositoryProvider(arg));
    bind();
    scheduleMicrotask(() {
      if (alive) unawaited(load());
    });
    return const ShareState();
  }

  @override
  void reportError(String message) => state = state.copyWith(error: message);
  void clearError() => state = state.copyWith(clearError: true);

  Future<void> load() async {
    try {
      final settings = await _share.load();
      if (alive) state = state.copyWith(settings: settings, loadFailed: false);
    } catch (_) {
      if (alive) state = state.copyWith(loadFailed: true);
    }
  }

  /// 변경 요청을 보내고 설정을 다시 불러온다. 진행 중에는 중복 요청을 막는다.
  Future<void> _mutate(Future<void> Function() action) async {
    if (state.busy) return;
    state = state.copyWith(busy: true, clearError: true);
    await attempt(() async {
      await action();
      if (alive) await load();
    });
    if (alive) state = state.copyWith(busy: false);
  }

  Future<void> setGeneralAccess(String mode) =>
      _mutate(() => _share.setGeneralAccess(mode));
  Future<void> setUserRole(String username, String role) =>
      _mutate(() => _share.setUserRole(username, role));
  Future<void> removeUser(String username) =>
      _mutate(() => _share.removeUser(username));
  Future<void> transferOwner(String username) =>
      _mutate(() => _share.transferOwner(username));

  /// 초대할 수 있는 사용자. 실패하면 null.
  Future<List<OchatUser>?> people() async {
    List<OchatUser>? result;
    await attempt(() async {
      result = await UserRepository(SessionApi(session)).people();
    });
    return result;
  }
}
