import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../design/ochat_design.dart';
import '../session/ochat_session.dart';

class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.session,
    this.backgroundColor,
    this.size = 38,
  });
  final String name;
  final String? imageUrl;

  /// 서버에 저장된 사진을 받을 때 쓰는 세션. data URL만 쓰면 없어도 된다.
  final OchatSession? session;
  final Color? backgroundColor;
  final double size;
  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  static final _cache = <String, Uint8List>{};
  Future<Uint8List?>? _image;

  @override
  void initState() {
    super.initState();
    _image = _loadImage();
  }

  @override
  void didUpdateWidget(covariant ProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.session != widget.session) {
      _image = _loadImage();
    }
  }

  Future<Uint8List?> _loadImage() async {
    final rawUrl = widget.imageUrl?.trim();
    if (rawUrl == null || rawUrl.isEmpty) return null;
    if (rawUrl.startsWith('data:')) {
      final separator = rawUrl.indexOf(',');
      if (separator < 0) return null;
      try {
        return base64Decode(rawUrl.substring(separator + 1));
      } catch (_) {
        return null;
      }
    }
    final session = widget.session;
    final serverUrl = session?.serverUrl;
    if (session == null || serverUrl == null || serverUrl.isEmpty) return null;
    final cacheKey = '$serverUrl|$rawUrl|${session.api.cookie ?? ''}';
    if (_cache.containsKey(cacheKey)) return _cache[cacheKey];
    try {
      final bytes = Uint8List.fromList(
        await session.api.download(
          serverUrl,
          rawUrl.startsWith('http://') || rawUrl.startsWith('https://')
              ? rawUrl
              : '/${rawUrl.replaceFirst(RegExp(r'^/+'), '')}',
        ),
      );
      _cache[cacheKey] = bytes;
      return bytes;
    } catch (_) {
      // 사진을 못 받으면 이름 첫 글자를 보여 준다.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.name.trim().isEmpty
        ? '?'
        : widget.name.trim().characters.first;
    return FutureBuilder<Uint8List?>(
      future: _image,
      builder: (context, snapshot) => CircleAvatar(
        radius: widget.size / 2,
        backgroundColor: widget.backgroundColor ?? context.colors.subtle,
        foregroundImage: snapshot.data == null
            ? null
            : MemoryImage(snapshot.data!),
        child: Text(
          initial,
          style: TextStyle(
            fontSize: widget.size * .4,
            fontWeight: FontWeight.bold,
            color: context.colors.primaryText,
          ),
        ),
      ),
    );
  }
}
