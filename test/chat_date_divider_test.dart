import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/design/ochat_design.dart';
import 'package:ochat_app/features/chat/widgets/chat_date_divider.dart';

void main() {
  test('only the first loaded message and a new local day start a date', () {
    final first = DateTime(2026, 10, 13, 9);
    final sameDay = DateTime(2026, 10, 13, 23, 59);
    final nextDay = DateTime(2026, 10, 14);

    expect(startsNewChatDay(first, null), isTrue);
    expect(startsNewChatDay(sameDay, first), isFalse);
    expect(startsNewChatDay(nextDay, sameDay), isTrue);
    expect(formatChatDay(first), '2026년 10월 13일 화요일');
  });

  testWidgets('date divider displays the day between two lines', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ochatTheme(),
        home: Scaffold(body: ChatDateDivider(date: DateTime(2026, 10, 13))),
      ),
    );

    expect(find.text('2026년 10월 13일 화요일'), findsOneWidget);
    expect(find.byType(Divider), findsNWidgets(2));
  });
}
