import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/ochat_session.dart';
import 'presentation/admin_view_model.dart';

class ServerToolsPage extends ConsumerWidget {
  const ServerToolsPage({super.key, required this.session});
  final OchatSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = serverStatusViewModelProvider(session);
    final state = ref.watch(provider);
    final model = ref.read(provider.notifier);
    ref.listen(provider.select((s) => s.error), (_, error) {
      if (error == null) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      model.clearError();
    });
    return Scaffold(
      appBar: AppBar(title: const Text('서버 기능 상태')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final check in state.checks)
            ListTile(title: Text(check.label), subtitle: Text(check.status)),
          if (state.busy) const LinearProgressIndicator(),
          OutlinedButton(
            onPressed: state.busy ? null : model.refresh,
            child: const Text('상태 새로고침'),
          ),
          OutlinedButton(
            onPressed: state.busy ? null : model.refreshAi,
            child: const Text('AI 재검사'),
          ),
        ],
      ),
    );
  }
}
