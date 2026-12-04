import 'package:flutter/material.dart';
import '../design/ochat_design.dart';

/// 상태나 분류를 알리는 작은 꼬리표.
///
/// [color]를 주면 그 색의 옅은 바탕과 글자를 쓴다. [emphasized]는 강조색
/// 바탕에 굵은 글자다.
class OchatTag extends StatelessWidget {
  const OchatTag({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.emphasized = false,
  });
  final String label;
  final IconData? icon;
  final Color? color;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final foreground = emphasized ? c.primary : color ?? c.secondaryText;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: emphasized ? OchatSpace.x2 : 6,
        vertical: emphasized ? OchatSpace.x1 : 2,
      ),
      decoration: BoxDecoration(
        color: emphasized
            ? c.selected
            : (color ?? c.tertiaryText).withValues(alpha: .14),
        borderRadius: emphasized ? OchatCorners.dialog : OchatCorners.control,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: emphasized ? 13 : 11, color: foreground),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: OchatText.caption.copyWith(
              color: foreground,
              fontWeight: emphasized ? FontWeight.w700 : null,
            ),
          ),
        ],
      ),
    );
  }
}
