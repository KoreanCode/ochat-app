import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../session/ochat_session.dart';
import '../session/session_api.dart';

/// 세션에 묶인 ViewModel이 공통으로 쓰는 수명 확인과 오류 처리.
///
/// `build`에서 [bind]를 한 번 부른다. `await` 뒤에는 [alive]를 확인한 다음
/// 상태를 바꾼다.
mixin SessionGuard<S, A> on AutoDisposeFamilyNotifier<S, A> {
  bool alive = false;

  OchatSession get session;

  /// 화면에 한 번 보여 줄 오류 문구를 상태에 넣는다.
  void reportError(String message);

  void bind() {
    alive = true;
    ref.onDispose(() => alive = false);
  }

  /// [action]을 실행하고 성공 여부를 돌려준다. 실패하면 [reportError]로
  /// 알린다. 401이면 로그아웃하고, 취소된 요청은 조용히 넘어간다.
  Future<bool> attempt(
    Future<void> Function() action, {
    String fallback = '요청에 실패했습니다. 연결을 확인해주세요.',
  }) async {
    try {
      await action();
      return true;
    } catch (error) {
      if (!alive) return false;
      final message = await failureMessage(session, error, fallback);
      if (alive && message != null) reportError(message);
      return false;
    }
  }
}
