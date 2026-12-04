import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';

class StubAdapter implements HttpClientAdapter {
  StubAdapter(this.respond);
  final Future<ResponseBody> Function(RequestOptions, List<int>) respond;
  final calls = <RequestOptions>[];
  final payloads = <List<int>>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    final bytes = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
    }
    payloads.add(bytes);
    return respond(options, bytes);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody response(Map<String, dynamic> data, [int status = 200]) =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
Map<String, dynamic> body(List<int> bytes) =>
    jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;

void main() {
  test('download sends the cookie only to the session server', () async {
    final adapter = StubAdapter(
      (options, bytes) async => ResponseBody.fromBytes(
        Uint8List.fromList([1, 2, 3]),
        options.path.contains('missing') ? 404 : 200,
      ),
    );
    final api = OchatApi(dio: Dio()..httpClientAdapter = adapter)
      ..cookie = 'connect.sid=test';
    addTearDown(api.dispose);
    const server = 'https://example.com';

    expect(await api.download(server, '/api/files/a'), [1, 2, 3]);
    expect(adapter.calls.last.uri.toString(), '$server/api/files/a');
    expect(adapter.calls.last.headers['cookie'], 'connect.sid=test');

    // 다른 서버 주소는 대체 경로가 있으면 그쪽으로 받는다.
    await api.download(
      server,
      'https://cdn.other.com/a.png',
      fallbackPath: '/api/drive/files/a/download',
    );
    expect(
      adapter.calls.last.uri.toString(),
      '$server/api/drive/files/a/download',
    );

    // 대체 경로가 없으면 쿠키 없이 그 주소에서 받는다.
    await api.download(server, 'https://cdn.other.com/a.png');
    expect(adapter.calls.last.uri.host, 'cdn.other.com');
    expect(adapter.calls.last.headers.containsKey('cookie'), isFalse);

    await expectLater(
      api.download(server, '/missing'),
      throwsA(isA<ApiException>()),
    );
    await expectLater(api.download(server, ''), throwsA(isA<ApiException>()));
  });
  test('login explicitly selects mobile session lifetime', () async {
    final adapter = StubAdapter(
      (options, bytes) async => response({
        'success': true,
        'user': {'username': 'me', 'displayName': '나'},
      }),
    );
    final api = OchatApi(dio: Dio()..httpClientAdapter = adapter);
    addTearDown(api.dispose);
    await api.login('https://example.com', 'me', 'password', force: false);
    expect(body(adapter.payloads.first)['clientType'], 'mobile');
  });
  test(
    'existing generic and todo APIs share Dio policy and cookie headers',
    () async {
      final adapter = StubAdapter(
        (options, bytes) async => response({'success': true, 'todos': []}),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final api = OchatApi(dio: dio)..cookie = 'connect.sid=test';
      addTearDown(api.dispose);
      await api.request('https://example.com', '/api/health');
      await api.todos('https://example.com');
      expect(adapter.calls.length, 2);
      expect(adapter.calls.last.headers['cookie'], 'connect.sid=test');
      expect(dio.options.connectTimeout, const Duration(seconds: 10));
      expect(dio.options.sendTimeout, const Duration(seconds: 20));
      expect(dio.options.receiveTimeout, const Duration(seconds: 20));
    },
  );

  test(
    'todo creation sends date-only value and update preserves status',
    () async {
      final adapter = StubAdapter(
        (options, bytes) async => response({
          'success': true,
          'todo': {'id': 'id', ...body(bytes)},
        }),
      );
      final api = OchatApi(dio: Dio()..httpClientAdapter = adapter);
      addTearDown(api.dispose);
      await api.saveTodo(
        'https://example.com',
        title: '제목',
        description: '',
        priority: 'medium',
        category: '개발',
        dueDate: DateTime(2026, 10, 5),
      );
      expect(body(adapter.payloads.first)['dueDate'], '2026-10-05');
      expect(body(adapter.payloads.first).containsKey('status'), false);
      await api.saveTodo(
        'https://example.com',
        id: 'a/b',
        title: '제목',
        description: '',
        priority: 'medium',
        category: '개발',
        status: 'completed',
      );
      expect(adapter.calls.last.method, 'PUT');
      expect(adapter.calls.last.path, contains('a%2Fb'));
      expect(body(adapter.payloads.last)['status'], 'completed');
      expect(body(adapter.payloads.last)['dueDate'], isNull);
    },
  );

  test(
    '401, 403 and timeout are distinct and writes are not retried',
    () async {
      for (final status in [401, 403]) {
        final adapter = StubAdapter(
          (_, bytes) async =>
              response({'success': false, 'error': '거부'}, status),
        );
        final api = OchatApi(dio: Dio()..httpClientAdapter = adapter);
        await expectLater(
          api.deleteTodo('https://example.com', 'id'),
          throwsA(
            status == 401
                ? isA<ApiUnauthorizedException>()
                : isA<ApiForbiddenException>(),
          ),
        );
        expect(adapter.calls.length, 1);
        api.dispose();
      }
      final adapter = StubAdapter(
        (options, bytes) async => throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        ),
      );
      final api = OchatApi(dio: Dio()..httpClientAdapter = adapter);
      addTearDown(api.dispose);
      await expectLater(
        api.todos('https://example.com'),
        throwsA(isA<ApiConnectionException>()),
      );
    },
  );

  test(
    'screen and session cancellation terminate outstanding requests',
    () async {
      final pending = Completer<ResponseBody>();
      final adapter = StubAdapter((_, bytes) => pending.future);
      final api = OchatApi(dio: Dio()..httpClientAdapter = adapter);
      addTearDown(api.dispose);
      final token = CancelToken();
      final request = api.todos('https://example.com', cancelToken: token);
      final assertion = expectLater(
        request,
        throwsA(isA<ApiCancelledException>()),
      );
      await Future<void>.delayed(Duration.zero);
      token.cancel();
      await assertion;
      final second = api.request('https://example.com', '/api/health');
      final secondAssertion = expectLater(
        second,
        throwsA(isA<ApiCancelledException>()),
      );
      await Future<void>.delayed(Duration.zero);
      api.cancelPendingRequests();
      await secondAssertion;
      pending.complete(response({'success': true, 'todos': []}));
    },
  );

  test(
    'multipart upload keeps filenames and boundary through the adapter',
    () async {
      final adapter = StubAdapter(
        (_, bytes) async => response({'success': true}),
      );
      final api = OchatApi(dio: Dio()..httpClientAdapter = adapter);
      addTearDown(api.dispose);
      await api.uploadDriveFiles('https://example.com', [
        (name: 'test.txt', bytes: [65, 66]),
      ], folderId: 'folder');
      final request = adapter.calls.single;
      expect(
        request.headers['content-type'],
        contains('multipart/form-data; boundary='),
      );
      expect(
        utf8.decode(adapter.payloads.single),
        contains('filename="test.txt"'),
      );
      expect(request.sendTimeout, const Duration(minutes: 2));
    },
  );
}
