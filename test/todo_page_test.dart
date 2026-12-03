import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/design/ochat_design.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/todo/presentation/todo_sheets.dart';
import 'package:ochat_app/features/todo/presentation/todo_view_model.dart';
import 'package:ochat_app/features/todo/todo_page.dart';
import 'todo_view_model_test.dart' show FakeTodoRepository, item;

Widget wrap(
  OchatSession session,
  FakeTodoRepository repository, {
  ThemeData? theme,
}) => ProviderScope(
  overrides: [
    todoRepositoryProvider(session).overrideWith((ref) => repository),
  ],
  child: MaterialApp(
    theme: theme ?? ochatTheme(),
    locale: const Locale('ko', 'KR'),
    supportedLocales: const [Locale('ko', 'KR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: TodoPage(session: session)),
  ),
);

void main() {
  testWidgets('existing detail, filters and completion UI use ViewModel data', (
    tester,
  ) async {
    final session = OchatSession()..serverUrl = 'https://example.com';
    addTearDown(session.dispose);
    final repository = FakeTodoRepository()
      ..items = [item('a', title: '기존 할 일')];
    await tester.pumpWidget(wrap(session, repository));
    await tester.pumpAndSettle();
    expect(find.text('기존 할 일'), findsOneWidget);
    await tester.tap(find.text('기존 할 일'));
    await tester.pumpAndSettle();
    expect(find.byType(TodoDetailSheet), findsOneWidget);
    expect(find.text('카테고리'), findsOneWidget);
    await tester.tap(find.text('완료 처리'));
    await tester.pumpAndSettle();
    expect(repository.saves, 1);
    final icon = tester.widget<Icon>(find.byIcon(Icons.check_circle));
    expect(icon.color, OchatColor.primary);
    await tester.tap(find.byIcon(Icons.filter_alt_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('진행 중'));
    await tester.pumpAndSettle();
    expect(find.text('기존 할 일'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('editor error is visible inside sheet and retry updates list', (
    tester,
  ) async {
    final session = OchatSession()..serverUrl = 'https://example.com';
    addTearDown(session.dispose);
    final repository = FakeTodoRepository();
    await tester.pumpWidget(wrap(session, repository));
    await tester.pumpAndSettle();
    await tester.tap(find.text('할 일 추가'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '할 일 제목'), '새 할 일');
    repository.error = const ApiException('저장 실패');
    await tester.ensureVisible(find.text('추가'));
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(TodoEditor),
        matching: find.text('저장 실패'),
      ),
      findsOneWidget,
    );
    repository.error = null;
    await tester.ensureVisible(find.text('추가'));
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();
    expect(find.byType(TodoEditor), findsNothing);
    expect(find.text('새 할 일'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('empty and failed lists remain refreshable', (tester) async {
    final session = OchatSession()..serverUrl = 'https://example.com';
    addTearDown(session.dispose);
    final repository = FakeTodoRepository()
      ..error = const ApiConnectionException();
    await tester.pumpWidget(wrap(session, repository));
    await tester.pumpAndSettle();
    expect(find.textContaining('서버에 연결할 수 없습니다.'), findsOneWidget);
    repository.error = null;
    repository.items = [];
    await tester.tap(find.text('새로고침').first);
    await tester.pumpAndSettle();
    expect(find.text('표시할 할 일이 없습니다.'), findsOneWidget);
    expect(find.text('새로고침'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('light theme, narrow screen and keyboard keep editor reachable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = OchatSession()..serverUrl = 'https://example.com';
    addTearDown(session.dispose);
    await tester.pumpWidget(
      wrap(session, FakeTodoRepository(), theme: ochatLightTheme()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('할 일 추가'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('추가'));
    await tester.pumpAndSettle();
    expect(find.text('추가').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
