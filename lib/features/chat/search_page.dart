import 'package:flutter/material.dart';
import '../../core/models/ochat_models.dart';
import '../../core/widgets/action_dialogs.dart';
import 'chat_controller.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.chat,
    required this.onOpenChannel,
  });
  final ChatController chat;
  final Future<void> Function(String) onOpenChannel;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final input = TextEditingController();
  List<OchatMessage> items = [];
  bool busy = false;
  bool channelOnly = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> search() async {
    if (input.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      final s = widget.chat.session;
      final data = await s.api.request(
        s.serverUrl!,
        '/api/messages/search?q=${Uri.encodeQueryComponent(input.text.trim())}&limit=100${channelOnly && widget.chat.selectedChannel != null ? '&channelId=${Uri.encodeQueryComponent(widget.chat.selectedChannel!.id)}' : ''}',
      );
      if (mounted) {
        setState(
          () => items = (data['messages'] as List? ?? [])
              .map((v) => OchatMessage.fromJson(Map<String, dynamic>.from(v)))
              .toList(),
        );
      }
    } catch (e) {
      if (mounted) showFailure(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> open(OchatMessage message) async {
    try {
      final s = widget.chat.session;
      final data = await s.api.request(
        s.serverUrl!,
        '/api/channels/${Uri.encodeComponent(message.channelId)}/messages/${Uri.encodeComponent(message.id)}/context',
      );
      if (!mounted) return;
      final messages = (data['messages'] as List? ?? [])
          .map((v) => OchatMessage.fromJson(Map<String, dynamic>.from(v)))
          .toList();
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('검색한 메시지')),
            body: ListView(
              children: [
                for (final m in messages)
                  ListTile(
                    selected: m.id == message.id,
                    title: Text(m.authorDisplayName),
                    subtitle: Text(m.content),
                  ),
                TextButton(
                  onPressed: () async {
                    Navigator.pop(context);
                    Navigator.pop(this.context);
                    await widget.onOpenChannel(message.channelId);
                    await widget.chat.openMessageContext(message);
                  },
                  child: const Text('채널 열기'),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) showFailure(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('메시지 검색')),
    body: Column(
      children: [
        if (widget.chat.selectedChannel != null)
          SwitchListTile(
            title: const Text('현재 채널에서만 검색'),
            value: channelOnly,
            onChanged: (value) => setState(() => channelOnly = value),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: input,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => search(),
            decoration: InputDecoration(
              hintText: '모든 대화에서 검색',
              suffixIcon: IconButton(
                onPressed: busy ? null : search,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
        ),
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: ListView(
            children: [
              for (final m in items)
                ListTile(
                  title: Text(m.authorDisplayName),
                  subtitle: Text(
                    m.content,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => open(m),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
