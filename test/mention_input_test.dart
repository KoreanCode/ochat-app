import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/features/chat/widgets/mention_input_controller.dart';
import 'package:ochat_app/core/design/ochat_design.dart';

void main() {
  final formatter = MentionDeletionFormatter(() => {'alice', 'bob'});
  TextEditingValue value(String text) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );
  test('delete one mention without changing other users or punctuation', () {
    expect(
      formatter
          .formatEditUpdate(value('@alice @bob'), value('@alice @bo'))
          .text,
      '@alice ',
    );
    expect(
      formatter.formatEditUpdate(value('Hi @alice!'), value('Hi @alce!')).text,
      'Hi !',
    );
    expect(
      formatter.formatEditUpdate(value('@alice'), value('alice')).text,
      '',
    );
  });
  test('ordinary deletions and composing text remain intact', () {
    expect(
      formatter.formatEditUpdate(value('@alice '), value('@alice')).text,
      '@alice',
    );
    expect(
      formatter.formatEditUpdate(value('hello'), value('hell')).text,
      'hell',
    );
    final composing = value(
      '@alic',
    ).copyWith(composing: const TextRange(start: 0, end: 5));
    expect(formatter.formatEditUpdate(value('@alice'), composing), composing);
  });
  testWidgets(
    'input paints smaller orange mention without changing sent text',
    (tester) async {
      final controller = MentionInputController()..usernames = {'alice'};
      controller.text = 'Hi @alice';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextField(
              controller: controller,
              inputFormatters: [formatter],
            ),
          ),
        ),
      );
      final context = tester.element(find.byType(TextField));
      final span = controller.buildTextSpan(
        context: context,
        style: const TextStyle(fontSize: 14),
        withComposing: true,
      );
      final mention = span.children![1] as TextSpan;
      expect(mention.style!.color, OchatColor.primary);
      expect(mention.style!.fontSize, 13);
      expect(span.toPlainText(), 'Hi @alice');
      await tester.enterText(find.byType(TextField), 'Hi @alic');
      expect(controller.text, 'Hi ');
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
}
