import '../api/ochat_api.dart';
import 'ochat_session.dart';

/// 현재 세션의 서버 주소와 쿠키로 요청을 보내는 창구.
///
/// Repository는 화면에서 `session.api.request`를 직접 부르는 대신 이 클래스를
/// 거친다. 서버 주소가 없으면 요청을 보내기 전에 실패한다.
class SessionApi {
  const SessionApi(this.session);
  final OchatSession session;

  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) {
    final url = session.serverUrl;
    if (url == null || url.isEmpty) {
      throw const ApiException('서버 주소가 없습니다.');
    }
    return session.api.request(url, path, method: method, body: body);
  }

  Future<Map<String, dynamic>> get(String path) => request(path);
  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic>? body,
  ]) => request(path, method: 'POST', body: body);
  Future<Map<String, dynamic>> put(String path, [Map<String, dynamic>? body]) =>
      request(path, method: 'PUT', body: body);
  Future<Map<String, dynamic>> patch(
    String path, [
    Map<String, dynamic>? body,
  ]) => request(path, method: 'PATCH', body: body);
  Future<Map<String, dynamic>> delete(
    String path, [
    Map<String, dynamic>? body,
  ]) => request(path, method: 'DELETE', body: body);
}

/// 경로 조각을 안전하게 인코딩한다.
String seg(Object value) => Uri.encodeComponent(value.toString());

/// ViewModel 공통 오류 처리.
///
/// 401이면 로그아웃하고 null, 취소된 요청도 null을 돌려준다. 그 밖에는 화면에
/// 보여 줄 문구를 돌려준다.
Future<String?> failureMessage(
  OchatSession session,
  Object error, [
  String fallback = '요청에 실패했습니다. 연결을 확인해주세요.',
]) async {
  if (error is ApiCancelledException) return null;
  if (error is ApiUnauthorizedException) {
    // 이미 로그아웃된 세션에서 늦게 도착한 401로 다시 로그아웃하지 않는다.
    // 로그아웃마다 세션 revision이 올라가 Provider가 재생성되기 때문이다.
    if (session.user != null) await session.logout();
    return null;
  }
  return error is ApiException ? error.message : fallback;
}
