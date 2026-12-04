import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ViewModel 상태의 오류 문구를 SnackBar로 한 번 보여 주고 지운다.
///
/// `build` 안에서 부른다.
void listenForError<S>(
  BuildContext context,
  WidgetRef ref,
  ProviderListenable<S> provider,
  String? Function(S state) select,
  VoidCallback clear,
) {
  ref.listen(provider, (_, next) {
    final message = select(next);
    if (message == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    clear();
  });
}
