import 'package:dio/dio.dart';
import '../../../core/api/ochat_api.dart';
import '../../../core/models/ochat_models.dart';
import '../domain/todo_repository.dart';

class ApiTodoRepository implements TodoRepository {
  ApiTodoRepository({required this.api, required this.serverUrl});
  final OchatApi api;
  final String serverUrl;
  final _cancelToken = CancelToken();

  @override
  Future<List<OchatTodo>> load() =>
      api.todos(serverUrl, cancelToken: _cancelToken);
  @override
  Future<OchatTodo> save(TodoDraft draft) => api.saveTodo(
    serverUrl,
    id: draft.id,
    title: draft.title.trim(),
    description: draft.description.trim(),
    priority: draft.priority,
    category: draft.category,
    dueDate: draft.dueDate,
    status: draft.status,
    cancelToken: _cancelToken,
  );
  @override
  Future<void> delete(String id) =>
      api.deleteTodo(serverUrl, id, cancelToken: _cancelToken);
  @override
  void dispose() => _cancelToken.cancel('todo scope disposed');
}
