import 'package:flutter/material.dart';
import '../../../core/design/ochat_design.dart';
import '../../../core/models/ochat_models.dart';

class MentionText extends StatelessWidget {
  const MentionText({
    super.key,
    required this.text,
    required this.users,
    this.maxLines,
  });
  final int? maxLines;
  final String text;
  final List<OchatUser> users;
  @override
  Widget build(BuildContext context) {
    final names = {for (final user in users) user.username: user.displayName};
    final spans = <InlineSpan>[];
    var start = 0;
    for (final match in RegExp(r'@([\w가-힣.-]+)').allMatches(text)) {
      spans.add(TextSpan(text: text.substring(start, match.start)));
      final username = match.group(1)!;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: OchatColor.mentionBackground,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '@${names[username] ?? username}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      );
      start = match.end;
    }
    spans.add(TextSpan(text: text.substring(start)));
    return Text.rich(
      TextSpan(children: spans),
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
    );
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
