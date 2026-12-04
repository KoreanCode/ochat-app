/// 메시지 본문을 서식 단위로 나눈 조각.
enum MessageTokenKind { text, bold, code, link, mention }

class MessageToken {
  const MessageToken(this.kind, this.text, {this.href});
  final MessageTokenKind kind;

  /// 화면에 보일 글자. 굵게와 코드는 표시 기호(`**`, 백틱 3개)를 뺀 값이고,
  /// 멘션은 `@`를 뺀 username이다.
  final String text;

  /// 링크가 열 주소. 링크가 아니면 null.
  final String? href;

  @override
  bool operator ==(Object other) =>
      other is MessageToken &&
      other.kind == kind &&
      other.text == text &&
      other.href == href;
  @override
  int get hashCode => Object.hash(kind, text, href);
  @override
  String toString() =>
      'MessageToken(${kind.name}, $text${href == null ? '' : ', $href'})';
}

// 데스크톱(web/src/components/MessageList.tsx)과 같은 규칙: 코드블록, 굵게, URL.
// 멘션만 앱의 기존 username 규칙을 유지한다.
final _tokenPattern = RegExp(
  r'```([\s\S]*?)```'
  r'|\*\*(.+?)\*\*'
  r'''|((?:https?://|www\.)[^\s<>"']+)'''
  r'|@([\w가-힣.-]+)',
);
final _trailingLinkPunctuation = RegExp(r'[.,!?;:)\]}]+$');

/// 본문을 일반 글자, 굵게, 코드블록, 링크, 멘션 조각으로 나눈다.
List<MessageToken> tokenizeMessage(String text) {
  final tokens = <MessageToken>[];
  void addText(String value) {
    if (value.isNotEmpty) {
      tokens.add(MessageToken(MessageTokenKind.text, value));
    }
  }

  var start = 0;
  for (final match in _tokenPattern.allMatches(text)) {
    addText(text.substring(start, match.start));
    start = match.end;
    final code = match.group(1);
    final bold = match.group(2);
    final link = match.group(3);
    final mention = match.group(4);
    if (code != null) {
      // 여는 기호 바로 뒤와 닫는 기호 바로 앞의 줄바꿈은 코드에 넣지 않는다.
      tokens.add(
        MessageToken(
          MessageTokenKind.code,
          code
              .replaceFirst(RegExp(r'^\n'), '')
              .replaceFirst(RegExp(r'\n$'), ''),
        ),
      );
    } else if (bold != null) {
      tokens.add(MessageToken(MessageTokenKind.bold, bold));
    } else if (link != null) {
      // 문장 끝 마침표나 닫는 괄호는 주소가 아니라 본문이다.
      final suffix = _trailingLinkPunctuation.stringMatch(link) ?? '';
      final label = link.substring(0, link.length - suffix.length);
      if (label.isEmpty) {
        addText(link);
      } else {
        tokens.add(
          MessageToken(
            MessageTokenKind.link,
            label,
            href: label.startsWith('www.') ? 'https://$label' : label,
          ),
        );
        addText(suffix);
      }
    } else if (mention != null) {
      tokens.add(MessageToken(MessageTokenKind.mention, mention));
    }
  }
  addText(text.substring(start));
  return tokens;
}
