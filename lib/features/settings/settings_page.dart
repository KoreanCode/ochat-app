import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'server_tools_page.dart';
import 'admin_page.dart';
import '../../core/widgets/ochat_switch.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/ochat_api.dart';
import '../../core/design/ochat_design.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/profile_avatar.dart';

enum _SettingsTab { profile, notifications, appearance, security, connection }

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.session});
  final OchatSession session;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  _SettingsTab _tab = _SettingsTab.profile;
  final _name = TextEditingController();
  final _server = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _appNotifications = true;
  bool _sound = true;
  bool _mentions = true;
  bool _directMessages = true;
  bool _channelMessages = false;
  bool _compact = false;
  bool _dnd = false;
  String _scheduleStart = '09:00', _scheduleEnd = '18:00';

  @override
  void initState() {
    super.initState();
    _name.text = widget.session.user?.displayName ?? '';
    _server.text = widget.session.serverUrl ?? '';
    _loadPreferences();
  }

  @override
  void dispose() {
    _name.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _appNotifications =
          prefs.getBool('settings.notifications.enabled') ?? true;
      _sound = prefs.getBool('settings.notifications.sound') ?? true;
      _mentions = prefs.getBool('settings.notifications.mentions') ?? true;
      _directMessages = prefs.getBool('settings.notifications.dm') ?? true;
      _channelMessages =
          prefs.getBool('settings.notifications.channel') ?? false;
      _compact = prefs.getBool('settings.appearance.compact') ?? false;
      _dnd = prefs.getBool('settings.notifications.dnd') ?? false;
      _scheduleStart =
          prefs.getString('settings.notifications.start') ?? '09:00';
      _scheduleEnd = prefs.getString('settings.notifications.end') ?? '18:00';
      _loading = false;
    });
  }

  Future<void> _saveBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    if (key == 'settings.appearance.compact') {
      await widget.session.setAppearance(compactMode: value);
    }
    if (key.startsWith('settings.notifications.')) {
      await widget.session.push.sync();
    }
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error
            ? context.colors.danger
            : context.colors.surfaceRaised,
      ),
    );
  }

  Future<void> _saveProfile() async {
    final displayName = _name.text.trim();
    if (displayName.isEmpty) return _showMessage('표시 이름을 입력해주세요.', error: true);
    final url = widget.session.serverUrl;
    if (url == null) return;
    setState(() => _saving = true);
    try {
      final user = await widget.session.api.updateProfile(
        url,
        displayName: displayName,
      );
      widget.session.updateUser(user);
      _showMessage('프로필을 저장했습니다.');
    } on ApiException catch (error) {
      _showMessage(error.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAvatar() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    final file = result != null && result.files.isNotEmpty
        ? result.files.first
        : null;
    final bytes = file?.bytes;
    if (file == null || bytes == null) return;
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      return _showMessage('프로필 사진은 5MB 이하만 선택할 수 있습니다.', error: true);
    }
    final url = widget.session.serverUrl;
    if (url == null) return;
    final extension = file.extension?.toLowerCase() ?? 'png';
    final mime = extension == 'jpg' ? 'image/jpeg' : 'image/$extension';
    setState(() => _saving = true);
    try {
      final user = await widget.session.api.updateProfile(
        url,
        avatar: 'data:$mime;base64,${base64Encode(bytes)}',
      );
      widget.session.updateUser(user);
      _showMessage('프로필 사진을 변경했습니다.');
    } on ApiException catch (error) {
      _showMessage(error.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surfaceRaised,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: SizedBox(width: 36, child: Divider(thickness: 3))),
              SizedBox(height: 12),
              Text('비밀번호 변경', style: OchatText.heading2),
              SizedBox(height: 16),
              TextField(
                controller: current,
                obscureText: true,
                decoration: InputDecoration(labelText: '현재 비밀번호'),
              ),
              SizedBox(height: 12),
              TextField(
                controller: next,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: '새 비밀번호 (8자 이상, 영문·숫자 포함)',
                ),
              ),
              SizedBox(height: 12),
              TextField(
                controller: confirm,
                obscureText: true,
                decoration: InputDecoration(labelText: '새 비밀번호 확인'),
              ),
              SizedBox(height: 20),
              FilledButton(
                onPressed: () async {
                  if (!RegExp(
                    r'^(?=.*[a-zA-Z])(?=.*\d).{8,256}$',
                  ).hasMatch(next.text)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('새 비밀번호는 8자 이상, 영문과 숫자 조합이어야 합니다.'),
                      ),
                    );
                    return;
                  }
                  if (next.text != confirm.text) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('새 비밀번호 확인이 일치하지 않습니다.')),
                    );
                    return;
                  }
                  try {
                    final url = widget.session.serverUrl;
                    if (url == null) return;
                    await widget.session.api.changePassword(
                      url,
                      currentPassword: current.text,
                      newPassword: next.text,
                    );
                    if (context.mounted) Navigator.pop(context, true);
                  } on ApiException catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(error.message)));
                    }
                  }
                },
                child: Text('비밀번호 변경'),
              ),
            ],
          ),
        ),
      ),
    );
    current.dispose();
    next.dispose();
    confirm.dispose();
    if (saved == true && mounted) _showMessage('비밀번호를 변경했습니다.');
  }

  Future<void> _saveServer() async {
    setState(() => _saving = true);
    try {
      await widget.session.saveServer(_server.text);
    } on ApiException catch (error) {
      _showMessage(error.message, error: true);
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _switchRow(
    String title,
    String subtitle,
    bool value,
    String key,
    ValueChanged<bool> update,
  ) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(
      subtitle,
      style: TextStyle(color: context.colors.tertiaryText, fontSize: 12),
    ),
    trailing: OchatSwitch(
      value: value,
      onChanged: (next) {
        setState(() => update(next));
        _saveBool(key, next);
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) return Center(child: CircularProgressIndicator());
    final user = widget.session.user;
    return Column(
      children: [
        Row(
          children: [
            TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ServerToolsPage(session: widget.session),
                ),
              ),
              icon: Icon(Icons.dns_outlined),
              label: Text('서버 상태'),
            ),
            if (['master', 'sub-master'].contains(widget.session.user?.role))
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => AdminPage(session: widget.session),
                  ),
                ),
                icon: Icon(Icons.admin_panel_settings_outlined),
                label: Text('관리자'),
              ),
          ],
        ),

        SizedBox(
          height: 54,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              for (final item in [
                (_SettingsTab.profile, '프로필', Icons.person_outline),
                (
                  _SettingsTab.notifications,
                  '알림',
                  Icons.notifications_outlined,
                ),
                (_SettingsTab.appearance, '화면', Icons.palette_outlined),
                (_SettingsTab.security, '보안', Icons.shield_outlined),
                (_SettingsTab.connection, '접속', Icons.link),
              ])
                Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: _tab == item.$1,
                    showCheckmark: false,
                    selectedColor: context.colors.primary,
                    backgroundColor: context.colors.surface,
                    side: BorderSide(color: context.colors.border),
                    labelStyle: TextStyle(
                      color: _tab == item.$1
                          ? context.colors.onPrimary
                          : context.colors.secondaryText,
                      fontWeight: FontWeight.w600,
                    ),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.$3,
                          size: 16,
                          color: _tab == item.$1
                              ? context.colors.onPrimary
                              : context.colors.secondaryText,
                        ),
                        SizedBox(width: 5),
                        Text(item.$2),
                      ],
                    ),
                    onSelected: (_) => setState(() => _tab = item.$1),
                  ),
                ),
            ],
          ),
        ),
        Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(20),
            child: switch (_tab) {
              _SettingsTab.profile => _profile(user),
              _SettingsTab.notifications => _notifications(),
              _SettingsTab.appearance => _appearance(),
              _SettingsTab.security => _security(),
              _SettingsTab.connection => _connection(),
            },
          ),
        ),
      ],
    );
  }

  Widget _profile(OchatUser? user) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('프로필', style: OchatText.heading2),
      SizedBox(height: 4),
      Text(
        '모바일에서 보이는 이름과 사진을 관리합니다.',
        style: TextStyle(color: context.colors.tertiaryText),
      ),
      SizedBox(height: 24),
      Center(
        child: InkWell(
          onTap: _saving ? null : _pickAvatar,
          borderRadius: BorderRadius.circular(42),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ProfileAvatar(
                name: user?.displayName ?? 'O',
                imageUrl: user?.avatar,
                serverUrl: widget.session.serverUrl,
                sessionCookie: widget.session.api.cookie,
                size: 84,
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: context.colors.primary,
                  child: Icon(
                    Icons.camera_alt_outlined,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      SizedBox(height: 14),
      Center(
        child: Text(
          '@${user?.username ?? '-'}',
          style: TextStyle(color: context.colors.tertiaryText),
        ),
      ),
      SizedBox(height: 26),
      TextField(
        controller: _name,
        maxLength: 64,
        decoration: InputDecoration(labelText: '표시 이름'),
      ),
      SizedBox(height: 12),
      FilledButton(
        onPressed: _saving ? null : _saveProfile,
        child: Text('프로필 저장'),
      ),
    ],
  );

  Widget _notifications() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('알림', style: OchatText.heading2),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('기기 푸시 알림 등록'),
        subtitle: Text(widget.session.push.status),
        trailing: Icon(Icons.notifications_active_outlined),
        onTap: () async {
          await widget.session.push.register();
          if (mounted) setState(() {});
        },
      ),
      SizedBox(height: 4),
      Text(
        '수신할 알림 종류를 이 기기에서 관리합니다.',
        style: TextStyle(color: context.colors.tertiaryText),
      ),
      SizedBox(height: 16),
      _switchRow(
        '앱 알림',
        '기기 알림 권한이 허용되어야 표시됩니다.',
        _appNotifications,
        'settings.notifications.enabled',
        (v) => _appNotifications = v,
      ),
      _switchRow(
        '알림 소리',
        '앱이 열려 있을 때 수신음을 재생합니다.',
        _sound,
        'settings.notifications.sound',
        (v) => _sound = v,
      ),
      _switchRow(
        '멘션',
        '@멘션 알림을 받습니다.',
        _mentions,
        'settings.notifications.mentions',
        (v) => _mentions = v,
      ),
      _switchRow(
        '다이렉트 메시지',
        '1:1 메시지 알림을 받습니다.',
        _directMessages,
        'settings.notifications.dm',
        (v) => _directMessages = v,
      ),
      _switchRow(
        '채널 메시지',
        '참여 채널의 모든 메시지를 받습니다.',
        _channelMessages,
        'settings.notifications.channel',
        (v) => _channelMessages = v,
      ),
      _switchRow(
        '알림 수신 시간 설정',
        '설정한 시간대에만 알림을 받습니다.',
        _dnd,
        'settings.notifications.dnd',
        (v) => _dnd = v,
      ),
      if (_dnd)
        Row(
          children: [
            for (final entry in {
              'start': _scheduleStart,
              'end': _scheduleEnd,
            }.entries)
              Expanded(
                child: TextButton(
                  onPressed: () async {
                    final parts = entry.value.split(':');
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                        hour: int.parse(parts[0]),
                        minute: int.parse(parts[1]),
                      ),
                    );
                    if (time == null) return;
                    final value =
                        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString(
                      'settings.notifications.${entry.key}',
                      value,
                    );
                    if (mounted) {
                      setState(() {
                        if (entry.key == 'start') {
                          _scheduleStart = value;
                        } else {
                          _scheduleEnd = value;
                        }
                      });
                    }
                    await widget.session.push.sync();
                  },
                  child: Text(
                    '${entry.key == 'start' ? '시작' : '종료'} ${entry.value}',
                  ),
                ),
              ),
          ],
        ),
    ],
  );

  Widget _appearance() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('화면', style: OchatText.heading2),
      DropdownButtonFormField<ThemeMode>(
        initialValue: widget.session.themeMode,
        decoration: InputDecoration(labelText: '테마'),
        items: [
          DropdownMenuItem(value: ThemeMode.dark, child: Text('다크')),
          DropdownMenuItem(value: ThemeMode.light, child: Text('라이트')),
          DropdownMenuItem(value: ThemeMode.system, child: Text('시스템')),
        ],
        onChanged: (v) {
          widget.session.setAppearance(mode: v);
        },
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('글자 크기'),
        subtitle: Slider(
          value: widget.session.textScale,
          min: .85,
          max: 1.3,
          divisions: 9,
          label: '${(widget.session.textScale * 100).round()}%',
          onChanged: (v) {
            widget.session.setAppearance(scale: v);
            setState(() {});
          },
        ),
      ),
      SizedBox(height: 4),
      Text(
        '채팅과 목록의 표시 방식을 관리합니다.',
        style: TextStyle(color: context.colors.tertiaryText),
      ),
      SizedBox(height: 16),
      _switchRow(
        '간결 모드',
        '메시지와 목록의 간격을 줄입니다.',
        _compact,
        'settings.appearance.compact',
        (v) => _compact = v,
      ),
    ],
  );

  Widget _security() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('보안', style: OchatText.heading2),
      SizedBox(height: 4),
      Text(
        '비밀번호와 로그인 상태를 관리합니다.',
        style: TextStyle(color: context.colors.tertiaryText),
      ),
      SizedBox(height: 20),
      OutlinedButton.icon(
        onPressed: _changePassword,
        icon: Icon(Icons.key_outlined),
        label: Text('비밀번호 변경'),
      ),
      SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: widget.session.logout,
        icon: Icon(Icons.logout, color: context.colors.danger),
        label: Text('로그아웃', style: TextStyle(color: context.colors.danger)),
      ),
    ],
  );

  Widget _connection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('서버 접속', style: OchatText.heading2),
      SizedBox(height: 4),
      Text(
        '현재 O\'chat 서버 주소를 변경할 수 있습니다. 변경 후 다시 로그인해야 합니다.',
        style: TextStyle(color: context.colors.tertiaryText),
      ),
      SizedBox(height: 20),
      Text('현재 서버', style: TextStyle(color: context.colors.secondaryText)),
      SizedBox(height: 6),
      SelectableText(
        widget.session.serverUrl ?? '(미설정)',
        style: TextStyle(color: context.colors.tertiaryText),
      ),
      SizedBox(height: 20),
      TextField(
        controller: _server,
        keyboardType: TextInputType.url,
        decoration: InputDecoration(
          labelText: '서버 주소',
          hintText: 'https://host.example.com',
        ),
      ),
      SizedBox(height: 12),
      FilledButton(
        onPressed: _saving ? null : _saveServer,
        child: Text('서버 주소 저장'),
      ),
    ],
  );
}
