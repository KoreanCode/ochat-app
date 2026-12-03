import 'dart:convert';
import 'dart:io';
import 'package:ochat_app/core/api/ochat_api.dart';

// Runs only against the disposable local QA server, never the user's main data.
Future<void> main(List<String> args) async {
  if (args.length != 1) {
    throw ArgumentError('Provide the temporary QA credentials file.');
  }
  const url = 'http://127.0.0.1:4107';
  final password =
      (jsonDecode(await File(args.single).readAsString()) as Map)['password']
          as String;
  final owner = OchatApi(), viewer = OchatApi();
  var checks = 0;
  void check(bool value, String name) {
    if (!value) throw StateError(name);
    checks++;
    stdout.writeln('PASS $name');
  }

  await owner.login(url, 'qa_owner', password, force: true);
  await viewer.login(url, 'qa_viewer', password, force: true);
  check((await owner.currentUser(url)).role == 'master', 'login and session');
  final channel = await owner.createChannel(url, 'Flutter QA', isPrivate: true);
  final path = '/api/channels/${channel.id}';
  await owner.request(
    url,
    '$path/members',
    method: 'POST',
    body: {
      'usernames': ['qa_viewer'],
    },
  );
  check(
    ((await viewer.request(url, '$path/members'))['members'] as List).length ==
        2,
    'private channel membership',
  );
  await owner.request(
    url,
    '$path/alias',
    method: 'PUT',
    body: {'alias': 'QA alias'},
  );
  await owner.request(
    url,
    '/api/channels/order',
    method: 'PUT',
    body: {
      'orderedIds': [channel.id],
    },
  );
  check(
    (await owner.channels(url)).any((c) => c.label == 'QA alias'),
    'channel alias and order',
  );
  await owner.request(
    url,
    '/api/notification-mutes/${channel.id}',
    method: 'PUT',
    body: {'muted': true},
  );
  check(
    ((await owner.request(url, '/api/notification-mutes'))['mutedChannelIds']
            as List)
        .contains(channel.id),
    'channel mute',
  );
  await owner.request(
    url,
    '/api/notification-mutes/${channel.id}',
    method: 'DELETE',
  );
  final home = await owner.request(url, '/api/drive/home');
  final roots = home['rootFolders'] as List;
  check(roots.isNotEmpty, 'drive home includes system folders');
  final system = roots.first['id'];
  final systemPermissions = await owner.request(
    url,
    '/api/drive/items/folder/$system/permissions',
  );
  check(systemPermissions['item'] != null, 'system folder sharing');
  final folder =
      (await owner.request(
            url,
            '/api/drive/folders',
            method: 'POST',
            body: {'name': 'QA folder', 'parentId': null},
          ))['folder']
          as Map;
  final permissions = '/api/drive/items/folder/${folder['id']}';
  await owner.request(
    url,
    '$permissions/general-access',
    method: 'PUT',
    body: {'mode': 'restricted'},
  );
  await owner.request(
    url,
    '$permissions/permissions/user/qa_viewer',
    method: 'PUT',
    body: {'role': 'viewer'},
  );
  check(
    (await viewer.request(url, '$permissions/permissions'))['canManage'] ==
        false,
    'viewer cannot manage sharing',
  );
  var forbidden = false;
  try {
    await viewer.request(
      url,
      '$permissions/general-access',
      method: 'PUT',
      body: {'mode': 'everyone-editor'},
    );
  } on ApiException {
    forbidden = true;
  }
  check(
    forbidden && (await viewer.currentUser(url)).username == 'qa_viewer',
    '403 keeps login session',
  );
  await owner.uploadDriveFiles(url, [
    (name: 'qa.txt', bytes: utf8.encode('Flutter QA')),
  ], folderId: folder['id'].toString());
  var browse = await owner.driveBrowse(url, folderId: folder['id'].toString());
  check(browse.files.length == 1, 'drive upload');
  final file = browse.files.single;
  await owner.request(
    url,
    '/api/drive/files/${file.id}',
    method: 'PATCH',
    body: {'name': 'renamed.txt'},
  );
  await owner.toggleDriveFavorite(url, file);
  check(
    (await owner.driveBrowse(
      url,
      view: 'favorites',
    )).files.any((f) => f.id == file.id),
    'file rename and favorite',
  );
  await owner.request(
    url,
    '/api/drive/items/delete',
    method: 'POST',
    body: {
      'fileIds': [file.id],
      'folderIds': [],
    },
  );
  check(
    (await owner.driveBrowse(
      url,
      view: 'trash',
    )).files.any((f) => f.id == file.id),
    'bulk delete to trash',
  );
  await owner.request(
    url,
    '/api/drive/files/${file.id}/restore',
    method: 'POST',
  );
  check(
    (await owner.driveBrowse(
      url,
      folderId: folder['id'].toString(),
    )).files.isNotEmpty,
    'restore file',
  );
  final now = DateTime.now().add(const Duration(hours: 1));
  final schedule = await owner.saveSchedule(
    url,
    content: 'QA schedule',
    scheduledAt: now,
    endAt: now.add(const Duration(hours: 1)),
    channelId: channel.id,
  );
  check(
    schedule.channelId == channel.id && schedule.createdBy == 'qa_owner',
    'schedule channel and author',
  );
  await owner.saveSchedule(
    url,
    id: schedule.id,
    content: 'QA changed',
    scheduledAt: now,
    endAt: now.add(const Duration(hours: 2)),
    channelId: channel.id,
  );
  await owner.deleteSchedule(url, schedule.id);
  final todo = await owner.saveTodo(
    url,
    title: 'QA todo',
    description: 'test',
    priority: 'medium',
    category: '기타',
  );
  check((await owner.todos(url)).any((t) => t.id == todo.id), 'todo CRUD');
  await owner.deleteTodo(url, todo.id);
  await owner.request(url, '/api/attendance/clock-in', method: 'POST');
  await owner.request(url, '/api/attendance/clock-out', method: 'POST');
  check(
    (await owner.request(url, '/api/attendance/today'))['record']['clockOut'] !=
        null,
    'clock in and out',
  );
  check(
    (await owner.request(url, '/api/notifications'))['notifications'] is List,
    'notification list',
  );
  check(
    (await owner.request(url, '/api/admin/storage'))['storage'] != null,
    'admin storage',
  );
  check(
    (await owner.request(url, '/api/admin/audit-logs'))['logs'] is List,
    'audit logs',
  );
  await owner.request(
    url,
    '$path/owner',
    method: 'PUT',
    body: {'username': 'qa_viewer'},
  );
  check(
    ((await viewer.request(url, '$path/members'))['members'] as List).any(
      (m) => m['username'] == 'qa_viewer' && m['role'] == 'owner',
    ),
    'transfer channel owner',
  );
  await owner.request(
    url,
    '$permissions/transfer-owner',
    method: 'POST',
    body: {'username': 'qa_viewer'},
  );
  check(
    (await viewer.request(url, '$permissions/permissions'))['canOwn'] == true,
    'transfer folder owner',
  );
  stdout.writeln('$checks integration checks passed.');
}
