import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/features/chat/chat_page.dart';
import 'support/chat_harness.dart';

void main() {
  testWidgets('channel list page fills the screen without a drawer', (
    tester,
  ) async {
    final h = ChatHarness();
    h.api.channelList = [const OchatChannel(id: 'general', name: '일반')];
    await h.directoryVm.refreshChannels();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          home: Scaffold(
            body: ChannelDrawer(
              asPage: true,
              session: h.session,
              onClose: () {},
              onOpenSettings: () {},
              onOpenFiles: () {},
            ),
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
    h.dispose();
  });
}
