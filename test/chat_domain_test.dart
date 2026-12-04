import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/features/chat/domain/message_merge.dart';
import 'package:ochat_app/features/chat/domain/send_tracker.dart';

OchatMessage message(
  String id,
  int minute, {
  String? tempId,
  String? content,
}) => OchatMessage(
  id: id,
  channelId: 'room',
  authorUsername: 'me',
  authorDisplayName: '나',
  content: content ?? id,
  createdAt: DateTime.utc(2026, 1, 1, 0, minute),
  clientTempId: tempId,
);

void main() {
  test('merge replaces same id, drops confirmed pending and sorts by time', () {
    final merged = mergeMessages(
      [
        message('b', 2),
        message('local-t1', 5, tempId: 't1'),
        message('local-t2', 6, tempId: 't2'),
      ],
      [
        message('a', 1),
        message('b', 2, content: '수정됨'),
        message('server', 3, tempId: 't1'),
      ],
    );
    expect(merged.map((m) => m.id), ['a', 'b', 'server', 'local-t2']);
    expect(merged[1].content, '수정됨');
    expect(merged.last.isLocal, isTrue);
    expect(merged.first.isLocal, isFalse);
  });

  test('attachment mime type falls back to a generic file', () {
    expect(attachmentMimeType('JPG'), 'image/jpeg');
    expect(attachmentMimeType('pdf'), 'application/pdf');
    expect(attachmentMimeType('hwp'), 'application/octet-stream');
    expect(attachmentMimeType(null), 'application/octet-stream');
  });

  testWidgets('send tracker times out once and ignores superseded attempts', (
    tester,
  ) async {
    final tracker = SendTracker(timeout: const Duration(seconds: 15));
    addTearDown(tracker.dispose);
    var timeouts = 0;
    final first = tracker.begin('t1', () => timeouts++);
    await tester.pump(const Duration(seconds: 10));
    // 재전송하면 이전 시도는 무효가 되고 제한 시간도 다시 잰다.
    final second = tracker.begin('t1', () => timeouts++);
    expect(tracker.isCurrent('t1', first), isFalse);
    expect(tracker.isCurrent('t1', second), isTrue);
    await tester.pump(const Duration(seconds: 10));
    expect(timeouts, 0);
    await tester.pump(const Duration(seconds: 5));
    expect(timeouts, 1);

    tracker.begin('t2', () => timeouts++);
    tracker.answered('t2');
    tracker.begin('t3', () => timeouts++);
    tracker.confirm(['t3']);
    await tester.pump(const Duration(seconds: 30));
    expect(timeouts, 1);
  });
}
