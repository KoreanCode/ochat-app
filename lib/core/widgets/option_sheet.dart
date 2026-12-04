import 'package:flutter/material.dart';

/// 목록에서 하나를 고르는 하단 시트. 고르지 않고 닫으면 null.
Future<T?> pickOption<T>(
  BuildContext context, {
  required List<T> options,
  required String Function(T option) label,
  String? Function(T option)? subtitle,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  builder: (context) => SafeArea(
    top: false,
    child: ListView(
      shrinkWrap: true,
      children: [
        for (final option in options)
          ListTile(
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
