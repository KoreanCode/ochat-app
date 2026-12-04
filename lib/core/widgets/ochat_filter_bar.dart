import 'package:flutter/material.dart';
import '../design/ochat_design.dart';

/// 필터 하나. [icon]은 없어도 된다.
typedef OchatFilter<T> = ({T value, String label, IconData? icon});

/// 가로로 미는 선택 칩 줄. 하나만 고른다.
class OchatFilterBar<T> extends StatelessWidget {
  const OchatFilterBar({
    super.key,
    required this.filters,
    required this.selected,
    required this.onSelected,
    this.trailing,
  });

  /// 값과 이름만 있는 목록으로 만든다.
  OchatFilterBar.labels({
    super.key,
    required Map<T, String> labels,
    required this.selected,
    required this.onSelected,
    this.trailing,
  }) : filters = [
         for (final entry in labels.entries)
           (value: entry.key, label: entry.value, icon: null),
       ];

  final List<OchatFilter<T>> filters;
  final T selected;
  final ValueChanged<T> onSelected;

  /// 칩 뒤에 붙는 동작(예: 비우기).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(
      horizontal: OchatSpace.x3,
      vertical: OchatSpace.x2,
    ),
    child: Row(
      children: [
        for (final filter in filters)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              selected: filter.value == selected,
              avatar: filter.icon == null
                  ? null
                  : Icon(
                      filter.icon,
                      size: 16,
                      color: filter.value == selected
                          ? context.colors.onPrimary
                          : context.colors.secondaryText,
                    ),
              label: Text(filter.label),
              onSelected: (_) => onSelected(filter.value),
            ),
          ),
        ?trailing,
      ],
    ),
  );
}
