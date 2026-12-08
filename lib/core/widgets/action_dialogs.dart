import 'package:flutter/material.dart';
import '../api/ochat_api.dart';
import '../design/ochat_design.dart';

Future<String?> promptText(
  BuildContext context,
  String title, {
  String initial = '',
  bool multiline = false,
  bool secret = false,
}) async {
  final controller = TextEditingController(text: initial);
  void submit(BuildContext context) {
    final value = controller.text.trim();
    if (value.isNotEmpty) Navigator.pop(context, value);
  }

  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        obscureText: secret,
        minLines: 1,
        maxLines: multiline ? 5 : 1,
        // 여러 줄 입력에서는 Enter가 줄바꿈이라 한 줄일 때만 바로 확인한다.
        textInputAction: multiline ? null : TextInputAction.done,
        onSubmitted: multiline ? null : (_) => submit(context),
        decoration: InputDecoration(hintText: title),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(onPressed: () => submit(context), child: const Text('확인')),
      ],
    ),
  );
  // The route may still animate out while its text field is mounted.
  await Future<void>.delayed(const Duration(milliseconds: 300));
  controller.dispose();
  return result;
}

/// 확인을 받는다. [destructive]면 확인 버튼을 위험 색으로 보여 준다.
Future<bool> confirmAction(
  BuildContext context,
  String title, {
  String? message,
  String confirmLabel = '확인',
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: message == null ? null : Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: context.colors.danger,
                    foregroundColor: context.colors.onStrong,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    ) ==
    true;

/// 화면 아래에 잠깐 뜨는 안내. [isError]면 위험 색으로 보여 준다.
/// [actionLabel]과 [onAction]을 주면 오른쪽에 동작 버튼을 둔다.
void showNotice(
  BuildContext context,
  String message, {
  bool isError = false,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final colors = context.colors;
  final hasAction = actionLabel != null && onAction != null;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: isError ? TextStyle(color: colors.onStrong) : null,
      ),
      backgroundColor: isError ? colors.danger : null,
      // 동작 버튼이 있으면 기본값이 계속 표시라서 직접 닫히게 한다.
      persist: hasAction ? false : null,
      duration: hasAction
          ? const Duration(seconds: 6)
          : const Duration(seconds: 4),
      action: hasAction
          ? SnackBarAction(label: actionLabel, onPressed: onAction)
          : null,
    ),
  );
}

void showFailure(BuildContext context, Object error) => showNotice(
  context,
  error is ApiException
      ? error.message
      : error is ApiUnauthorizedException
      ? '로그인이 필요합니다.'
      : '요청에 실패했습니다. 연결을 확인해주세요.',
);
