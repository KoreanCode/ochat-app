import 'package:flutter/material.dart';
import '../../../core/design/ochat_design.dart';

bool startsNewChatDay(DateTime current, DateTime? previous) {
  if (previous == null) return true;
  final currentLocal = current.toLocal();
  final previousLocal = previous.toLocal();
  return currentLocal.year != previousLocal.year ||
      currentLocal.month != previousLocal.month ||
      currentLocal.day != previousLocal.day;
}

String formatChatDay(DateTime value) {
  const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
  final local = value.toLocal();
  return '${local.year}년 ${local.month}월 ${local.day}일 ${weekdays[local.weekday - 1]}요일';
}

class ChatDateDivider extends StatelessWidget {
  const ChatDateDivider({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: OchatSpace.x3, bottom: OchatSpace.x5),
    child: Row(
      children: [
        Expanded(child: Divider(color: context.colors.border, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: OchatSpace.x3),
          child: Text(
            formatChatDay(date),
            style: OchatText.caption.copyWith(
              color: context.colors.secondaryText,
            ),
          ),
        ),
        Expanded(child: Divider(color: context.colors.border, height: 1)),
      ],
    ),
  );
}
