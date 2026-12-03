import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/design/ochat_design.dart';

Iterable<RegExpMatch> mentionMatches(String text, Set<String> usernames) {
  if (usernames.isEmpty) return const [];
  final names = usernames.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  return RegExp(
    r'(?<![\w@])@(?:' +
        names.map(RegExp.escape).join('|') +
        r')(?=$|[\s.,!?;:)])',
  ).allMatches(text);
}

class MentionInputController extends TextEditingController {
  Set<String> usernames = {};

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (value.composing.isValid && !value.composing.isCollapsed) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final spans = <InlineSpan>[];
    var start = 0;
    for (final match in mentionMatches(text, usernames)) {
      spans.add(TextSpan(text: text.substring(start, match.start)));
      spans.add(
        TextSpan(
          text: match.group(0),
          style: const TextStyle(
            color: OchatColor.primary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      start = match.end;
    }
    spans.add(TextSpan(text: text.substring(start)));
    return TextSpan(style: style, children: spans);
  }
}

class MentionDeletionFormatter extends TextInputFormatter {
  MentionDeletionFormatter(this.usernames);
  final Set<String> Function() usernames;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed ||
        !oldValue.composing.isCollapsed ||
        newValue.text.length >= oldValue.text.length) {
      return newValue;
    }
    var start = 0;
    while (start < newValue.text.length &&
        oldValue.text[start] == newValue.text[start]) {
      start++;
    }
    var end = oldValue.text.length;
    var newEnd = newValue.text.length;
    while (newEnd > start &&
        oldValue.text[end - 1] == newValue.text[newEnd - 1]) {
      end--;
      newEnd--;
    }
    if (newEnd != start) return newValue;
    var from = start;
    var to = end;
    for (final match in mentionMatches(oldValue.text, usernames())) {
      if (start < match.end && end > match.start) {
        if (match.start < from) from = match.start;
        if (match.end > to) to = match.end;
      }
    }
    if (from == start && to == end) return newValue;
    return TextEditingValue(
      text: oldValue.text.replaceRange(from, to, ''),
      selection: TextSelection.collapsed(offset: from),
    );
  }
}
