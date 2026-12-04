import '../../../core/models/ochat_models.dart';

/// 화면에만 있는 전송 대기 메시지의 id 접두사.
const localMessagePrefix = 'local-';

extension LocalMessage on OchatMessage {
  /// 서버가 아직 확정하지 않은 메시지.
  bool get isLocal => id.startsWith(localMessagePrefix);
}

/// [incoming]에 실린 clientTempId. 서버가 확정한 전송 건을 뜻한다.
Set<String> confirmedTempIds(Iterable<OchatMessage> incoming) =>
    incoming.map((message) => message.clientTempId).whereType<String>().toSet();

/// 기존 목록에 새로 받은 메시지를 합친다.
///
/// 같은 id는 새 값으로 바꾸고, 서버가 확정한 전송 건의 대기 메시지는 지운다.
/// 결과는 작성 시각 순서다.
List<OchatMessage> mergeMessages(
  List<OchatMessage> existing,
  List<OchatMessage> incoming,
) {
  final confirmed = confirmedTempIds(incoming);
  final byId = <String, OchatMessage>{
    for (final message in existing)
      if (message.clientTempId == null ||
          !confirmed.contains(message.clientTempId))
        message.id: message,
  };
  for (final message in incoming) {
    byId[message.id] = message;
  }
  return byId.values.toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
}

/// 메시지 하나에 붙일 수 있는 첨부 개수. 서버의 MAX_FILES_PER_MESSAGE와 같다.
const maxAttachmentsPerMessage = 5;

/// 채팅 첨부 업로드에 쓰는 MIME 형식. 모르는 확장자는 일반 파일로 보낸다.
String attachmentMimeType(String? extension) =>
    switch (extension?.toLowerCase()) {
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      'pdf' => 'application/pdf',
      _ => 'application/octet-stream',
    };
