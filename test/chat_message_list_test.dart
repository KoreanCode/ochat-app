import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/features/chat/widgets/chat_message_list.dart';

Widget screen({String? unread, int count = 100}) => MaterialApp(
  home: Scaffold(
    body: ChatMessageList(
      messageIds: List.generate(count, (i) => '$i'),
      unreadMessageId: unread,
      itemBuilder: (_, i) => SizedBox(height: 80, child: Text('message $i')),
    ),
  ),
);

void main() {
  testWidgets('Short conversations start at the top and grow downward', (
    tester,
  ) async {
    await tester.pumpWidget(screen(count: 2));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('message 0')).dy, closeTo(12, 1));
    expect(tester.getTopLeft(find.text('message 1')).dy, closeTo(92, 1));
    await tester.pumpWidget(screen(count: 3));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('message 0')).dy, closeTo(12, 1));
    expect(tester.getTopLeft(find.text('message 2')).dy, closeTo(172, 1));
    expect(find.byTooltip('최신 메시지로 이동'), findsNothing);
  });
  for (final unread in <String?>[null, '5']) {
    testWidgets('auto pages at oldest edge and preserves position: $unread', (
      tester,
    ) async {
      var ids = List.generate(30, (i) => '$i');
      var calls = 0;
      Widget page() => MaterialApp(
        home: Scaffold(
          body: ChatMessageList(
            messageIds: ids,
            unreadMessageId: unread,
            hasOlder: true,
            onLoadOlder: () async {
              calls++;
            },
            itemBuilder: (_, i) =>
                SizedBox(height: 80, child: Text('id ${ids[i]}')),
          ),
        ),
      );
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      expect(calls, 0);
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      scroll.position.jumpTo(
        unread == null
            ? scroll.position.maxScrollExtent
            : scroll.position.minScrollExtent,
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
      final before = tester.getTopLeft(find.text('id 0')).dy;
      ids = [...List.generate(10, (i) => '${i - 10}'), ...ids];
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('id 0')).dy, closeTo(before, 1));
      expect(calls, 1);
    });
  }
  testWidgets('only the actual latest viewport reports read eligibility', (
    tester,
  ) async {
    final states = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatMessageList(
            messageIds: List.generate(100, (i) => '$i'),
            unreadMessageId: '35',
            onAtLatestChanged: states.add,
            itemBuilder: (_, i) =>
                SizedBox(height: 80, child: Text('message $i')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(states.last, false);
    await tester.tap(find.byTooltip('최신 메시지로 이동'));
    await tester.pumpAndSettle();
    expect(states.last, true);
  });
  testWidgets('No unread: opens latest, button returns to latest', (
    tester,
  ) async {
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    expect(find.text('message 99'), findsOneWidget);
    expect(find.byTooltip('최신 메시지로 이동'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.byTooltip('최신 메시지로 이동'), findsOneWidget);
    await tester.tap(find.byTooltip('최신 메시지로 이동'));
    await tester.pumpAndSettle();
    expect(find.text('message 99'), findsOneWidget);
    expect(find.byTooltip('최신 메시지로 이동'), findsNothing);
  });

  testWidgets('Unread: opens exact anchor and can reach latest', (
    tester,
  ) async {
    await tester.pumpWidget(screen(unread: '35'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('message 35')).dy, closeTo(0, 1));
    expect(find.byTooltip('최신 메시지로 이동'), findsOneWidget);
    await tester.tap(find.byTooltip('최신 메시지로 이동'));
    await tester.pumpAndSettle();
    expect(find.text('message 99'), findsOneWidget);
    expect(find.byTooltip('최신 메시지로 이동'), findsNothing);
  });

  testWidgets('New arrival does not move a reader away from unread', (
    tester,
  ) async {
    await tester.pumpWidget(screen(unread: '35'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(screen(unread: '35', count: 101));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('message 35')).dy, closeTo(0, 1));
  });
}
