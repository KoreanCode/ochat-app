import 'dart:async';

/// 메시지 전송 시도마다 응답 제한 시간과 시도 번호를 관리한다.
///
/// 같은 clientTempId로 재전송하면 시도 번호가 올라가므로, 이전 시도의 늦은
/// 응답이나 타임아웃을 [isCurrent]로 걸러 낼 수 있다.
class SendTracker {
  SendTracker({this.timeout = const Duration(seconds: 15)});
  final Duration timeout;
  final _timers = <String, Timer>{};
  final _attempts = <String, int>{};

  /// 새 시도를 시작하고 그 시도 번호를 돌려준다.
  ///
  /// [timeout] 안에 [answered]나 [confirm]이 불리지 않으면 [onTimeout]을 부른다.
  int begin(String tempId, void Function() onTimeout) {
    final attempt = (_attempts[tempId] ?? 0) + 1;
    _attempts[tempId] = attempt;
    _timers.remove(tempId)?.cancel();
    _timers[tempId] = Timer(timeout, () {
      _timers.remove(tempId);
      onTimeout();
    });
    return attempt;
  }

  bool isCurrent(String tempId, int attempt) => _attempts[tempId] == attempt;

  /// 서버 응답(성공이든 실패든)을 받았다.
  void answered(String tempId) => _timers.remove(tempId)?.cancel();

  /// 서버가 메시지를 확정했다. 더는 추적하지 않는다.
  void confirm(Iterable<String> tempIds) {
    for (final id in tempIds) {
      _timers.remove(id)?.cancel();
      _attempts.remove(id);
    }
  }

  void dispose() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _attempts.clear();
  }
}
