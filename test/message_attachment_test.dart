import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/design/ochat_design.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/chat/widgets/message_attachment.dart';

// 1x1 투명 PNG.
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class DownloadApi extends OchatApi {
  final downloads = <String>[];
  bool fail = false;
  @override
  Future<List<int>> download(
    String serverUrl,
    String urlOrPath, {
    String? fallbackPath,
  }) async {
    downloads.add(urlOrPath);
    if (fail) throw const ApiException('실패');
    return png;
  }
}

Widget wrap(OchatSession session, OchatAttachment attachment) => MaterialApp(
  theme: ochatTheme(),
  home: Scaffold(
    body: MessageAttachmentTile(attachment: attachment, session: session),
  ),
);

OchatAttachment attachment(String name, String url, [String mimeType = '']) =>
    OchatAttachment(filename: name, url: url, mimeType: mimeType, size: 1);

void main() {
  late DownloadApi api;
  late OchatSession session;
  setUp(() {
    api = DownloadApi();
    session = OchatSession(api: api)..serverUrl = 'https://test.invalid';
  });
  tearDown(() => session.dispose());

  testWidgets('image attachment shows an inline preview', (tester) async {
    await tester.pumpWidget(
      wrap(session, attachment('photo.png', 'api/files/p1', 'image/png')),
    );
    await tester.pumpAndSettle();
    expect(api.downloads, ['/api/files/p1']);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('photo.png'), findsNothing);
  });

  testWidgets('image type is inferred from the file name', (tester) async {
    await tester.pumpWidget(
      wrap(session, attachment('scan.JPG', '/api/files/p2')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('other files are shown by name without downloading', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        session,
        attachment('report.pdf', '/api/files/d1', 'application/pdf'),
      ),
    );
    await tester.pumpAndSettle();
    expect(api.downloads, isEmpty);
    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('failed preview falls back to the file name', (tester) async {
    api.fail = true;
    await tester.pumpWidget(
      wrap(session, attachment('broken.png', '/api/files/p3', 'image/png')),
    );
    await tester.pumpAndSettle();
    expect(find.text('broken.png'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });
}
