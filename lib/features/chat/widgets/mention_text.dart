import 'package:flutter/material.dart';
import '../../../core/design/ochat_design.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/models/ochat_models.dart';
import '../domain/message_tokens.dart';

/// 메시지 본문을 서식(멘션, 굵게, 코드블록, 링크)과 함께 그린다.
class MentionText extends StatelessWidget {
  const MentionText({
    super.key,
    required this.text,
    required this.users,
    this.maxLines,
    this.onOpenLink = openExternalLink,
  });
  final int? maxLines;
  final String text;
  final List<OchatUser> users;

  /// 링크를 눌렀을 때 부른다. 기본은 외부 브라우저로 연다.
  final void Function(String href) onOpenLink;

  @override
  Widget build(BuildContext context) {
    final names = {for (final user in users) user.username: user.displayName};
    final spans = <InlineSpan>[
      for (final token in tokenizeMessage(text))
        switch (token.kind) {
          MessageTokenKind.text => TextSpan(text: token.text),
          MessageTokenKind.bold => TextSpan(
            text: token.text,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          MessageTokenKind.mention => WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: OchatSpace.x1,
                vertical: 1,
              ),
              decoration: BoxDecoration(
                color: OchatColor.mentionBackground,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '@${names[token.text] ?? token.text}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          MessageTokenKind.link => WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Semantics(
              link: true,
              child: GestureDetector(
                onTap: () => onOpenLink(token.href!),
                child: Text(
                  token.text,
                  style: TextStyle(
                    color: context.colors.accent,
                    decoration: TextDecoration.underline,
                    decorationColor: context.colors.accent,
                  ),
                ),
              ),
            ),
          ),
          MessageTokenKind.code => WidgetSpan(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(vertical: OchatSpace.x1),
              padding: const EdgeInsets.all(OchatSpace.x2),
              decoration: BoxDecoration(
                color: context.colors.input,
                borderRadius: OchatCorners.control,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(
                  token.text,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: ['Menlo', 'Courier'],
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ),
        },
    ];
    return Text.rich(
      TextSpan(children: spans),
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
    );
  }
}

/// 링크를 기기의 기본 브라우저로 연다. http, https 주소만 연다.
Future<void> openExternalLink(String href) async {
  final uri = Uri.tryParse(href);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // 열 수 있는 앱이 없으면 아무 일도 하지 않는다.
  }
}

class ExpandableMentionText extends StatefulWidget {
  const ExpandableMentionText({
    super.key,
    required this.text,
    required this.users,
  });
  final String text;
  final List<OchatUser> users;
  @override
  State<ExpandableMentionText> createState() => _ExpandableMentionTextState();
}

class _ExpandableMentionTextState extends State<ExpandableMentionText> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final long =
        widget.text.length > 500 || '\n'.allMatches(widget.text).length >= 8;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (long && !expanded)
          MentionText(text: widget.text, users: widget.users, maxLines: 8)
        else
          MentionText(text: widget.text, users: widget.users),
        if (long)
          TextButton(
            onPressed: () => setState(() => expanded = !expanded),
            child: Text(expanded ? '접기' : '더 보기'),
          ),
      ],
    );
  }
}
