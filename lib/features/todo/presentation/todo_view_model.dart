import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/ochat_api.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_providers.dart';
import '../data/api_todo_repository.dart';
import '../domain/todo_repository.dart';

final todoRepositoryProvider = Provider.autoDispose
    .family<TodoRepository, OchatSession>((ref, session) {
      final identity = ref.watch(sessionIdentityProvider(session));
      final repository = ApiTodoRepository(
        api: session.api,
        serverUrl: identity.serverUrl ?? '',
      );
      ref.onDispose(repository.dispose);
      return repository;
    });

final todoViewModelProvider = NotifierProvider.autoDispose
    .family<TodoViewModel, TodoState, OchatSession>(TodoViewModel.new);

class TodoState {
  const TodoState({
    this.todos = const [],
    this.loading = true,
    this.saving = false,
    this.busyIds = const {},
    this.error,
    this.filter = 'all',
    this.priority = 'all',
    this.category = 'all',
    this.query = '',
    this.filtersOpen = false,
  });
  final List<OchatTodo> todos;
  final bool loading;
  final bool saving;
  final Set<String> busyIds;
  final String? error;
  final String filter;
  final String priority;
  final String category;
  final String query;
  final bool filtersOpen;
  List<OchatTodo> get visible =>
      todos.where((todo) {
        if (filter == 'active' && todo.completed) return false;
        if (filter == 'completed' && !todo.completed) return false;
        if (priority != 'all' && todo.priority != priority) return false;
        if (category != 'all' && todo.category != category) return false;
        return query.isEmpty ||
            todo.title.toLowerCase().contains(query.toLowerCase());
      }).toList()..sort(
        (a, b) => a.completed == b.completed
            ? (a.dueDate ?? DateTime(9999)).compareTo(
                b.dueDate ?? DateTime(9999),
              )
            : (a.completed ? 1 : -1),
      );

  TodoState copyWith({
    List<OchatTodo>? todos,
    bool? loading,
    bool? saving,
    Set<String>? busyIds,
    String? error,
    bool clearError = false,
    String? filter,
    String? priority,
    String? category,
    String? query,
    bool? filtersOpen,
  }) => TodoState(
    todos: todos ?? this.todos,
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    busyIds: busyIds ?? this.busyIds,
    error: clearError ? null : error ?? this.error,
    filter: filter ?? this.filter,
    priority: priority ?? this.priority,
    category: category ?? this.category,
    query: query ?? this.query,
    filtersOpen: filtersOpen ?? this.filtersOpen,
  );
}

class TodoViewModel extends AutoDisposeFamilyNotifier<TodoState, OchatSession> {
  late TodoRepository _repository;
  bool _alive = false;
  int _generation = 0;
  int _loadVersion = 0;
  int _dataVersion = 0;
  late SessionIdentity _identity;

  @override
  TodoState build(OchatSession session) {
    _repository = ref.watch(todoRepositoryProvider(session));
    _identity = sessionIdentity(session);
    _alive = true;
    final generation = ++_generation;
    ref.onDispose(() {
      _alive = false;
      _generation++;
    });
    scheduleMicrotask(() {
      if (_current(generation)) unawaited(refresh());
    });
    return const TodoState();
  }

  bool _current(int generation) =>
      _alive && generation == _generation && sessionIdentity(arg) == _identity;
  void filterBy(String value) => state = state.copyWith(filter: value);
  void prioritize(String value) => state = state.copyWith(priority: value);
  void categorize(String value) => state = state.copyWith(category: value);
  void search(String value) => state = state.copyWith(query: value.trim());
  void toggleFilters() =>
      state = state.copyWith(filtersOpen: !state.filtersOpen);

  Future<void> refresh() async {
    final generation = _generation;
    final version = ++_loadVersion;
    final dataVersion = _dataVersion;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final todos = await _repository.load();
      if (_current(generation) &&
          version == _loadVersion &&
          dataVersion == _dataVersion) {
        state = state.copyWith(todos: List.unmodifiable(todos));
      }
    } catch (error) {
      if (_current(generation) && version == _loadVersion) {
        await _failure(error);
      }
    } finally {
      if (_current(generation) && version == _loadVersion) {
        state = state.copyWith(loading: false);
      }
    }
  }

  Future<OchatTodo?> save(TodoDraft draft) async {
    if (state.saving ||
        (draft.id != null && state.busyIds.contains(draft.id))) {
      return null;
    }
    if (draft.title.trim().isEmpty) throw const ApiException('할 일 제목을 입력해주세요.');
    final generation = _generation;
    state = state.copyWith(
      saving: true,
      clearError: true,
      busyIds: {...state.busyIds, if (draft.id != null) draft.id!},
    );
    try {
      final saved = await _repository.save(draft);
      if (!_current(generation)) return null;
      _dataVersion++;
      state = state.copyWith(
        todos: List.unmodifiable([
          if (!state.todos.any((item) => item.id == saved.id)) saved,
          for (final item in state.todos)
            if (item.id == saved.id) saved else item,
        ]),
      );
      return saved;
    } catch (error) {
      if (!_current(generation) || error is ApiCancelledException) return null;
      await _failure(error);
      if (error is ApiUnauthorizedException) return null;
      throw error is ApiException
          ? error
          : const ApiException('할 일을 저장하지 못했습니다. 다시 시도해주세요.');
    } finally {
      if (_current(generation)) {
        state = state.copyWith(
          saving: false,
          busyIds: {...state.busyIds}..remove(draft.id),
        );
      }
    }
  }

  Future<void> toggle(OchatTodo todo) async {
    try {
      await save(
        TodoDraft.fromTodo(
          todo,
          status: todo.completed ? 'active' : 'completed',
        ),
      );
    } on ApiException {
      /* Error is already available in state. */
    }
  }

  Future<void> delete(OchatTodo todo) async {
    if (state.busyIds.contains(todo.id)) return;
    final generation = _generation;
    state = state.copyWith(
      busyIds: {...state.busyIds, todo.id},
      clearError: true,
    );
    try {
      await _repository.delete(todo.id);
      if (!_current(generation)) return;
      _dataVersion++;
      state = state.copyWith(
        todos: List.unmodifiable(
          state.todos.where((item) => item.id != todo.id),
        ),
      );
    } catch (error) {
      if (_current(generation)) await _failure(error);
    } finally {
      if (_current(generation)) {
        state = state.copyWith(busyIds: {...state.busyIds}..remove(todo.id));
      }
    }
  }

  Future<void> _failure(Object error) async {
    if (error is ApiCancelledException) return;
    if (error is ApiUnauthorizedException) {
      await arg.logout();
      return;
    }
    state = state.copyWith(
      error: error is ApiException
          ? error.message
          : '할 일을 불러오지 못했습니다. 다시 시도해주세요.',
    );
  }
}
