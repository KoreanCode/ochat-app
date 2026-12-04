import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/design/ochat_design.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/chat/chat_controller.dart';
import 'package:ochat_app/features/chat/chat_page.dart';
import 'package:ochat_app/features/files/share_page.dart';
import 'package:ochat_app/features/schedule/schedule_page.dart';
import 'package:ochat_app/core/widgets/ochat_switch.dart';
import 'package:ochat_app/features/chat/widgets/mention_text.dart';

class FakeApi extends OchatApi {
  final calls = <({String path, String method, Map<String, dynamic>? body})>[];
  bool manage = true;
  @override
  Future<Map<String, dynamic>> request(
    String serverUrl,
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    calls.add((path: path, method: method, body: body));
    return {
      'success': true,
      'item': {'id': 'system'},
      'mode': 'inherit',
      'canManage': manage,
      'canOwn': manage,
      'direct': [],
      'inherited': [],
    };
  }

  @override
  Future<List<OchatSchedule>> mySchedules(String url) async => [
    OchatSchedule(
      id: 'schedule',
      content: '팀 회의',
      scheduledAt: DateTime.now().copyWith(hour: 0, minute: 0),
      endAt: DateTime.now().copyWith(hour: 1, minute: 0),
      channelId: 'team',
      createdBy: 'me',
    ),
  ];
  @override
  Future<List<OchatMessage>> messages(String url, String id) async => [];
  @override
  Future<void> markChannelRead(String url, String id, String message) async {}
}

class FakeChat extends ChatController {
  FakeChat(super.session);
  @override
  List<OchatUser> get mentionUsers => const [
    OchatUser(username: 'admin', displayName: '관리자'),
  ];
  final sent = <String>[];
  @override
  bool send(String content, {List<OchatAttachment> attachments = const []}) {
    if (content.trim().isEmpty) return false;
    sent.add(content);
    return true;
  }
}

OchatSession session(FakeApi api) => OchatSession(api: api)
  ..serverUrl = 'http://localhost'
  ..user = const OchatUser(username: 'me', displayName: '나');
Widget wrap(Widget child) => ProviderScope(
  child: MaterialApp(
    theme: ochatTheme(),
    home: Scaffold(body: child),
  ),
);
void main() {
  testWidgets(
    'mention suggestion inserts username and preserves following text',
    (tester) async {
      final s = session(FakeApi());
      final chat = FakeChat(s)
        ..selectedChannel = const OchatChannel(id: 'team', name: '팀');
      await tester.pumpWidget(wrap(ChatPage(controller: chat, session: s)));
      await tester.enterText(find.byType(TextField), '안녕 @ad');
      await tester.pump();
      await tester.tap(find.text('관리자'));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '안녕 @admin ',
      );
      await tester.pumpWidget(const SizedBox());
      chat.dispose();
      s.dispose();
    },
  );
  testWidgets('long message can expand and collapse', (tester) async {
    await tester.pumpWidget(
      wrap(
        ExpandableMentionText(
          text: List.filled(12, '긴 메시지').join('\n'),
          users: const [],
        ),
      ),
    );
    expect(find.text('더 보기'), findsOneWidget);
    await tester.tap(find.text('더 보기'));
    await tester.pump();
    expect(find.text('접기'), findsOneWidget);
    await tester.tap(find.text('접기'));
    await tester.pump();
    expect(find.text('더 보기'), findsOneWidget);
  });
  testWidgets(
    'mention renders nickname without changing transmitted username',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          const MentionText(
            text: '안녕 @admin',
            users: [OchatUser(username: 'admin', displayName: '관리자')],
          ),
        ),
      );
      // 멘션은 강조 칩(WidgetSpan)으로 따로 그려지므로 칩 안의 닉네임을 확인한다.
      expect(find.text('@관리자'), findsOneWidget);
      expect(find.text('@admin'), findsNothing);
    },
  );
  testWidgets('attachment draft can be removed before sending', (tester) async {
    final s = session(FakeApi());
    final chat = FakeChat(s)
      ..selectedChannel = const OchatChannel(id: 'team', name: '팀')
      ..draftAttachments = [
        OchatAttachment.fromJson({'id': 'a', 'filename': 'draft.pdf'}),
      ];
    await tester.pumpWidget(wrap(ChatPage(controller: chat, session: s)));
    expect(find.text('draft.pdf'), findsOneWidget);
    expect(chat.sent, isEmpty);
    tester.widget<InputChip>(find.byType(InputChip).first).onDeleted!();
    await tester.pump();
    expect(find.text('draft.pdf'), findsNothing);
    expect(chat.sent, isEmpty);
    await tester.pumpWidget(const SizedBox());
    chat.dispose();
    s.dispose();
  });
  testWidgets('composer starts in one compact line and newline does not send', (
    tester,
  ) async {
    final s = session(FakeApi());
    final chat = FakeChat(s)
      ..selectedChannel = const OchatChannel(id: 'team', name: '팀');
    await tester.pumpWidget(wrap(ChatPage(controller: chat, session: s)));
    final field = find.byType(TextField);
    expect(tester.getSize(field).height, lessThanOrEqualTo(48));
    await tester.enterText(field, '첫 줄\n둘째 줄');
    await tester.testTextInput.receiveAction(TextInputAction.newline);
    await tester.pump();
    expect(chat.sent, isEmpty);
    await tester.tap(find.byTooltip('메시지 보내기'));
    await tester.pump();
    expect(chat.sent.single, '첫 줄\n둘째 줄');
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    await tester.pumpWidget(const SizedBox());
    chat.dispose();
    s.dispose();
  });
  testWidgets('opening an already loaded channel scrolls to newest message', (
    tester,
  ) async {
    final s = session(FakeApi());
    final chat = FakeChat(s)
      ..selectedChannel = const OchatChannel(id: 'team', name: '팀')
      ..messages = List.generate(
        50,
        (i) => OchatMessage(
          id: '$i',
          channelId: 'team',
          authorUsername: 'them',
          authorDisplayName: '동료',
          content: '메시지 $i',
          createdAt: DateTime(2026, 1, 1).add(Duration(minutes: i)),
        ),
      );
    await tester.pumpWidget(wrap(ChatPage(controller: chat, session: s)));
    await tester.pumpAndSettle();
    expect(find.text('메시지 49'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    chat.dispose();
    s.dispose();
  });
  testWidgets('system folder sharing updates general access through API', (
    tester,
  ) async {
    final api = FakeApi();
    final s = session(api);
    await tester.pumpWidget(
      wrap(SharePage(session: s, type: 'folder', id: 'system', name: '회사 공용')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('초대된 사람만').last);
    await tester.pumpAndSettle();
    expect(
      api.calls.any(
        (c) =>
            c.path == '/api/drive/items/folder/system/general-access' &&
            c.method == 'PUT' &&
            c.body?['mode'] == 'restricted',
      ),
      isTrue,
    );
  });
  testWidgets('viewer cannot change shared folder access', (tester) async {
    final api = FakeApi()..manage = false;
    await tester.pumpWidget(
      wrap(
        SharePage(
          session: session(api),
          type: 'folder',
          id: 'system',
          name: '회사 공용',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<DropdownButton<String>>(find.byType(DropdownButton<String>))
          .onChanged,
      isNull,
    );
  });
  testWidgets('schedule detail opens its own linked channel', (tester) async {
    final s = session(FakeApi());
    final chat = FakeChat(s);
    String? opened;
    await tester.pumpWidget(
      wrap(
        SchedulePage(
          session: s,
          chat: chat,
          onOpenChannel: (id) async {
            opened = id;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('팀 회의').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('연결 채널로 이동'));
    await tester.pumpAndSettle();
    expect(opened, 'team');
  });
  testWidgets('switch has compact visual with 44px touch height', (
    tester,
  ) async {
    bool value = false;
    await tester.pumpWidget(
      wrap(OchatSwitch(value: false, onChanged: (v) => value = v)),
    );
    expect(tester.getSize(find.byType(OchatSwitch)), const Size(50, 44));
    await tester.tap(find.byType(OchatSwitch));
    expect(value, isTrue);
  });
}
