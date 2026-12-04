import 'package:flutter/material.dart';
import '../design/ochat_design.dart';

/// 안 읽은 수 같은 개수 배지. 99를 넘으면 `99+`로 줄인다.
///
/// [compact]는 아이콘 위에 겹쳐 올리는 작은 크기다.
class OchatCountBadge extends StatelessWidget {
  const OchatCountBadge({super.key, required this.count, this.compact = false});
  final int count;
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(
      minWidth: compact ? 16 : 20,
      minHeight: compact ? 16 : 0,
    ),
    padding: EdgeInsets.symmetric(
      horizontal: compact ? OchatSpace.x1 : 6,
      vertical: compact ? 0 : 2,
    ),
    decoration: BoxDecoration(
      color: context.colors.badge,
      borderRadius: OchatCorners.pill,
    ),
    // 크기는 글자에 맞추고, 최소 크기 안에서는 가운데에 둔다.
    child: Center(
      widthFactor: 1,
      heightFactor: 1,
      child: Text(
        count > 99 ? '99+' : '$count',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: context.colors.onStrong,
          fontSize: compact ? 9 : 11,
          fontWeight: FontWeight.w700,
          height: compact ? 1 : null,
        ),
      ),
    ),
  );
}
