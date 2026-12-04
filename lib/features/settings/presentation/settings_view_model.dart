import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../../core/session/session_providers.dart';
import '../data/settings_repository.dart';
import '../domain/notification_preferences.dart';

final notificationPreferencesStoreProvider =
    Provider<NotificationPreferencesStore>(
      (ref) => const NotificationPreferencesStore(),
    );

final profileRepositoryProvider = Provider.autoDispose
    .family<ProfileRepository, OchatSession>((ref, session) {
      ref.watch(sessionIdentityProvider(session));
      return ProfileRepository(SessionApi(session));
    });

final settingsViewModelProvider = NotifierProvider.autoDispose
    .family<SettingsViewModel, SettingsState, OchatSession>(
      SettingsViewModel.new,
    );

/// 화면에 한 번 보여 주는 안내나 오류.
typedef SettingsNotice = ({String text, bool isError});

class SettingsState {
  const SettingsState({
    this.loading = true,
    this.saving = false,
    this.notifications = const NotificationPreferences(),
    this.pushStatus = '',
    this.notice,
  });
  final bool loading;
  final bool saving;
  final NotificationPreferences notifications;

  /// 기기 푸시 등록 상태 문구.
  final String pushStatus;
  final SettingsNotice? notice;

  SettingsState copyWith({
    bool? loading,
    bool? saving,
    NotificationPreferences? notifications,
    String? pushStatus,
    SettingsNotice? notice,
    bool clearNotice = false,
  }) => SettingsState(
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    notifications: notifications ?? this.notifications,
    pushStatus: pushStatus ?? this.pushStatus,
    notice: clearNotice ? null : notice ?? this.notice,
  );
}

class SettingsViewModel
    extends AutoDisposeFamilyNotifier<SettingsState, OchatSession> {
  static const maxAvatarBytes = 5 * 1024 * 1024;
  static final _passwordRule = RegExp(r'^(?=.*[a-zA-Z])(?=.*\d).{8,256}$');

  late NotificationPreferencesStore _store;
  late ProfileRepository _profile;
  bool _alive = false;

  @override
  SettingsState build(OchatSession arg) {
    _store = ref.watch(notificationPreferencesStoreProvider);
    _profile = ref.watch(profileRepositoryProvider(arg));
    _alive = true;
    ref.onDispose(() => _alive = false);
    scheduleMicrotask(() async {
      final loaded = await _store.load();
      if (_alive) {
        state = state.copyWith(notifications: loaded, loading: false);
      }
    });
    return SettingsState(pushStatus: arg.push.status);
  }

  void clearNotice() => state = state.copyWith(clearNotice: true);
  void _say(String text, {bool isError = false}) {
    if (_alive) state = state.copyWith(notice: (text: text, isError: isError));
  }

  Future<void> setFlag(NotificationFlag flag, bool value) async {
    final current = state.notifications;
    state = state.copyWith(
      notifications: current.copyWith(flags: {...current.flags, flag: value}),
    );
    await _store.setFlag(flag, value);
    await arg.push.sync();
  }

  /// 알림 수신 시간대의 시작이나 끝(`HH:mm`)을 바꾼다.
  Future<void> setHours({String? start, String? end}) async {
    state = state.copyWith(
      notifications: state.notifications.copyWith(start: start, end: end),
    );
    await _store.setHours(start: start, end: end);
    await arg.push.sync();
  }

  Future<void> registerPush() async {
    await arg.push.register();
    if (_alive) state = state.copyWith(pushStatus: arg.push.status);
  }

  Future<void> saveDisplayName(String value) async {
    final name = value.trim();
    if (name.isEmpty) return _say('표시 이름을 입력해주세요.', isError: true);
    await _save(() async {
      arg.updateUser(await _profile.rename(name));
      _say('프로필을 저장했습니다.');
    });
  }

  /// [extension]은 점 없는 파일 확장자다.
  Future<void> saveAvatar(List<int> bytes, String? extension) async {
    if (bytes.length > maxAvatarBytes) {
      return _say('프로필 사진은 5MB 이하만 선택할 수 있습니다.', isError: true);
    }
    final ext = extension?.toLowerCase() ?? 'png';
    final mime = ext == 'jpg' ? 'image/jpeg' : 'image/$ext';
    await _save(() async {
      arg.updateUser(
        await _profile.setAvatar('data:$mime;base64,${base64Encode(bytes)}'),
      );
      _say('프로필 사진을 변경했습니다.');
    });
  }

  /// 실패하면 보여 줄 문구, 성공하면 null.
  Future<String?> changePassword({
    required String current,
    required String next,
    required String confirm,
  }) async {
    if (!_passwordRule.hasMatch(next)) {
      return '새 비밀번호는 8자 이상, 영문과 숫자 조합이어야 합니다.';
    }
    if (next != confirm) return '새 비밀번호 확인이 일치하지 않습니다.';
    try {
      await _profile.changePassword(current: current, next: next);
    } catch (error) {
      return await failureMessage(arg, error, '비밀번호를 변경하지 못했습니다.') ??
          '비밀번호를 변경하지 못했습니다.';
    }
    _say('비밀번호를 변경했습니다.');
    return null;
  }

  /// 서버 주소를 바꾼다. 성공하면 세션이 초기화되어 로그인 화면으로 간다.
  Future<void> saveServer(String url) =>
      _save(() => arg.saveServer(url), keepSavingOnSuccess: true);

  Future<void> logout() => arg.logout();

  Future<void> _save(
    Future<void> Function() action, {
    bool keepSavingOnSuccess = false,
  }) async {
    if (state.saving) return;
    state = state.copyWith(saving: true);
    var ok = false;
    try {
      await action();
      ok = true;
    } catch (error) {
      final message = await failureMessage(arg, error);
      if (message != null) _say(message, isError: true);
    }
    if (_alive && !(ok && keepSavingOnSuccess)) {
      state = state.copyWith(saving: false);
    }
  }
}
