import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/ochat_design.dart';
import '../../core/session/ochat_session.dart';
import '../chat/chat_controller.dart';
import 'presentation/home_dashboard_view_model.dart';

class HomeDashboard extends ConsumerStatefulWidget {
  const HomeDashboard({
    super.key,
    required this.session,
    required this.chat,
    required this.onOpenChannel,
    required this.onOpenTodo,
    required this.onOpenSchedule,
  });
  final OchatSession session;
  final ChatController chat;
  final Future<void> Function(String channelId) onOpenChannel;
  final VoidCallback onOpenTodo;
  final VoidCallback onOpenSchedule;

  @override
  ConsumerState<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends ConsumerState<HomeDashboard> {
  String _dateLabel() {
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    final now = DateTime.now();
    return '${now.month}월 ${now.day}일 ${weekdays[now.weekday - 1]}요일';
  }

  String _timeLabel(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  String _roomName(String channelId) {
    for (final channel in widget.chat.channels) {
      if (channel.id == channelId) return '# ${channel.label}';
    }
    for (final channel in widget.chat.directChannels) {
      if (channel.id == channelId) return channel.otherDisplayName;
    }
    return '새 대화';
  }

  @override
  Widget build(BuildContext context) {
    final provider = homeDashboardViewModelProvider(widget.session);
    final state = ref.watch(provider);
    final load = ref.read(provider.notifier).load;
    final summary = state.summary;
    final unreadTotal = widget.chat.unreadChannelCounts.values.fold<int>(
      0,
      (a, b) => a + b,
    );
    final unreadRooms =
        widget.chat.unreadChannelCounts.entries
            .where((entry) => entry.value > 0)
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final todayTodos = state.todayTodos;
    final todaySchedules = state.todaySchedules;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 20, 16, 30),
        children: [
          Text(
            _dateLabel(),
            style: TextStyle(color: context.colors.tertiaryText),
          ),
          SizedBox(height: 6),
          Text(
            '${widget.session.user?.displayName ?? '사용자'}님, 안녕하세요',
            style: OchatText.heading1,
          ),
          SizedBox(height: 4),
          Text(
            '오늘 확인할 내용만 모았습니다.',
            style: TextStyle(color: context.colors.secondaryText),
          ),
          SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _QuickCard(
                  icon: Icons.forum_outlined,
                  label: '채팅',
                  value: unreadTotal,
                  onTap: unreadRooms.isEmpty
                      ? null
                      : () => widget.onOpenChannel(unreadRooms.first.key),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _QuickCard(
                  icon: Icons.check_circle_outline,
                  label: '할 일',
                  value: summary?.activeTodoCount ?? 0,
                  onTap: widget.onOpenTodo,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _QuickCard(
                  icon: Icons.calendar_today_outlined,
                  label: '일정',
                  value: state.schedules.length,
                  onTap: widget.onOpenSchedule,
                ),
              ),
            ],
          ),
          SizedBox(height: 20),
          if (state.loading && summary == null)
            Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            if (state.error != null)
              _ErrorBanner(message: state.error!, onRetry: load),
            if (unreadRooms.isNotEmpty) ...[
              _SectionHeader(
                icon: Icons.mark_chat_unread_outlined,
                title: '새 메시지',
                countLabel: '${unreadRooms.length}개 대화',
                action: '채팅 열기',
                onAction: () => widget.onOpenChannel(unreadRooms.first.key),
              ),
              _Panel(
                children: [
                  for (final room in unreadRooms.take(3))
                    _RowButton(
                      icon: Icons.tag,
                      title: _roomName(room.key),
                      subtitle: '읽지 않은 메시지 ${room.value}개',
                      trailing: _CountBadge(count: room.value),
                      onTap: () => widget.onOpenChannel(room.key),
                    ),
                ],
              ),
              SizedBox(height: 16),
            ],
            _SectionHeader(
              icon: Icons.assignment_turned_in_outlined,
              title: '오늘 업데이트',
              countLabel: '오늘 ${todayTodos.length + todaySchedules.length}개',
            ),
            _Panel(
              children: [
                if (todayTodos.isEmpty && todaySchedules.isEmpty)
                  const _EmptyPanel(text: '오늘 마감 또는 예정된 항목이 없습니다.'),
                for (final todo in todayTodos.take(3))
                  _RowButton(
                    icon: Icons.check_circle_outline,
                    title: todo.title,
                    subtitle: '오늘 마감',
                    onTap: widget.onOpenTodo,
                  ),
                for (final schedule in todaySchedules.take(3))
                  _RowButton(
                    icon: Icons.schedule_outlined,
                    title: schedule.content,
                    subtitle: _timeLabel(schedule.scheduledAt),
                    onTap: widget.onOpenSchedule,
                  ),
              ],
            ),
            if ((summary?.recentMessages.isNotEmpty ?? false)) ...[
              SizedBox(height: 16),
              _SectionHeader(
                icon: Icons.forum_outlined,
                title: '최근 대화',
                countLabel: '${summary!.recentMessages.length}개',
              ),
              _Panel(
                children: [
                  for (final message in summary.recentMessages.take(4))
                    _RowButton(
                      icon: message.isDm ? Icons.person_outline : Icons.tag,
                      title: message.content.isEmpty
                          ? '첨부 파일'
                          : message.content,
                      subtitle:
                          '${message.authorDisplayName} · ${message.isDm ? 'DM' : '# ${message.channelName}'}',
                      trailingText: _timeLabel(message.createdAt),
                      onTap: () => widget.onOpenChannel(message.channelId),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final int value;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    borderRadius: BorderRadius.all(OchatRadius.control),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.all(OchatRadius.control),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 13),
        child: Column(
          children: [
            Icon(icon, color: context.colors.primary, size: 20),
            SizedBox(height: 6),
            Text(
              '$label $value',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    this.countLabel,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String? countLabel;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Icon(icon, size: 17, color: context.colors.primary),
        SizedBox(width: 7),
        Text(title, style: OchatText.heading3),
        if (countLabel != null) ...[
          SizedBox(width: 7),
          Text(
            countLabel!,
            style: TextStyle(color: context.colors.tertiaryText, fontSize: 12),
          ),
        ],
        Spacer(),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.all(OchatRadius.surface),
    ),
    child: Column(children: children),
  );
}

class _RowButton extends StatelessWidget {
  const _RowButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.trailingText,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final String? trailingText;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: Icon(icon, color: context.colors.secondaryText),
    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(
      subtitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: context.colors.tertiaryText),
    ),
    trailing:
        trailing ??
        (trailingText == null
            ? null
            : Text(
                trailingText!,
                style: TextStyle(
                  color: context.colors.tertiaryText,
                  fontSize: 11,
                ),
              )),
  );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});
  final int count;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: Color.fromARGB(255, 245, 46, 46),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      count > 99 ? '99+' : '$count',
      style: TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(18),
    child: Text(text, style: TextStyle(color: context.colors.tertiaryText)),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(bottom: 16),
    padding: EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: TextStyle(color: context.colors.secondaryText),
          ),
        ),
        TextButton(onPressed: onRetry, child: Text('다시 시도')),
      ],
    ),
  );
}
