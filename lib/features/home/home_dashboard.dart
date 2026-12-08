import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ochat_ui.dart';
import '../../core/session/ochat_session.dart';
import '../chat/presentation/channel_directory_view_model.dart';
import 'presentation/home_dashboard_view_model.dart';

class HomeDashboard extends ConsumerStatefulWidget {
  const HomeDashboard({
    super.key,
    required this.session,
    required this.onOpenChannel,
    required this.onOpenTodo,
    required this.onOpenSchedule,
  });
  final OchatSession session;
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

  String _roomName(ChannelDirectoryState directory, String channelId) {
    for (final channel in directory.channels) {
      if (channel.id == channelId) return '# ${channel.label}';
    }
    for (final channel in directory.directChannels) {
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
    final directory = ref.watch(channelDirectoryProvider(widget.session));
    final unreadTotal = directory.unreadTotal;
    final unreadRooms =
        directory.unreadCounts.entries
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
            Padding(padding: EdgeInsets.all(40), child: const OchatLoading())
          else ...[
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: OchatSpace.x4),
                child: OchatBanner(message: state.error!, onAction: load),
              ),
            if (unreadRooms.isNotEmpty) ...[
              OchatSectionHeader(
                icon: Icons.mark_chat_unread_outlined,
                title: '새 메시지',
                countLabel: '${unreadRooms.length}개 대화',
                actionLabel: '채팅 열기',
                onAction: () => widget.onOpenChannel(unreadRooms.first.key),
              ),
              OchatPanel(
                children: [
                  for (final room in unreadRooms.take(3))
                    _RowButton(
                      icon: Icons.tag,
                      title: _roomName(directory, room.key),
                      subtitle: '읽지 않은 메시지 ${room.value}개',
                      trailing: OchatCountBadge(count: room.value),
                      onTap: () => widget.onOpenChannel(room.key),
                    ),
                ],
              ),
              SizedBox(height: 16),
            ],
            OchatSectionHeader(
              icon: Icons.assignment_turned_in_outlined,
              title: '오늘 업데이트',
              countLabel: '오늘 ${todayTodos.length + todaySchedules.length}개',
            ),
            OchatPanel(
              children: [
                if (todayTodos.isEmpty && todaySchedules.isEmpty)
                  const OchatEmpty('오늘 마감 또는 예정된 항목이 없습니다.'),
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
              OchatSectionHeader(
                icon: Icons.forum_outlined,
                title: '최근 대화',
                countLabel: '${summary!.recentMessages.length}개',
              ),
              OchatPanel(
                children: [
                  for (final message in summary.recentMessages.take(4))
                    _RowButton(
                      icon: message.isDm ? Icons.person_outline : Icons.tag,
                      title: message.content.isEmpty
                          ? '첨부 파일'
                          : message.content,
                      subtitle:
                          '${message.authorDisplayName}, ${message.isDm ? 'DM' : '# ${message.channelName}'}',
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
