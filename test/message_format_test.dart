import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/design/ochat_design.dart';
import 'package:ochat_app/features/chat/domain/message_tokens.dart';
import 'package:ochat_app/features/chat/widgets/mention_text.dart';

const text = MessageTokenKind.text;
const bold = MessageTokenKind.bold;
const code = MessageTokenKind.code;
const link = MessageTokenKind.link;
const mention = MessageTokenKind.mention;

void main() {
  test('plain text stays one token and empty text has none', () {
    expect(tokenizeMessage('안녕하세요'), const [MessageToken(text, '안녕하세요')]);
    expect(tokenizeMessage(''), isEmpty);
  });

  test('bold, mention and link are split with surrounding text kept', () {
    expect(
      tokenizeMessage('**중요** @kim 확인: https://example.com/a?b=1.'),
      const [
        MessageToken(bold, '중요'),
        MessageToken(text, ' '),
        MessageToken(mention, 'kim'),
        MessageToken(text, ' 확인: '),
        MessageToken(
          link,
          'https://example.com/a?b=1',
          href: 'https://example.com/a?b=1',
        ),
        MessageToken(text, '.'),
      ],
    );
  });

  test('www link gets https and closing bracket stays in the sentence', () {
    expect(tokenizeMessage('(www.example.com)'), const [
      MessageToken(text, '('),
      MessageToken(link, 'www.example.com', href: 'https://www.example.com'),
      MessageToken(text, ')'),
    ]);
  });

  test('code block keeps its content literally', () {
    expect(
      tokenizeMessage('보세요\n```\nfinal a = **b**; // @kim\n```\n끝'),
      const [
        MessageToken(text, '보세요\n'),
        MessageToken(code, 'final a = **b**; // @kim'),
        MessageToken(text, '\n끝'),
      ],
    );
  });

  test('unclosed markers are left as text', () {
    expect(tokenizeMessage('**열기만 ```코드'), const [
      MessageToken(text, '**열기만 ```코드'),
    ]);
  });

  testWidgets('link opens through the handler and bold is rendered', (
    tester,
  ) async {
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ochatTheme(),
        home: Scaffold(
          body: MentionText(
            text: '**공지** www.example.com 참고\n```\ncode\n```',
            users: const [],
            onOpenLink: opened.add,
          ),
        ),
      ),
    );
    await tester.tap(find.text('www.example.com'));
    expect(opened, ['https://www.example.com']);
    expect(find.text('code'), findsOneWidget);
    final rich = tester.widget<RichText>(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('공지'),
      ),
    );
    final boldSpan = (rich.text as TextSpan).children!
        .whereType<TextSpan>()
        .expand((s) => s.children ?? [s])
        .whereType<TextSpan>()
        .firstWhere((s) => s.text == '공지');
    expect(boldSpan.style?.fontWeight, FontWeight.w700);
  });
}
