import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import '../models/ochat_models.dart';
import '../network/api_errors.dart';
import '../network/dio_http_client.dart';

export '../network/api_errors.dart';

class OchatApi {
  OchatApi({Dio? dio}) : _client = DioHttpClient(dio: dio);
  final DioHttpClient _client;
  void cancelPendingRequests() => _client.cancelPendingRequests();
  void dispose() => _client.close();

  Future<Map<String, dynamic>> request(
    String serverUrl,
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final request = http.Request(method, Uri.parse('$serverUrl$path'));
    request.headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);
    final response = await http.Response.fromStream(
      await _client.send(request),
    );
    if (response.statusCode == 401) throw ApiUnauthorizedException();
    final data = _decode(response);
    if (response.statusCode == 403) {
      throw ApiForbiddenException((data['error'] ?? '권한이 없습니다.').toString());
    }
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        data['success'] == false) {
      throw ApiException(
        (data['error'] ?? '요청에 실패했습니다 (${response.statusCode}).').toString(),
      );
    }
    return data;
  }

  String? cookie;
  Map<String, String> get headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'Cookie': ?cookie,
  };
  Future<OchatUser> currentUser(String serverUrl) async {
    final response = await _client.get(
      Uri.parse('$serverUrl/api/auth/me'),
      headers: headers,
    );
    if (_isUnauthorized(response)) throw ApiUnauthorizedException();
    final data = _decode(response);
    if (!_isSuccess(response, data) || data['user'] is! Map) {
      throw const ApiException('세션을 확인할 수 없습니다.');
    }
    return OchatUser.fromJson(Map<String, dynamic>.from(data['user'] as Map));
  }

  Future<OchatUser> login(
    String serverUrl,
    String username,
    String password, {
    required bool force,
  }) async {
    final response = await _client.post(
      Uri.parse('$serverUrl/api/auth/login'),
      headers: headers,
      body: jsonEncode({
        'username': username.trim(),
        'password': password,
        'force': force,
        'clientType': 'mobile',
      }),
    );
    final data = _decode(response);
    if (response.statusCode == 409 && data['alreadyOnline'] == true) {
      throw const AlreadyOnlineException();
    }
    if (!_isSuccess(response, data)) {
      throw ApiException((data['error'] ?? '로그인에 실패했습니다.').toString());
    }
    final setCookie = response.headers['set-cookie'];
    if (setCookie != null && setCookie.isNotEmpty) {
      cookie = setCookie.split(';').first;
    }
    return currentUser(serverUrl);
  }

  Future<void> logout(String serverUrl) async {
    await _client.post(
      Uri.parse('$serverUrl/api/auth/logout'),
      headers: headers,
    );
  }

  Future<OchatUser> updateProfile(
    String serverUrl, {
    String? displayName,
    String? avatar,
  }) async {
    final response = await _client.put(
      Uri.parse('$serverUrl/api/auth/profile'),
      headers: headers,
      body: jsonEncode({'displayName': ?displayName, 'avatar': ?avatar}),
    );
    _throwForResponse(response, '프로필을 저장하지 못했습니다.');
    final data = _decode(response);
    if (data['user'] is Map) {
      return OchatUser.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    }
    final current = await currentUser(serverUrl);
    return current;
  }

  Future<void> changePassword(
    String serverUrl, {
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _client.post(
      Uri.parse('$serverUrl/api/auth/change-password'),
      headers: headers,
      body: jsonEncode({
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      }),
    );
    _throwForResponse(response, '비밀번호를 변경하지 못했습니다.');
  }

  Future<OchatDashboardSummary> dashboardSummary(String serverUrl) async {
    final response = await _client.get(
      Uri.parse('$serverUrl/api/dashboard/summary?todoLimit=4&messageLimit=6'),
      headers: headers,
    );
    _throwForResponse(response, '홈 정보를 불러오지 못했습니다.');
    return OchatDashboardSummary.fromJson(_decode(response));
  }

  Future<List<OchatSchedule>> mySchedules(String serverUrl) async {
    final response = await _client.get(
      Uri.parse('$serverUrl/api/schedules/mine'),
      headers: headers,
    );
    _throwForResponse(response, '일정을 불러오지 못했습니다.');
    final values = _decode(response)['schedules'];
    if (values is! List) return const [];
    return values
        .whereType<Map>()
        .map(
          (value) => OchatSchedule.fromJson(Map<String, dynamic>.from(value)),
        )
        .toList();
  }

  Future<OchatSchedule> saveSchedule(
    String serverUrl, {
    String? id,
    required String content,
    required DateTime scheduledAt,
    required DateTime endAt,
    required String channelId,
  }) async {
    final uri = Uri.parse(
      '$serverUrl/api/schedules${id == null ? '' : '/${Uri.encodeComponent(id)}'}',
    );
    final body = jsonEncode({
      'content': content,
      'scheduledAt': scheduledAt.toUtc().toIso8601String(),
      'endAt': endAt.toUtc().toIso8601String(),
      'channelId': channelId,
    });
    final response = id == null
        ? await _client.post(uri, headers: headers, body: body)
        : await _client.put(uri, headers: headers, body: body);
    _throwForResponse(response, '일정을 저장하지 못했습니다.');
    final value = _decode(response)['schedule'];
    if (value is! Map) throw const ApiException('저장된 일정 정보를 받지 못했습니다.');
    return OchatSchedule.fromJson(Map<String, dynamic>.from(value));
  }

  Future<void> deleteSchedule(String serverUrl, String id) async {
    final response = await _client.delete(
      Uri.parse('$serverUrl/api/schedules/${Uri.encodeComponent(id)}'),
      headers: headers,
    );
    _throwForResponse(response, '일정을 삭제하지 못했습니다.');
  }

  Future<({List<OchatDriveFolder> folders, List<OchatDriveFile> files})>
  driveBrowse(
    String serverUrl, {
    String view = 'folder',
    String? folderId,
    String query = '',
  }) async {
    final params = <String, String>{
      'view': view,
      'folderId': ?folderId,
      if (query.isNotEmpty) 'q': query,
    };
    final response = await _client.get(
      Uri.parse('$serverUrl/api/drive/browse').replace(queryParameters: params),
      headers: headers,
    );
    _throwForResponse(response, '파일 목록을 불러오지 못했습니다.');
    final data = _decode(response);
    return (
      folders: (data['folders'] as List? ?? const [])
          .whereType<Map>()
          .map((v) => OchatDriveFolder.fromJson(Map<String, dynamic>.from(v)))
          .toList(),
      files: (data['files'] as List? ?? const [])
          .whereType<Map>()
          .map((v) => OchatDriveFile.fromJson(Map<String, dynamic>.from(v)))
          .toList(),
    );
  }

  Future<void> uploadDriveFiles(
    String serverUrl,
    List<({String name, List<int> bytes})> files, {
    String? folderId,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$serverUrl/api/drive/upload'),
    );
    request.headers.addAll(headers..remove('Content-Type'));
    if (folderId != null) request.fields['folderId'] = folderId;
    for (final file in files) {
      request.files.add(
        http.MultipartFile.fromBytes('files', file.bytes, filename: file.name),
      );
    }
    final response = await http.Response.fromStream(
      await _client.send(request),
    );
    _throwForResponse(response, '파일을 업로드하지 못했습니다.');
  }

  Future<void> toggleDriveFavorite(
    String serverUrl,
    OchatDriveFile file,
  ) async {
    final response = await _client.put(
      Uri.parse(
        '$serverUrl/api/drive/files/${Uri.encodeComponent(file.id)}/favorite',
      ),
      headers: headers,
      body: jsonEncode({'favorite': !file.isFavorite}),
    );
    _throwForResponse(response, '즐겨찾기를 변경하지 못했습니다.');
  }

  /// 인증이 필요한 파일 본문을 받는다.
  ///
  /// [urlOrPath]가 이 서버의 주소나 경로이면 그대로 쓰고, 다른 서버 주소이거나
  /// 비어 있으면 [fallbackPath]를 쓴다. 쿠키는 이 서버로 가는 요청에만 붙인다.
  Future<List<int>> download(
    String serverUrl,
    String urlOrPath, {
    String? fallbackPath,
  }) async {
    final base = Uri.parse(serverUrl);
    Uri? target;
    if (urlOrPath.startsWith('/')) {
      target = Uri.parse('$serverUrl$urlOrPath');
    } else if (urlOrPath.isNotEmpty) {
      final parsed = Uri.tryParse(urlOrPath);
      if (parsed != null && parsed.hasScheme && parsed.origin == base.origin) {
        target = parsed;
      } else if (parsed != null && parsed.hasScheme && fallbackPath == null) {
        target = parsed;
      }
    }
    target ??= fallbackPath == null
        ? null
        : Uri.parse('$serverUrl$fallbackPath');
    if (target == null) throw const ApiException('파일 주소가 올바르지 않습니다.');
    final sameServer = target.origin == base.origin;
    final response = await _client.get(
      target,
      headers: {if (sameServer && cookie != null) 'Cookie': cookie!},
    );
    if (sameServer && response.statusCode == 401) {
      throw ApiUnauthorizedException();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const ApiException('파일을 다운로드하지 못했습니다.');
    }
    return response.bodyBytes;
  }

  Future<http.Response> _todoResponse(
    String url, {
    String method = 'GET',
    Map<String, dynamic>? body,
    CancelToken? cancelToken,
  }) async {
    final request = http.Request(method, Uri.parse(url));
    request.headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);
    return http.Response.fromStream(
      await _client.sendWithToken(request, cancelToken: cancelToken),
    );
  }

  Future<List<OchatTodo>> todos(
    String serverUrl, {
    CancelToken? cancelToken,
  }) async {
    final response = await _todoResponse(
      '$serverUrl/api/todos',
      cancelToken: cancelToken,
    );
    _throwForResponse(response, '할 일을 불러오지 못했습니다.');
    final values = _decode(response)['todos'];
    if (values is! List) return const [];
    return values
        .whereType<Map>()
        .map((value) => OchatTodo.fromJson(Map<String, dynamic>.from(value)))
        .toList();
  }

  Future<OchatTodo> saveTodo(
    String serverUrl, {
    String? id,
    required String title,
    required String description,
    required String priority,
    required String category,
    DateTime? dueDate,
    String? status,
    CancelToken? cancelToken,
  }) async {
    final dueDateValue = dueDate == null
        ? null
        : '${dueDate.year.toString().padLeft(4, '0')}-${dueDate.month.toString().padLeft(2, '0')}-${dueDate.day.toString().padLeft(2, '0')}';
    final endpoint = id == null
        ? '$serverUrl/api/todos'
        : '$serverUrl/api/todos/${Uri.encodeComponent(id)}';
    final response = await _todoResponse(
      endpoint,
      method: id == null ? 'POST' : 'PUT',
      cancelToken: cancelToken,
      body: {
        'title': title,
        'description': description,
        'priority': priority,
        'category': category,
        'dueDate': dueDateValue,
        // Creation always starts active in the existing server contract.
        if (id != null && status != null) 'status': status,
      },
    );
    _throwForResponse(response, '할 일을 저장하지 못했습니다.');
    final todo = _decode(response)['todo'];
    if (todo is! Map) throw const ApiException('저장된 할 일 정보를 받지 못했습니다.');
    return OchatTodo.fromJson(Map<String, dynamic>.from(todo));
  }

  Future<void> deleteTodo(
    String serverUrl,
    String id, {
    CancelToken? cancelToken,
  }) async {
    final response = await _todoResponse(
      '$serverUrl/api/todos/${Uri.encodeComponent(id)}',
      method: 'DELETE',
      cancelToken: cancelToken,
    );
    _throwForResponse(response, '할 일을 삭제하지 못했습니다.');
  }

  Future<List<OchatChannel>> channels(String serverUrl) async {
    final response = await _client.get(
      Uri.parse('$serverUrl/api/channels'),
      headers: headers,
    );
    _throwForResponse(response, '채널 목록을 불러오지 못했습니다.');
    final values = _decode(response)['channels'];
    if (values is! List) throw const ApiException('채널 목록 응답이 올바르지 않습니다.');
    return values
        .whereType<Map>()
        .map((value) => OchatChannel.fromJson(Map<String, dynamic>.from(value)))
        .where((channel) => channel.id.isNotEmpty)
        .toList();
  }

  Future<OchatChannel> createChannel(
    String serverUrl,
    String name, {
    bool isPrivate = false,
  }) async {
    final response = await _client.post(
      Uri.parse('$serverUrl/api/channels'),
      headers: headers,
      body: jsonEncode({'name': name.trim(), 'isPrivate': isPrivate}),
    );
    // 403은 세션 만료가 아니라 채널 생성 권한 부족일 수 있다. 이 경우
    // 로그인 화면으로 보내지 않고 API 오류를 화면에 그대로 전달한다.
    if (response.statusCode == 401) throw ApiUnauthorizedException();
    final data = _decode(response);
    if (!_isSuccess(response, data)) {
      throw ApiException((data['error'] ?? '채널을 만들 권한이 없습니다.').toString());
    }
    final channel = data['channel'];
    if (channel is Map) {
      return OchatChannel.fromJson(Map<String, dynamic>.from(channel));
    }
    final channelId =
        data['channelId']?.toString() ?? data['id']?.toString() ?? '';
    if (channelId.isEmpty) throw const ApiException('생성된 채널 정보를 받지 못했습니다.');
    return OchatChannel(
      id: channelId,
      name: data['name']?.toString() ?? name.trim(),
      displayName: data['displayName']?.toString(),
    );
  }

  Future<List<OchatUser>> users(String serverUrl) async {
    final response = await _client.get(
      Uri.parse('$serverUrl/api/users'),
      headers: headers,
    );
    _throwForResponse(response, '참여자 목록을 불러오지 못했습니다.');
    final values = _decode(response)['users'];
    if (values is! List) return const [];
    return values
        .whereType<Map>()
        .map((value) => OchatUser.fromJson(Map<String, dynamic>.from(value)))
        .where((user) => user.username.isNotEmpty)
        .toList();
  }

  Future<List<OchatDmChannel>> directChannels(String serverUrl) async {
    final response = await _client.get(
      Uri.parse('$serverUrl/api/dm/channels'),
      headers: headers,
    );
    _throwForResponse(response, 'DM 목록을 불러오지 못했습니다.');
    final values = _decode(response)['channels'];
    if (values is! List) return const [];
    return values
        .whereType<Map>()
        .map(
          (value) => OchatDmChannel.fromJson(Map<String, dynamic>.from(value)),
        )
        .where((channel) => channel.id.isNotEmpty)
        .toList();
  }

  Future<Map<String, int>> unreadChannelCounts(String serverUrl) async {
    final response = await _client.get(
      Uri.parse('$serverUrl/api/notifications/unread-summary'),
      headers: headers,
    );
    if (response.statusCode == 401) throw ApiUnauthorizedException();
    // Older servers may not provide the richer per-channel summary endpoint.
    if (response.statusCode == 404 || response.statusCode == 405) {
      return const {};
    }
    final data = _decode(response);
    if (!_isSuccess(response, data)) return const {};
    final payload = data['data'] is Map
        ? Map<String, dynamic>.from(data['data'] as Map)
        : data['summary'] is Map
        ? Map<String, dynamic>.from(data['summary'] as Map)
        : data;
    final rooms = payload['rooms'] ?? payload['channels'] ?? payload['items'];
    final counts = <String, int>{};
    final entries = rooms is List
        ? rooms.whereType<Map>().map(
            (room) => MapEntry<String, dynamic>(
              (room['channelId'] ?? room['channel_id'] ?? room['id'] ?? '')
                  .toString(),
              room,
            ),
          )
        : rooms is Map
        ? rooms.entries.map(
            (entry) =>
                MapEntry<String, dynamic>(entry.key.toString(), entry.value),
          )
        : const Iterable<MapEntry<String, dynamic>>.empty();
    for (final entry in entries) {
      final room = entry.value;
      if (entry.key.isEmpty || room is! Map) continue;
      final count =
          int.tryParse(
            (room['unreadCount'] ?? room['unread'] ?? room['count'] ?? 0)
                .toString(),
          ) ??
          0;
      if (count > 0) counts[entry.key] = count;
    }
    return counts;
  }

  Future<void> markChannelRead(
    String serverUrl,
    String channelId,
    String messageId,
  ) async {
    if (messageId.isEmpty) return;
    await _client.post(
      Uri.parse(
        '$serverUrl/api/channels/${Uri.encodeComponent(channelId)}/read',
      ),
      headers: headers,
      body: jsonEncode({'upToMessageId': messageId}),
    );
  }

  Future<Set<String>> onlineUsernames(String serverUrl) async {
    final response = await _client.get(
      Uri.parse('$serverUrl/api/users/online'),
      headers: headers,
    );
    _throwForResponse(response, '접속 상태를 불러오지 못했습니다.');
    final values = _decode(response)['users'];
    if (values is! List) return const {};
    return values
        .whereType<Map>()
        .map((value) => value['username']?.toString() ?? '')
        .where((username) => username.isNotEmpty)
        .toSet();
  }

  Future<List<OchatAttachment>> uploadFiles(
    String serverUrl,
    List<({String filename, String mimeType, String base64})> files,
  ) async {
    final response = await _client.post(
      Uri.parse('$serverUrl/api/files/upload-base64'),
      headers: headers,
      body: jsonEncode({
        'files': files
            .map(
              (file) => {
                'filename': file.filename,
                'mimeType': file.mimeType,
                'base64': file.base64,
              },
            )
            .toList(),
      }),
    );
    _throwForResponse(response, '파일을 업로드하지 못했습니다.');
    final values = _decode(response)['attachments'];
    if (values is! List || values.isEmpty) {
      throw const ApiException('업로드된 파일 정보를 받지 못했습니다.');
    }
    return values
        .whereType<Map>()
        .map(
          (value) => OchatAttachment.fromJson(Map<String, dynamic>.from(value)),
        )
        .toList();
  }

  Future<String> openDirectMessage(
    String serverUrl,
    String targetUsername,
  ) async {
    final response = await _client.post(
      Uri.parse('$serverUrl/api/dm/open'),
      headers: headers,
      body: jsonEncode({'targetUsername': targetUsername}),
    );
    _throwForResponse(response, '대화를 시작하지 못했습니다.');
    final channelId = _decode(response)['channelId']?.toString();
    if (channelId == null || channelId.isEmpty) {
      throw const ApiException('DM 채널 정보를 받지 못했습니다.');
    }
    return channelId;
  }

  Future<List<OchatMessage>> messages(
    String serverUrl,
    String channelId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '$serverUrl/api/channels/${Uri.encodeComponent(channelId)}/messages',
      ),
      headers: headers,
    );
    _throwForResponse(response, '메시지를 불러오지 못했습니다.');
    final values = _decode(response)['messages'];
    if (values is! List) return const [];
    final messages =
        values
            .whereType<Map>()
            .map(
              (value) =>
                  OchatMessage.fromJson(Map<String, dynamic>.from(value)),
            )
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return messages;
  }

  void _throwForResponse(http.Response response, String fallback) {
    if (_isUnauthorized(response)) throw ApiUnauthorizedException();
    final data = _decode(response);
    if (response.statusCode == 403) {
      throw ApiForbiddenException((data['error'] ?? '권한이 없습니다.').toString());
    }
    if (!_isSuccess(response, data)) {
      throw ApiException((data['error'] ?? fallback).toString());
    }
  }

  bool _isUnauthorized(http.Response response) => response.statusCode == 401;
  bool _isSuccess(http.Response response, Map<String, dynamic> body) =>
      response.statusCode >= 200 &&
      response.statusCode < 300 &&
      body['success'] == true;
  Map<String, dynamic> _decode(http.Response response) {
    try {
      final value = jsonDecode(response.body);
      return value is Map<String, dynamic> ? value : {};
    } catch (_) {
      return {};
    }
  }
}
