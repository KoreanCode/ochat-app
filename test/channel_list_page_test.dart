import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/chat/chat_controller.dart';
import 'package:ochat_app/features/chat/chat_page.dart';

void main() {
  testWidgets('channel list page fills the screen without a drawer', (
    tester,
  ) async {
    final session = OchatSession();
    final chat = ChatController(session)
      ..channels = [const OchatChannel(id: 'general', name: '일반')];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChannelDrawer(
            asPage: true,
            controller: chat,
            onClose: () {},
            onOpenSettings: () {},
            onOpenFiles: () {},
          ),
        ),
      ),
    );
    expect(find.byType(Drawer), findsNothing);
    expect(find.text('일반'), findsOneWidget);
    final row = find.ancestor(
      of: find.text('일반'),
      matching: find.byType(ListTile),
    );
    expect(
      tester.getSize(row).width,
      tester.getSize(find.byType(Scaffold)).width,
    );
    await tester.pumpWidget(const SizedBox());
    chat.dispose();
    session.dispose();
  });
}
