import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/todo/domain/todo_repository.dart';
import 'package:ochat_app/features/todo/presentation/todo_view_model.dart';

OchatTodo item(
  String id, {
  String title = '할 일',
  String status = 'active',
  String priority = 'medium',
  String category = '개발',
  DateTime? dueDate,
}) => OchatTodo(
  id: id,
  title: title,
  description: '',
  priority: priority,
  status: status,
  category: category,
  dueDate: dueDate,
);

class FakeTodoRepository implements TodoRepository {
  List<OchatTodo> items = [item('a')];
  Object? error;
  Completer<List<OchatTodo>>? pendingLoad;
  Completer<OchatTodo>? pendingSave;
  int saves = 0;
  int deletes = 0;
  bool disposed = false;
  @override
  Future<List<OchatTodo>> load() async {
    if (error != null) throw error!;
    return pendingLoad?.future ?? List.of(items);
  }

  @override
  Future<OchatTodo> save(TodoDraft draft) async {
    saves++;
    if (error != null) throw error!;
    return pendingSave?.future ??
        item(
          draft.id ?? 'new',
          title: draft.title,
          status: draft.status,
          category: draft.category,
          priority: draft.priority,
          dueDate: draft.dueDate,
        );
  }

  @override
  Future<void> delete(String id) async {
    deletes++;
    if (error != null) throw error!;
  }

  @override
  void dispose() {
    disposed = true;
  }
}

const draft = TodoDraft(
  title: '새 할 일',
  description: '',
  priority: 'medium',
  category: '개발',
);

void main() {
  late OchatSession session;
  late FakeTodoRepository repository;
  late ProviderContainer container;
  late ProviderSubscription<TodoState> subscription;
  late TodoViewModel viewModel;
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() async {
    session = OchatSession()
      ..serverUrl = 'http://localhost'
      ..user = const OchatUser(username: 'me', displayName: '나');
    repository = FakeTodoRepository();
    container = ProviderContainer(
      overrides: [
        todoRepositoryProvider(session).overrideWith((ref) {
          ref.onDispose(repository.dispose);
          return repository;
        }),
      ],
    );
    subscription = container.listen(todoViewModelProvider(session), (_, _) {});
    viewModel = container.read(todoViewModelProvider(session).notifier);
    await settle();
  });
  tearDown(() {
    subscription.close();
    container.dispose();
    session.dispose();
  });

  TodoState state() => container.read(todoViewModelProvider(session));

  test(
    'loads and updates list through create, edit, complete and delete',
    () async {
      expect(state().todos.single.id, 'a');
      expect(state().loading, false);
      final created = await viewModel.save(draft);
      expect(state().todos.length, 2);
      await viewModel.save(
        TodoDraft(
          id: created!.id,
          title: '수정',
          description: '',
          priority: 'high',
          category: 'QA',
        ),
      );
      expect(state().todos.first.title, '수정');
      await viewModel.toggle(state().todos.first);
      expect(state().todos.first.completed, true);
      await viewModel.toggle(state().todos.first);
      expect(state().todos.first.completed, false);
      await viewModel.delete(state().todos.first);
      expect(state().todos.single.id, 'a');
    },
  );

  test('filters combine and completed tasks are sorted last', () async {
    repository.items = [
      item('a', title: '디자인', status: 'completed'),
      item('b', title: 'API', priority: 'high', category: 'QA'),
    ];
    await viewModel.refresh();
    expect(state().visible.first.id, 'b');
    viewModel.filterBy('active');
    viewModel.prioritize('high');
    viewModel.categorize('QA');
    viewModel.search(' api ');
    expect(state().visible.single.id, 'b');
    viewModel.filterBy('completed');
    expect(state().visible, isEmpty);
  });

  test(
    'save locks reject duplicate submit until first request completes',
    () async {
      repository.pendingSave = Completer();
      final first = viewModel.save(draft);
      expect(state().saving, true);
      expect(await viewModel.save(draft), isNull);
      expect(repository.saves, 1);
      repository.pendingSave!.complete(item('new'));
      await first;
      expect(state().saving, false);
    },
  );

  test('validation does not send empty titles', () async {
    await expectLater(
      viewModel.save(
        const TodoDraft(
          title: ' ',
          description: '',
          priority: 'medium',
          category: '개발',
        ),
      ),
      throwsA(isA<ApiException>()),
    );
    expect(repository.saves, 0);
  });

  test('save and delete failure preserve data and permit retry', () async {
    repository.error = const ApiForbiddenException('권한이 없습니다.');
    await expectLater(
      viewModel.save(draft),
      throwsA(isA<ApiForbiddenException>()),
    );
    await viewModel.delete(state().todos.single);
    expect(state().todos.single.id, 'a');
    expect(state().error, '권한이 없습니다.');
    expect(session.user, isNotNull);
    expect(state().saving, false);
    expect(state().busyIds, isEmpty);
    repository.error = null;
    await viewModel.save(draft);
    expect(state().todos.length, 2);
    expect(state().error, isNull);
  });

  test('offline reload retains previous data and refresh recovers', () async {
    repository.error = const ApiConnectionException();
    await viewModel.refresh();
    expect(state().todos, isNotEmpty);
    expect(state().error, isNotNull);
    expect(session.user, isNotNull);
    repository.error = null;
    await viewModel.refresh();
    expect(state().error, isNull);
  });

  test('older reload cannot erase a successful save', () async {
    repository.pendingLoad = Completer();
    final reload = viewModel.refresh();
    await viewModel.save(draft);
    repository.pendingLoad!.complete([item('a')]);
    await reload;
    expect(state().todos.any((todo) => todo.id == 'new'), true);
  });

  test('responses after a session boundary are ignored', () async {
    repository.pendingSave = Completer();
    final save = viewModel.save(draft);
    session.revision++;
    repository.pendingSave!.complete(item('other'));
    expect(await save, isNull);
    expect(state().todos.any((todo) => todo.id == 'other'), false);
  });

  test('disposal drops late responses and releases repository', () async {
    repository.pendingSave = Completer();
    final save = viewModel.save(draft);
    subscription.close();
    await settle();
    expect(repository.disposed, true);
    repository.pendingSave!.complete(item('late'));
    expect(await save, isNull);
  });
}
