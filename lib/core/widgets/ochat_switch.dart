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
                  color: Colors.white,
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
