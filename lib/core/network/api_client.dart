import 'dart:convert';
import 'package:dio/dio.dart';

import 'api_errors.dart';

/// 서버가 돌려준 상태 코드와 본문. 상태 코드 해석은 부르는 쪽이 한다.
class ApiResponse {
  const ApiResponse(this.statusCode, this.bytes, this.headers);
  final int statusCode;
  final List<int> bytes;

  /// 이름은 소문자, 값이 여럿이면 쉼표로 이어 붙인다.
  final Map<String, String> headers;
  String get body => utf8.decode(bytes, allowMalformed: true);
}

/// 모든 서버 요청이 지나가는 Dio 창구. 타임아웃과 취소 정책을 한곳에 둔다.
///
/// 세션이 바뀌면 [cancelPendingRequests]로 진행 중 요청을 모두 끊고, 그 전에
/// 보낸 요청의 응답은 버린다.
class ApiClient {
  ApiClient({Dio? dio}) : dio = dio ?? Dio() {
    this.dio.options
      ..connectTimeout = const Duration(seconds: 10)
      ..sendTimeout = const Duration(seconds: 20)
      ..receiveTimeout = const Duration(seconds: 20);
  }

  static const _uploadTimeout = Duration(minutes: 2);
  final Dio dio;
  int _sessionVersion = 0;
  final _pending = <CancelToken>{};
  bool _closed = false;

  void cancelPendingRequests() {
    _sessionVersion++;
    for (final token in _pending) {
      token.cancel('session changed');
    }
    _pending.clear();
  }

  Future<ApiResponse> get(Uri url, {Map<String, String>? headers}) =>
      send('GET', url, headers: headers);

  /// [body]는 이미 인코딩한 JSON 문자열이다.
  Future<ApiResponse> post(
    Uri url, {
    Map<String, String>? headers,
    String? body,
  }) => send('POST', url, headers: headers, data: body);

  /// [data]는 JSON 문자열이나 multipart [FormData]다.
  Future<ApiResponse> send(
    String method,
    Uri url, {
    Map<String, String>? headers,
    Object? data,
    CancelToken? cancelToken,
  }) async {
    if (_closed) throw const ApiCancelledException();
    final sessionVersion = _sessionVersion;
    final combined = CancelToken();
    _pending.add(combined);
    var finished = false;
    void cancel(DioException reason) {
      if (!finished) combined.cancel(reason);
    }

    cancelToken?.whenCancel.then(cancel);
    if (cancelToken?.isCancelled ?? false) {
      _pending.remove(combined);
      throw const ApiCancelledException();
    }
    try {
      final upload = url.path.contains('/upload');
      final response = await dio.requestUri<List<int>>(
        url,
        data: data,
        cancelToken: combined,
        options: Options(
          method: method,
          headers: headers,
          responseType: ResponseType.bytes,
          validateStatus: (_) => true,
          sendTimeout: upload ? _uploadTimeout : null,
          receiveTimeout: upload ? _uploadTimeout : null,
        ),
      );
      if (sessionVersion != _sessionVersion ||
          (cancelToken?.isCancelled ?? false)) {
        throw const ApiCancelledException();
      }
      return ApiResponse(
        response.statusCode ?? 500,
        response.data ?? const [],
        response.headers.map.map(
          (key, value) => MapEntry(key.toLowerCase(), value.join(',')),
        ),
      );
    } on DioException catch (error) {
      if (error.type == DioExceptionType.cancel) {
        throw const ApiCancelledException();
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw const ApiConnectionException('서버 응답이 지연되고 있습니다. 잠시 후 다시 시도해주세요.');
      }
      throw const ApiConnectionException();
    } finally {
      finished = true;
      _pending.remove(combined);
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    cancelPendingRequests();
    dio.close(force: true);
  }
}
