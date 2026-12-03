import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;

import 'api_errors.dart';

/// Transitional adapter: existing API decoders stay intact while all their
/// requests use one Dio instance and the same cancellation/timeout policy.
class DioHttpClient extends http.BaseClient {
  DioHttpClient({Dio? dio}) : dio = dio ?? Dio() {
    this.dio.options
      ..connectTimeout = const Duration(seconds: 10)
      ..sendTimeout = const Duration(seconds: 20)
      ..receiveTimeout = const Duration(seconds: 20);
  }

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

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      sendWithToken(request);

  Future<http.StreamedResponse> sendWithToken(
    http.BaseRequest request, {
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
      // Finalizing multipart requests supplies the boundary Content-Type.
      final body = await request.finalize().toBytes();
      final upload = request.url.path.contains('/upload');
      final response = await dio.request<List<int>>(
        request.url.toString(),
        // A byte stream bypasses Dio's JSON transformer. Passing List<int>
        // with application/json would serialize the byte numbers as JSON.
        data: body.isEmpty ? null : Stream.value(body),
        cancelToken: combined,
        options: Options(
          method: request.method,
          headers: {
            ...request.headers,
            if (body.isNotEmpty) Headers.contentLengthHeader: body.length,
          },
          responseType: ResponseType.bytes,
          validateStatus: (_) => true,
          followRedirects: request.followRedirects,
          maxRedirects: request.maxRedirects,
          sendTimeout: upload ? const Duration(minutes: 2) : null,
          receiveTimeout: upload ? const Duration(minutes: 2) : null,
        ),
      );
      if (sessionVersion != _sessionVersion ||
          (cancelToken?.isCancelled ?? false)) {
        throw const ApiCancelledException();
      }
      final bytes = response.data ?? const <int>[];
      return http.StreamedResponse(
        Stream.value(bytes),
        response.statusCode ?? 500,
        contentLength: bytes.length,
        headers: response.headers.map.map(
          (key, value) => MapEntry(key, value.join(',')),
        ),
        request: request,
        isRedirect: response.isRedirect,
        reasonPhrase: response.statusMessage,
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

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    cancelPendingRequests();
    dio.close(force: true);
  }
}
