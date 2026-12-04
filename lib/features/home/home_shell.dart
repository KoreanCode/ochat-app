import 'dart:async';
import '../activity/notifications_page.dart';
import '../activity/attendance_page.dart';
import '../chat/channel_settings_page.dart';

import 'package:flutter/material.dart';
import '../../core/data/user_repository.dart';
import '../../core/design/ochat_design.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';
import '../../core/session/session_api.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/action_dialogs.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_page.dart';
import '../chat/search_page.dart';
import 'home_dashboard.dart';
import '../settings/settings_page.dart';
import '../todo/todo_page.dart';
import '../files/files_page.dart';
import '../schedule/schedule_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.session});
  final OchatSession session;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late final ChatController chat;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int index = 0;
  bool showingSettings = false;
  String? overlayPage;
  Timer? _connectionTimer;
  bool _retryingConnection = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    chat = ChatController(widget.session)
      ..onScheduleAlertReceived = _showScheduleAlert
      ..start();
    widget.session.push.onOpenChannel = _openChatFromHome;
    widget.session.push.openPending();
    _connectionTimer = Timer.periodic(
      Duration(seconds: 10),
      (_) => widget.session.retryServerConnection(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectionTimer?.cancel();
    widget.session.push.onOpenChannel = null;
    chat.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    chat.setAppActive(state == AppLifecycleState.resumed);
  }

  void _showScheduleAlert(OchatSchedule schedule) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('일정 알림: ${schedule.content}'),
        action: schedule.channelId.isEmpty
            ? null
            : SnackBarAction(
                label: '채널 열기',
                onPressed: () => _openChatFromHome(schedule.channelId),
              ),
      ),
    );
  }

  Future<void> _retryConnection() async {
    setState(() => _retryingConnection = true);
    final connected = await widget.session.retryServerConnection();
    if (mounted) {
      setState(() => _retryingConnection = false);
      if (connected) {
        chat.start();
      }
    }
  }

  Future<void> _openChatFromHome(String channelId) async {
    final channel = chat.channels
        .where((item) => item.id == channelId)
        .firstOrNull;
    final direct = chat.directChannels
        .where((item) => item.id == channelId)
        .firstOrNull;
    setState(() {
      index = 2;
      overlayPage = null;
      showingSettings = false;
    });
    if (channel != null) {
      await chat.selectChannel(channel);
    } else if (direct != null) {
      await chat.selectDirectChannel(direct);
    } else {
      await chat.selectChannel(OchatChannel(id: channelId, name: '채팅'));
    }
  }

  void _handleSystemBack() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (overlayPage != null || showingSettings) {
      setState(() {
        overlayPage = null;
        showingSettings = false;
      });
    } else if (index == 2 && chat.selectedChannel != null) {
      chat.showChannelList();
    } else if (index != 0) {
      setState(() => index = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    const tabs = [
      ('홈', Icons.home_outlined),
      ('출결', Icons.how_to_reg_outlined),
      ('채팅', Icons.forum_outlined),
      ('할 일', Icons.check_circle_outline),
      ('일정', Icons.calendar_month_outlined),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleSystemBack();
      },
      child: AnimatedBuilder(
        animation: Listenable.merge([chat, widget.session]),
        builder: (context, _) => Stack(
          children: [
            Scaffold(
              key: _scaffoldKey,
              appBar: AppBar(
                title: overlayPage == 'files'
                    ? Text('파일함')
                    : overlayPage == 'schedules'
                    ? Text('일정')
                    : showingSettings
                    ? Text('설정')
                    : index == 2 && chat.selectedChannel != null
                    ? Row(
                        children: [
                          Icon(
                            Icons.tag,
                            color: context.colors.primary,
                            size: 20,
                          ),
                          SizedBox(width: OchatSpace.x2),
                          Expanded(
                            child: Text(
                              chat.selectedChannel?.label ?? '채팅',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Text(tabs[index].$1),
                leading: overlayPage != null || showingSettings
                    ? IconButton(
                        icon: Icon(Icons.arrow_back),
                        tooltip: '채팅으로 돌아가기',
                        onPressed: () => setState(() {
                          showingSettings = false;
                          overlayPage = null;
                        }),
                      )
                    : index == 2 && chat.selectedChannel != null
                    ? Builder(
                        builder: (context) => IconButton(
                          icon: Icon(Icons.arrow_back),
                          tooltip: '채널 목록',
                          onPressed: () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            chat.showChannelList();
                          },
                        ),
                      )
                    : Builder(
                        builder: (context) => IconButton(
                          icon: Icon(Icons.menu),
                          tooltip: '메뉴',
                          onPressed: () => Scaffold.of(context).openDrawer(),
                        ),
                      ),
                actions: [
                  IconButton(
                    icon: Icon(Icons.notifications_none),
                    tooltip: '알림',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => NotificationsPage(
                          session: widget.session,
                          onOpenChannel: _openChatFromHome,
                        ),
                      ),
                    ),
                  ),
                  if (overlayPage == null &&
                      !showingSettings &&
                      index == 2 &&
                      chat.selectedChannel != null) ...[
                    IconButton(
                      icon: Icon(Icons.search),
                      tooltip: '채팅 검색',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => SearchPage(
                            chat: chat,
                            onOpenChannel: _openChatFromHome,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.group_outlined),
                      tooltip: '참여자',
                      onPressed: () => chat.selectedChannel?.isPrivate == true
                          ? Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => ChannelSettingsPage(
                                  chat: chat,
                                  channel: chat.selectedChannel!,
                                ),
                              ),
                            )
                          : _showParticipants(context),
                    ),
                    PopupMenuButton<String>(
                      tooltip: '채팅 메뉴',
                      onSelected: (action) {
                        if (action == 'settings' &&
                            chat.selectedChannel != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => ChannelSettingsPage(
                                chat: chat,
                                channel: chat.selectedChannel!,
                              ),
                            ),
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'settings', child: Text('채널 설정')),
                      ],
                    ),
                  ],
                ],
              ),
              onDrawerChanged: (open) {
                if (open) chat.setViewportAtLatest(false);
                chat.notifyListeners();
              },
              drawer: overlayPage == null && !showingSettings
                  ? ChannelDrawer(
                      controller: chat,
                      onClose: () {
                        Navigator.pop(context);
                        setState(() => index = 2);
                      },
                      onOpenSettings: () => setState(() {
                        overlayPage = null;
                        showingSettings = true;
                      }),
                      onOpenFiles: () => setState(() {
                        showingSettings = false;
                        overlayPage = 'files';
                      }),
                    )
                  : null,
              body: overlayPage == 'files'
                  ? FilesPage(session: widget.session)
                  : overlayPage == 'schedules'
                  ? SchedulePage(
                      session: widget.session,
                      chat: chat,
                      onOpenChannel: _openChatFromHome,
                    )
                  : showingSettings
                  ? SettingsPage(session: widget.session)
                  : switch (index) {
                      0 => HomeDashboard(
                        session: widget.session,
                        chat: chat,
                        onOpenChannel: _openChatFromHome,
                        onOpenTodo: () => setState(() => index = 3),
                        onOpenSchedule: () => setState(() => index = 4),
                      ),
                      1 => AttendancePage(session: widget.session),
                      2 =>
                        chat.selectedChannel == null
                            ? ChannelDrawer(
                                asPage: true,
                                controller: chat,
                                onClose: () {},
                                onOpenSettings: () =>
                                    setState(() => showingSettings = true),
                                onOpenFiles: () =>
                                    setState(() => overlayPage = 'files'),
                              )
                            : ChatPage(
                                controller: chat,
                                session: widget.session,
                              ),
                      3 => TodoPage(session: widget.session),
                      4 => SchedulePage(
                        session: widget.session,
                        chat: chat,
                        onOpenChannel: _openChatFromHome,
                      ),
                      _ => Center(
                        child: Text(
                          '페이지를 선택해주세요.',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    },
              bottomNavigationBar:
                  index == 2 &&
                      chat.selectedChannel != null &&
                      !showingSettings &&
                      overlayPage == null
                  ? null
                  : NavigationBar(
                      selectedIndex: index,
                      onDestinationSelected: (value) {
                        setState(() {
                          showingSettings = false;
                          overlayPage = null;
                          index = value;
                        });
                        if (value == 2) {
                          chat.showChannelList();
                        }
                      },
                      destinations: [
                        for (final tab in tabs)
                          NavigationDestination(
                            icon: _TabIconWithBadge(
                              icon: tab.$2,
                              count: tab.$1 == '채팅'
                                  ? chat.unreadChannelCounts.values.fold<int>(
                                      0,
                                      (a, b) => a + b,
                                    )
                                  : 0,
                            ),
                            selectedIcon: _TabBounceIcon(
                              icon: _selectedTabIcon(tab.$1),
                              badgeCount: tab.$1 == '채팅'
                                  ? chat.unreadChannelCounts.values.fold<int>(
                                      0,
                                      (a, b) => a + b,
                                    )
                                  : 0,
                              key: ValueKey(tab.$1),
                            ),
                            label: tab.$1,
                          ),
                      ],
                    ),
            ),
            if (widget.session.serverUnavailable)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 360,
                        maxHeight: MediaQuery.sizeOf(context).height - 48,
                      ),
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(24),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: context.colors.surfaceRaised,
                            borderRadius: BorderRadius.all(OchatRadius.dialog),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.cloud_off_outlined,
                                size: 34,
                                color: context.colors.primary,
                              ),
                              SizedBox(height: 12),
                              Text(
                                '서버 연결 안 됨',
                                textAlign: TextAlign.center,
                                style: OchatText.heading3,
                              ),
                              SizedBox(height: 7),
                              Text(
                                '서버 또는 네트워크 연결을 확인한 뒤 다시 시도해주세요.',
                                textAlign: TextAlign.center,
                                style: OchatText.body.copyWith(
                                  color: context.colors.secondaryText,
                                ),
                              ),
                              SizedBox(height: 18),
                              FilledButton.icon(
                                onPressed: _retryingConnection
                                    ? null
                                    : _retryConnection,
                                icon: _retryingConnection
                                    ? SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: context.colors.onPrimary,
                                        ),
                                      )
                                    : Icon(Icons.refresh),
                                label: Text(
                                  _retryingConnection ? '연결 확인 중...' : '새로고침',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showParticipants(
    BuildContext context,
  ) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: context.colors.surfaceRaised,
    builder: (context) => SafeArea(
      child: SizedBox(
        height: 420,
        child: FutureBuilder<List<OchatUser>>(
          future: chat.participants(),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return Center(child: CircularProgressIndicator());
            }
            final users = snapshot.data ?? [];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    OchatSpace.x4,
                    OchatSpace.x2,
                    OchatSpace.x4,
                    OchatSpace.x3,
                  ),
                  child: Text('참여자', style: OchatText.heading2),
                ),
                Expanded(
                  child: users.isEmpty
                      ? Center(child: Text('표시할 참여자가 없습니다.'))
                      : ListView.separated(
                          itemCount: users.length,
                          separatorBuilder: (_, _) => Divider(height: 1),
                          itemBuilder: (context, index) {
                            final user = users[index];
                            return ListTile(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: OchatSpace.x4,
                                vertical: OchatSpace.x2,
                              ),
                              leading: ProfileAvatar(
                                name: user.displayName,
                                imageUrl: user.avatar,
                                session: widget.session,
                              ),
                              onTap: () async {
                                try {
                                  final avatar = await UserRepository(
                                    SessionApi(widget.session),
                                  ).avatar(user.username);
                                  if (!context.mounted) return;
                                  await showDialog<void>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: Text(user.displayName),
                                      content: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          ProfileAvatar(
                                            name: user.displayName,
                                            imageUrl: avatar,
                                            session: widget.session,
                                            size: 96,
                                          ),
                                          const SizedBox(height: 16),
                                          Text('@${user.username}'),
                                        ],
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          child: const Text('닫기'),
                                        ),
                                      ],
                                    ),
                                  );
                                } catch (e) {
                                  if (context.mounted) showFailure(context, e);
                                }
                              },
                              title: Text(user.displayName),
                              subtitle: Text(
                                '@${user.username}',
                                style: TextStyle(
                                  color: context.colors.tertiaryText,
                                ),
                              ),
                              trailing:
                                  user.username == widget.session.user?.username
                                  ? Text(
                                      '나',
                                      style: TextStyle(
                                        color: context.colors.tertiaryText,
                                      ),
                                    )
                                  : IconButton(
                                      icon: Icon(Icons.send_outlined),
                                      tooltip: '${user.displayName}에게 DM 보내기',
                                      onPressed: () async {
                                        Navigator.pop(context);
                                        await chat.openDirectMessage(user);
                                      },
                                    ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

IconData _selectedTabIcon(String label) => switch (label) {
  '홈' => Icons.home,
  '채팅' => Icons.forum,
  '할 일' => Icons.check_circle,
  '출결' => Icons.how_to_reg,
  '일정' => Icons.calendar_month,
  _ => Icons.circle,
};

class _TabBounceIcon extends StatelessWidget {
  const _TabBounceIcon({super.key, required this.icon, this.badgeCount = 0});
  final IconData icon;
  final int badgeCount;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: Duration(milliseconds: 280),
    curve: Curves.elasticOut,
    tween: Tween(begin: .76, end: 1),
    builder: (context, scale, child) =>
        Transform.scale(scale: scale, child: child),
    child: _TabIconWithBadge(icon: icon, count: badgeCount),
  );
}

class _TabIconWithBadge extends StatelessWidget {
  const _TabIconWithBadge({required this.icon, required this.count});
  final IconData icon;
  final int count;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Icon(icon),
      if (count > 0)
        Positioned(
          right: -9,
          top: -7,
          child: Container(
            constraints: BoxConstraints(minWidth: 16, minHeight: 16),
            padding: EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Color.fromARGB(255, 245, 46, 46),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              count > 99 ? '99+' : '$count',
              style: TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
          ),
        ),
    ],
  );
}
