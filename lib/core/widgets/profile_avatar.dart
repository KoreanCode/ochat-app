import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../design/ochat_design.dart';

class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.serverUrl,
    this.sessionCookie,
    this.backgroundColor,
    this.size = 38,
  });
  final String name;
  final String? imageUrl;
  final String? serverUrl;
  final String? sessionCookie;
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
        oldWidget.serverUrl != widget.serverUrl ||
        oldWidget.sessionCookie != widget.sessionCookie) {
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
    final baseUrl = (widget.serverUrl ?? '').replaceFirst(RegExp(r'/+$'), '');
    final url = rawUrl.startsWith('http://') || rawUrl.startsWith('https://')
        ? rawUrl
        : '$baseUrl/${rawUrl.replaceFirst(RegExp(r'^/+'), '')}';
    if (url.isEmpty) return null;
    final cacheKey = '$url|${widget.sessionCookie ?? ''}';
    if (_cache.containsKey(cacheKey)) return _cache[cacheKey];
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          if (widget.sessionCookie != null &&
              Uri.parse(url).origin == Uri.tryParse(baseUrl)?.origin)
            'Cookie': widget.sessionCookie!,
        },
      );
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      _cache[cacheKey] = response.bodyBytes;
      return response.bodyBytes;
    } catch (_) {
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
