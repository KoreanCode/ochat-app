import 'package:flutter/material.dart';
import '../design/ochat_design.dart';

/// 화면이나 탭의 제목과 한 줄 설명.
class OchatPageHeading extends StatelessWidget {
  const OchatPageHeading({super.key, required this.title, this.description});
  final String title;
  final String? description;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: OchatText.heading2),
      if (description != null) ...[
        OchatGap.h1,
        Text(
          description!,
          style: TextStyle(color: context.colors.tertiaryText),
        ),
      ],
    ],
  );
}

/// 목록 묶음 위의 작은 제목. 개수와 오른쪽 동작을 함께 둘 수 있다.
class OchatSectionHeader extends StatelessWidget {
  const OchatSectionHeader({
    super.key,
    required this.title,
    this.icon,
    this.countLabel,
    this.actionLabel,
    this.onAction,
  });
  final String title;
  final IconData? icon;
  final String? countLabel;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: OchatSpace.x2),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 17, color: context.colors.primary),
          const SizedBox(width: 7),
        ],
        Text(title, style: OchatText.heading3),
        if (countLabel != null) ...[
          const SizedBox(width: 7),
          Text(
            countLabel!,
            style: OchatText.caption.copyWith(
              color: context.colors.tertiaryText,
            ),
          ),
        ],
        const Spacer(),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    ),
  );
}
