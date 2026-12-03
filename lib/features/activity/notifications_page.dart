import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/action_dialogs.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    required this.session,
    required this.onOpenChannel,
  });
  final OchatSession session;
  final Future<void> Function(String) onOpenChannel;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<dynamic> items = [];
  bool loading = true, busy = false;
  String filter = 'all';
  Timer? timer;
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 15), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final data = await widget.session.api.request(
        widget.session.serverUrl!,
        '/api/notifications',
      );
      if (mounted) setState(() => items = data['notifications'] ?? []);
    } catch (e) {
      if (mounted) showFailure(context, e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> mutate(String path, String method) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.session.api.request(
        widget.session.serverUrl!,
        path,
        method: method,
      );
      await load();
    } catch (e) {
      if (mounted) showFailure(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('알림'),
      actions: [
        PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'read') {
              await mutate('/api/notifications/read-all', 'POST');
            }
            if (context.mounted &&
                v == 'delete' &&
                await confirmAction(context, '알림을 모두 삭제할까요?')) {
              await mutate('/api/notifications', 'DELETE');
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'read', child: Text('모두 읽음')),
            const PopupMenuItem(value: 'delete', child: Text('모두 삭제')),
          ],
        ),
      ],
    ),
    body: Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in const {
                'all': '전체',
                'unread': '안 읽음',
                'mention': '멘션',
                'dm': 'DM',
                'channel': '채널',
                'ai': 'AI',
              }.entries)
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: ChoiceChip(
                    label: Text(f.value),
                    selected: filter == f.key,
                    onSelected: (_) => setState(() => filter = f.key),
                  ),
                ),
            ],
          ),
        ),
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    children: [
                      for (final n in items.where(
                        (n) =>
                            filter == 'all' ||
                            (filter == 'unread'
                                ? n['isRead'] != true
                                : n['type'] == filter),
                      ))
                        ListTile(
                          leading: Icon(
                            n['isRead'] == true
                                ? Icons.notifications_none
                                : Icons.notifications_active,
                            color: n['isRead'] == true
                                ? null
                                : Theme.of(context).colorScheme.primary,
                          ),
                          title: Text((n['title'] ?? '알림').toString()),
                          subtitle: Text(
                            (n['preview'] ??
                                    n['message'] ??
                                    n['body'] ??
                                    n['content'] ??
                                    '')
                                .toString(),
                          ),
                          trailing: IconButton(
                            tooltip: '알림 삭제',
                            icon: const Icon(Icons.close),
                            onPressed: busy
                                ? null
                                : () => mutate(
                                    '/api/notifications/${Uri.encodeComponent(n['id'].toString())}',
                                    'DELETE',
                                  ),
                          ),
                          onTap: () async {
                            await mutate(
                              '/api/notifications/${Uri.encodeComponent(n['id'].toString())}/read',
                              'PATCH',
                            );
                            if (n['channelId'] != null && context.mounted) {
                              Navigator.pop(context);
                              await widget.onOpenChannel(
                                n['channelId'].toString(),
                              );
                            }
                          },
                        ),
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: Text('알림이 없습니다.')),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    ),
  );
}
