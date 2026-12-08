import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/ochat_models.dart';
import '../../core/ochat_ui.dart';
import '../../core/session/ochat_session.dart';
import 'presentation/chat_view_model.dart';
import 'presentation/search_view_model.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({
    super.key,
    required this.session,
    required this.onOpenChannel,
  });
  final OchatSession session;
  final Future<void> Function(String) onOpenChannel;
  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  // 입력 중인 글자는 화면이 소유한다. 검색 결과와 진행 상태는 ViewModel에 있다.
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  // 채팅 상태는 구독하지 않고 필요할 때 읽는다.
  OchatChannel? get _currentChannel =>
      ref.read(chatViewModelProvider(widget.session)).selectedChannel;

  Future<void> open(SearchViewModel model, OchatMessage message) async {
    final messages = await model.contextOf(message);
    if (messages == null || !mounted) return;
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
                  // 아래 두 pop으로 이 화면이 닫히므로 ref는 그 전에 읽는다.
                  final chat = ref.read(
                    chatViewModelProvider(widget.session).notifier,
                  );
                  Navigator.pop(context);
                  Navigator.pop(this.context);
                  await widget.onOpenChannel(message.channelId);
                  await chat.openMessageContext(message);
                },
                child: const Text('채널 열기'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = searchViewModelProvider(widget.session);
    final state = ref.watch(provider);
    final model = ref.read(provider.notifier);
    listenForError(context, ref, provider, (s) => s.error, model.clearError);
    final current = _currentChannel;
    void search() =>
        model.search(input.text, currentChannelId: _currentChannel?.id);
    return Scaffold(
      appBar: AppBar(title: const Text('메시지 검색')),
      body: Column(
        children: [
          if (current != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: OchatSpace.x4),
              child: OchatSwitchTile(
                title: '현재 채널에서만 검색',
                value: state.channelOnly,
                onChanged: model.setChannelOnly,
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(OchatSpace.x3),
            child: TextField(
              controller: input,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => search(),
              decoration: InputDecoration(
                hintText: '모든 대화에서 검색',
                suffixIcon: IconButton(
                  onPressed: state.busy ? null : search,
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
          ),
          if (state.busy) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              children: [
                for (final m in state.items)
                  ListTile(
                    title: Text(m.authorDisplayName),
                    subtitle: Text(
                      m.content,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => open(model, m),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
