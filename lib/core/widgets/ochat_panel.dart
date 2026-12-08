import 'package:flutter/material.dart';
import '../design/ochat_design.dart';

/// 여러 줄을 한 덩어리로 묶는 바탕.
class OchatPanel extends StatelessWidget {
  const OchatPanel({
    super.key,
    required this.children,
    this.padding,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  // ListTile의 눌림 효과가 보이도록 Container가 아니라 Material에 색을 칠한다.
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    borderRadius: OchatCorners.surface,
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: padding ?? EdgeInsets.zero,
      child: Column(crossAxisAlignment: crossAxisAlignment, children: children),
    ),
  );
}

/// 화면 안에 계속 남는 안내 띠. 오류와 다시 시도 버튼에 쓴다.
class OchatBanner extends StatelessWidget {
  const OchatBanner({
    super.key,
    required this.message,
    this.actionLabel = '다시 시도',
    this.onAction,
  });
  final String message;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(OchatSpace.x3),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: OchatCorners.control,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: context.colors.secondaryText),
            ),
          ),
          if (onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    ),
  );
}
