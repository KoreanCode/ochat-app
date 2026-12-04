import 'package:flutter/material.dart';
import '../../core/ochat_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/ochat_session.dart';
import 'presentation/notifications_view_model.dart';

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({
    super.key,
    required this.session,
    required this.onOpenChannel,
  });
  final OchatSession session;
  final Future<void> Function(String) onOpenChannel;

  static const _filters = {
    'all': '전체',
    'unread': '안 읽음',
    'mention': '멘션',
    'dm': 'DM',
    'channel': '채널',
    'ai': 'AI',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = notificationsViewModelProvider(session);
    final state = ref.watch(provider);
    final model = ref.read(provider.notifier);
    listenForError(context, ref, provider, (s) => s.error, model.clearError);
    final visible = state.visible;
    return Scaffold(
      appBar: AppBar(
        title: const Text('알림'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'read') await model.markAllRead();
              if (context.mounted &&
                  v == 'delete' &&
                  await confirmAction(context, '알림을 모두 삭제할까요?')) {
                await model.deleteAll();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'read', child: Text('모두 읽음')),
              PopupMenuItem(value: 'delete', child: Text('모두 삭제')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: OchatFilterBar.labels(
              labels: _filters,
              selected: state.filter,
              onSelected: model.filterBy,
            ),
          ),
          if (state.busy) const LinearProgressIndicator(),
          Expanded(
            child: state.loading
                ? const OchatLoading()
                : RefreshIndicator(
                    onRefresh: model.refresh,
                    child: ListView(
                      children: [
                        for (final n in visible)
                          ListTile(
                            leading: Icon(
                              n.isRead
                                  ? Icons.notifications_none
                                  : Icons.notifications_active,
                              color: n.isRead
                                  ? null
                                  : Theme.of(context).colorScheme.primary,
                            ),
                            title: Text(n.title),
                            subtitle: Text(n.preview),
                            trailing: IconButton(
                              tooltip: '알림 삭제',
                              icon: const Icon(Icons.close),
                              onPressed: state.busy
                                  ? null
                                  : () => model.delete(n),
                            ),
                            onTap: () async {
                              await model.markRead(n);
                              final channelId = n.channelId;
                              if (channelId != null && context.mounted) {
                                Navigator.pop(context);
                                await onOpenChannel(channelId);
                              }
                            },
                          ),
                        if (state.items.isEmpty)
                          const OchatEmpty('알림이 없습니다.', centered: true),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
