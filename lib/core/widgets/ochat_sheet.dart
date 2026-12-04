import 'package:flutter/material.dart';
import '../design/ochat_design.dart';

/// 앱 공통 하단 시트를 띄운다. 키보드가 올라오면 내용이 밀려 올라가도록
/// 높이 제한을 풀고, 내용이 길면 스크롤한다.
///
/// 내용은 보통 [OchatSheetBody]로 감싼다.
Future<T?> showOchatSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    top: false,
    child: SingleChildScrollView(child: builder(context)),
  ),
);

/// 하단 시트의 내용 틀: 손잡이, 제목, 여백, 키보드 높이만큼의 아래 여백.
class OchatSheetBody extends StatelessWidget {
  const OchatSheetBody({
    super.key,
    this.title,
    this.titleIcon,
    required this.children,
  });
  final String? title;
  final IconData? titleIcon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      OchatSpace.x5,
      OchatSpace.x3,
      OchatSpace.x5,
      OchatSpace.x5 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OchatSheetHandle(),
        OchatGap.h3,
        if (title != null) ...[
          Row(
            children: [
              if (titleIcon != null) ...[
                Icon(titleIcon, size: 18, color: context.colors.primary),
                OchatGap.w2,
              ],
              Expanded(child: Text(title!, style: OchatText.heading2)),
            ],
          ),
          OchatGap.h4,
        ],
        ...children,
      ],
    ),
  );
}

/// 시트 위쪽 가운데의 손잡이.
class OchatSheetHandle extends StatelessWidget {
  const OchatSheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 36,
      height: 3,
      decoration: BoxDecoration(
        color: context.colors.border,
        borderRadius: OchatCorners.pill,
      ),
    ),
  );
}
