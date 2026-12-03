class OchatUser {
  const OchatUser({
    required this.username,
    required this.displayName,
    this.avatar,
    this.role,
  });
  final String username;
  final String displayName;
  final String? avatar;
  final String? role;
  factory OchatUser.fromJson(Map<String, dynamic> json) => OchatUser(
    username: (json['username'] ?? '').toString(),
    displayName: (json['displayName'] ?? json['username'] ?? '사용자').toString(),
    avatar: json['avatar']?.toString(),
    role: json['role']?.toString(),
  );
}

class OchatChannel {
  const OchatChannel({
    required this.id,
    required this.name,
    this.displayName,
    this.isPrivate = false,
    this.ownerUsername,
  });
  final bool isPrivate;
  final String? ownerUsername;
  final String id;
  final String name;
  final String? displayName;
  String get label =>
      displayName?.trim().isNotEmpty == true ? displayName! : name;
  factory OchatChannel.fromJson(Map<String, dynamic> json) => OchatChannel(
    id: (json['id'] ?? '').toString(),
    name: (json['name'] ?? '').toString(),
    displayName: json['alias']?.toString() ?? json['displayName']?.toString(),
    isPrivate: json['isPrivate'] == true,
    ownerUsername: json['ownerUsername']?.toString(),
  );
}

class OchatDmChannel {
  const OchatDmChannel({
    required this.id,
    required this.otherUsername,
    required this.otherDisplayName,
  });
  final String id;
  final String otherUsername;
  final String otherDisplayName;
  factory OchatDmChannel.fromJson(Map<String, dynamic> json) => OchatDmChannel(
    id: (json['id'] ?? '').toString(),
    otherUsername: (json['otherUsername'] ?? '').toString(),
    otherDisplayName:
        (json['otherDisplayName'] ?? json['otherUsername'] ?? 'DM').toString(),
  );
}

class OchatDashboardTodo {
  const OchatDashboardTodo({
    required this.id,
    required this.title,
    this.dueDate,
    required this.status,
  });
  final String id;
  final String title;
  final DateTime? dueDate;
  final String status;
  factory OchatDashboardTodo.fromJson(Map<String, dynamic> json) =>
      OchatDashboardTodo(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        dueDate: DateTime.tryParse(
          (json['dueDate'] ?? '').toString(),
        )?.toLocal(),
        status: (json['status'] ?? '').toString(),
      );
}

class OchatTodo {
  const OchatTodo({
    required this.id,
    required this.title,
    required this.description,
    required this.priority,
    required this.status,
    this.dueDate,
    required this.category,
  });
  final String id;
  final String title;
  final String description;
  final String priority;
  final String status;
  final DateTime? dueDate;
  final String category;
  bool get completed => status == 'completed';
  factory OchatTodo.fromJson(Map<String, dynamic> json) => OchatTodo(
    id: (json['id'] ?? '').toString(),
    title: (json['title'] ?? '').toString(),
    description: (json['description'] ?? '').toString(),
    priority: (json['priority'] ?? 'medium').toString(),
    status: (json['status'] ?? 'active').toString(),
    dueDate: DateTime.tryParse((json['dueDate'] ?? '').toString())?.toLocal(),
    category: (json['category'] ?? '기타').toString(),
  );
}

class OchatRecentMessage {
  const OchatRecentMessage({
    required this.id,
    required this.channelId,
    required this.channelName,
    required this.authorDisplayName,
    required this.content,
    required this.createdAt,
    required this.isDm,
  });
  final String id;
  final String channelId;
  final String channelName;
  final String authorDisplayName;
  final String content;
  final DateTime createdAt;
  final bool isDm;
  factory OchatRecentMessage.fromJson(Map<String, dynamic> json) =>
      OchatRecentMessage(
        id: (json['id'] ?? '').toString(),
        channelId: (json['channelId'] ?? '').toString(),
        channelName: (json['channelName'] ?? '').toString(),
        authorDisplayName: (json['authorDisplayName'] ?? '사용자').toString(),
        content: (json['content'] ?? '').toString(),
        createdAt:
            DateTime.tryParse(
              (json['createdAt'] ?? '').toString(),
            )?.toLocal() ??
            DateTime.now(),
        isDm: json['isDm'] == true,
      );
}

class OchatDashboardSummary {
  const OchatDashboardSummary({
    required this.activeTodoCount,
    required this.todos,
    required this.recentMessages,
  });
  final int activeTodoCount;
  final List<OchatDashboardTodo> todos;
  final List<OchatRecentMessage> recentMessages;
  factory OchatDashboardSummary.fromJson(Map<String, dynamic> json) =>
      OchatDashboardSummary(
        activeTodoCount: (json['activeTodoCount'] as num?)?.toInt() ?? 0,
        todos: (json['todos'] as List? ?? const [])
            .whereType<Map>()
            .map(
              (item) =>
                  OchatDashboardTodo.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(),
        recentMessages: (json['recentMessages'] as List? ?? const [])
            .whereType<Map>()
            .map(
              (item) =>
                  OchatRecentMessage.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(),
      );
}

class OchatSchedule {
  const OchatSchedule({
    required this.id,
    required this.content,
    required this.scheduledAt,
    this.endAt,
    this.channelId = '',
    this.createdBy = '',
  });
  final String channelId;
  final String createdBy;
  final String id;
  final String content;
  final DateTime scheduledAt;
  final DateTime? endAt;
  factory OchatSchedule.fromJson(Map<String, dynamic> json) => OchatSchedule(
    id: (json['id'] ?? '').toString(),
    content: (json['content'] ?? '').toString(),
    scheduledAt:
        DateTime.tryParse((json['scheduledAt'] ?? '').toString())?.toLocal() ??
        DateTime.now(),
    endAt: DateTime.tryParse((json['endAt'] ?? '').toString())?.toLocal(),
    channelId: (json['channelId'] ?? '').toString(),
    createdBy:
        (json['senderUsername'] ??
                json['createdBy'] ??
                json['createdByUsername'] ??
                '')
            .toString(),
  );
}

class OchatDriveFile {
  const OchatDriveFile({
    required this.id,
    required this.filename,
    this.mimeType,
    this.size = 0,
    this.isFavorite = false,
    this.url,
    this.source,
    this.uploadedByUsername,
    this.uploadedByDisplayName,
    this.createdAt,
    this.channelName,
  });
  final String id;
  final String filename;
  final String? mimeType;
  final int size;
  final bool isFavorite;
  final String? url;
  final String? source;
  final String? uploadedByUsername;
  final String? uploadedByDisplayName;
  final DateTime? createdAt;
  final String? channelName;
  factory OchatDriveFile.fromJson(Map<String, dynamic> json) => OchatDriveFile(
    id: (json['id'] ?? '').toString(),
    filename: (json['filename'] ?? json['name'] ?? '파일').toString(),
    mimeType: json['mimeType']?.toString(),
    size: (json['size'] as num?)?.toInt() ?? 0,
    isFavorite: json['isFavorite'] == true,
    url: json['url']?.toString(),
    source: json['source']?.toString(),
    uploadedByUsername: json['uploadedByUsername']?.toString(),
    uploadedByDisplayName: json['uploadedByDisplayName']?.toString(),
    createdAt: DateTime.tryParse(
      (json['createdAt'] ?? '').toString(),
    )?.toLocal(),
    channelName: json['channelName']?.toString(),
  );
}

class OchatDriveFolder {
  const OchatDriveFolder({required this.id, required this.name});
  final String id;
  final String name;
  factory OchatDriveFolder.fromJson(Map<String, dynamic> json) =>
      OchatDriveFolder(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '폴더').toString(),
      );
}

class OchatAttachment {
  const OchatAttachment({
    required this.filename,
    required this.url,
    required this.mimeType,
    required this.size,
  });
  final String filename;
  final String url;
  final String mimeType;
  final int size;
  factory OchatAttachment.fromJson(Map<String, dynamic> json) =>
      OchatAttachment(
        filename: (json['filename'] ?? '파일').toString(),
        url: (json['url'] ?? '').toString(),
        mimeType: (json['mimeType'] ?? '').toString(),
        size: (json['size'] as num?)?.toInt() ?? 0,
      );
  Map<String, dynamic> toJson() => {
    'filename': filename,
    'url': url,
    'mimeType': mimeType,
    'size': size,
  };
}

class OchatMessage {
  const OchatMessage({
    required this.id,
    required this.channelId,
    required this.authorUsername,
    required this.authorDisplayName,
    required this.content,
    required this.createdAt,
    this.clientTempId,
    this.authorAvatar,
    this.attachments = const [],
    this.isPending = false,
    this.sendFailed = false,
    this.isDeleted = false,
    this.unreadCount,
    this.type = 'user',
    this.parentMessageId,
  });
  final String id;
  final String channelId;
  final String authorUsername;
  final String authorDisplayName;
  final String content;
  final DateTime createdAt;
  final String? clientTempId;
  final String? authorAvatar;
  final List<OchatAttachment> attachments;
  final bool isPending;
  final bool sendFailed;
  final bool isDeleted;
  final int? unreadCount;
  final String type;
  final String? parentMessageId;
  factory OchatMessage.fromJson(Map<String, dynamic> json) => OchatMessage(
    id: (json['id'] ?? '').toString(),
    channelId: (json['channelId'] ?? '').toString(),
    authorUsername: (json['authorUsername'] ?? '').toString(),
    authorDisplayName:
        (json['authorDisplayName'] ?? json['authorUsername'] ?? '사용자')
            .toString(),
    content: (json['content'] ?? '').toString(),
    createdAt:
        DateTime.tryParse((json['createdAt'] ?? '').toString())?.toLocal() ??
        DateTime.now(),
    clientTempId: json['clientTempId']?.toString(),
    isDeleted: json['isDeleted'] == true || json['deletedAt'] != null,
    unreadCount: (json['unreadCount'] as num?)?.toInt(),
    type: (json['type'] ?? 'user').toString(),
    parentMessageId: json['parentMessageId']?.toString(),
    authorAvatar:
        json['authorAvatar']?.toString() ?? json['avatar']?.toString(),
    attachments: (json['attachments'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (value) => OchatAttachment.fromJson(Map<String, dynamic>.from(value)),
        )
        .toList(),
  );
  OchatMessage copyWith({
    bool? isPending,
    bool? sendFailed,
    String? authorAvatar,
    String? content,
  }) => OchatMessage(
    id: id,
    channelId: channelId,
    authorUsername: authorUsername,
    authorDisplayName: authorDisplayName,
    content: content ?? this.content,
    createdAt: createdAt,
    clientTempId: clientTempId,
    authorAvatar: authorAvatar ?? this.authorAvatar,
    attachments: attachments,
    isPending: isPending ?? this.isPending,
    sendFailed: sendFailed ?? this.sendFailed,
    isDeleted: isDeleted,
    unreadCount: unreadCount,
    type: type,
    parentMessageId: parentMessageId,
  );
}
