import 'package:flutter/material.dart';
import '../design/ochat_design.dart';

class OchatSwitch extends StatelessWidget {
  const OchatSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
    toggled: value,
    enabled: onChanged != null,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: SizedBox(
        width: 50,
        height: 44,
        child: Center(
          child: AnimatedContainer(
            duration: Duration(milliseconds: 160),
            width: 50,
            height: 32,
            padding: EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: value ? context.colors.primary : context.colors.subtle,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.colors.border),
            ),
            child: AnimatedAlign(
              duration: Duration(milliseconds: 160),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: context.colors.onStrong,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 제목과 설명이 있는 켜고 끄는 설정 한 줄.
class OchatSwitchTile extends StatelessWidget {
  const OchatSwitchTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing: OchatSwitch(value: value, onChanged: onChanged),
  );
}
