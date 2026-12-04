import 'package:flutter/material.dart';
import '../design/ochat_design.dart';

/// 화면 가운데의 불러오는 중 표시.
class OchatLoading extends StatelessWidget {
  const OchatLoading({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

/// 버튼 안에 넣는 작은 진행 표시.
class OchatButtonSpinner extends StatelessWidget {
  const OchatButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 16,
    child: CircularProgressIndicator(
      strokeWidth: 2,
      color: context.colors.onPrimary,
    ),
  );
}

/// 보여 줄 항목이 없을 때의 한 줄 안내.
class OchatEmpty extends StatelessWidget {
  const OchatEmpty(this.message, {super.key, this.centered = false});
  final String message;

  /// 목록 전체가 비었을 때처럼 가운데에 크게 둘 때.
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      message,
      textAlign: centered ? TextAlign.center : null,
      style: TextStyle(color: context.colors.tertiaryText),
    );
    return Padding(
      padding: EdgeInsets.all(centered ? OchatSpace.x8 : 18),
      child: centered ? Center(child: text) : text,
    );
  }
}
