import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/todo/presentation/todo_view_model.dart';
import 'todo_view_model_test.dart' show item;

class ScopeApi extends OchatApi {
  final urls = <String>[];
  final tokens = <CancelToken>[];
  Completer<List<OchatTodo>>? oldRequest;
  @override
  Future<List<OchatTodo>> todos(String url, {CancelToken? cancelToken}) async {
    urls.add(url);
    if (cancelToken != null) tokens.add(cancelToken);
    if (url == 'https://old.example.com' && oldRequest != null) {
      return oldRequest!.future;
    }
    return [item(url)];
  }
}

void main() {
  test(
    'session changes dispose old repository and replace visible data',
    () async {
      final api = ScopeApi();
      final session = OchatSession(api: api)
        ..serverUrl = 'https://old.example.com'
        ..user = const OchatUser(username: 'me', displayName: '나');
      final container = ProviderContainer();
      final subscription = container.listen(
        todoViewModelProvider(session),
        (_, _) {},
      );
      addTearDown(() {
        subscription.close();
        container.dispose();
        session.dispose();
      });
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(todoViewModelProvider(session)).todos.single.id,
        'https://old.example.com',
      );
      api.oldRequest = Completer();
      final oldLoad = container
          .read(todoViewModelProvider(session).notifier)
          .refresh();
      final oldToken = api.tokens.last;
      session.serverUrl = 'https://new.example.com';
      session.revision++;
      session.updateUser(
        const OchatUser(username: 'other', displayName: '다른 사용자'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(oldToken.isCancelled, true);
      expect(
        container.read(todoViewModelProvider(session)).todos.single.id,
        'https://new.example.com',
      );
      api.oldRequest!.complete([item('late-old-data')]);
      await oldLoad;
      expect(
        container.read(todoViewModelProvider(session)).todos.single.id,
        'https://new.example.com',
      );
    },
  );

  test(
    'appearance and same-user heartbeat preserve filters without reloading',
    () async {
      final api = ScopeApi();
      final session = OchatSession(api: api)
        ..serverUrl = 'https://old.example.com'
        ..user = const OchatUser(username: 'me', displayName: '나');
      final container = ProviderContainer();
      final subscription = container.listen(
        todoViewModelProvider(session),
        (_, _) {},
      );
      addTearDown(() {
        subscription.close();
        container.dispose();
        session.dispose();
      });
      await Future<void>.delayed(Duration.zero);
      container.read(todoViewModelProvider(session).notifier).search('검색어');
      session.updateUser(
        const OchatUser(username: 'me', displayName: '변경된 이름'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(api.urls.length, 1);
      expect(container.read(todoViewModelProvider(session)).query, '검색어');
    },
  );
}
