import 'package:flutter/material.dart';

/// 목록에서 하나를 고르는 하단 시트. 고르지 않고 닫으면 null.
///
/// [title]과 [message]는 목록 위에 고르는 대상을 알려 주는 머리말이다.
Future<T?> pickOption<T>(
  BuildContext context, {
  required List<T> options,
  required String Function(T option) label,
  String? Function(T option)? subtitle,
  IconData? Function(T option)? icon,
  String? title,
  String? message,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  builder: (context) => SafeArea(
    top: false,
    child: ListView(
      shrinkWrap: true,
      children: [
        if (title != null)
          ListTile(
            title: Text(title),
            subtitle: message == null ? null : Text(message),
          ),
        for (final option in options)
          ListTile(
            leading: switch (icon?.call(option)) {
              final value? => Icon(value),
              null => null,
            },
            title: Text(label(option)),
            subtitle: switch (subtitle?.call(option)) {
              final text? => Text(text),
              null => null,
            },
            onTap: () => Navigator.pop(context, option),
          ),
      ],
    ),
  ),
);
