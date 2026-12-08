import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/ochat_ui.dart';

Widget host(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? ochatTheme(),
  home: Scaffold(body: child),
);

void main() {
  test('both themes carry the palette and share component rules', () {
    final dark = ochatTheme(), light = ochatLightTheme();
    expect(dark.extension<OchatPalette>(), OchatPalette.dark);
    expect(light.extension<OchatPalette>(), OchatPalette.light);
    expect(light.brightness, Brightness.light);
    expect(light.scaffoldBackgroundColor, OchatPalette.light.canvas);
    expect(light.colorScheme.onSurface, OchatPalette.light.primaryText);
    for (final theme in [dark, light]) {
      final palette = theme.extension<OchatPalette>()!;
      expect(theme.bottomSheetTheme.backgroundColor, palette.surfaceRaised);
      expect(theme.dialogTheme.backgroundColor, palette.surfaceRaised);
      expect(theme.chipTheme.selectedColor, palette.primary);
      expect(
        theme.listTileTheme.subtitleTextStyle!.color,
        palette.tertiaryText,
      );
    }
  });

  testWidgets('count badge caps at 99+ and uses the badge token', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const Column(
          children: [
            OchatCountBadge(count: 7),
            OchatCountBadge(count: 120, compact: true),
          ],
        ),
      ),
    );
    expect(find.text('7'), findsOneWidget);
    expect(find.text('99+'), findsOneWidget);
    final box = tester.widget<Container>(
      find.ancestor(of: find.text('7'), matching: find.byType(Container)),
    );
    expect((box.decoration! as BoxDecoration).color, OchatPalette.dark.badge);
  });

  testWidgets('filter bar marks the selection and reports taps', (
    tester,
  ) async {
    String? picked;
    await tester.pumpWidget(
      host(
        OchatFilterBar.labels(
          labels: const {'all': '전체', 'unread': '안 읽음'},
          selected: 'all',
          onSelected: (value) => picked = value,
          trailing: const Text('비우기'),
        ),
      ),
    );
    final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip));
    expect(chips.map((c) => c.selected), [true, false]);
    expect(find.text('비우기'), findsOneWidget);
    await tester.tap(find.text('안 읽음'));
    expect(picked, 'unread');
  });

  testWidgets('confirmAction returns the choice and labels the action', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await confirmAction(
              context,
              '파일 삭제',
              message: '삭제할까요?',
              confirmLabel: '삭제',
              destructive: true,
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    expect(find.text('삭제할까요?'), findsOneWidget);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(
      button.style!.backgroundColor!.resolve({}),
      OchatPalette.dark.danger,
    );
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    expect(result, isTrue);

    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('sheet shows the handle and title and returns a value', (
    tester,
  ) async {
    String? result;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showOchatSheet<String>(
              context,
              builder: (context) => OchatSheetBody(
                title: '일정 추가',
                children: [
                  FilledButton(
                    onPressed: () => Navigator.pop(context, 'saved'),
                    child: const Text('저장'),
                  ),
                ],
              ),
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    expect(find.text('일정 추가'), findsOneWidget);
    expect(find.byType(OchatSheetHandle), findsOneWidget);
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(result, 'saved');
  });

  testWidgets('notice uses the danger color only for errors', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    showNotice(context, '저장했습니다.');
    await tester.pump();
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      isNull,
    );
    ScaffoldMessenger.of(context).clearSnackBars();
    await tester.pumpAndSettle();
    showNotice(context, '실패했습니다.', isError: true);
    await tester.pump();
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      OchatPalette.dark.danger,
    );
  });

  testWidgets('notice with an action shows the button and runs it', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showNotice(
              context,
              '일정 알림',
              actionLabel: '채널 열기',
              onAction: () => opened++,
            ),
            child: const Text('show'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.persist, isFalse);
    expect(bar.duration, const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 750));
    await tester.tap(find.text('채널 열기'));
    expect(opened, 1);
  });

  testWidgets('pickOption shows the heading and icons and returns the choice', (
    tester,
  ) async {
    String? picked;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked = await pickOption<String>(
              context,
              title: '회의',
              message: '10:00 – 11:00',
              options: const ['chat', 'edit'],
              label: (option) => option == 'chat' ? '채널로 이동' : '수정',
              icon: (option) => option == 'chat' ? Icons.chat_outlined : null,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('회의'), findsOneWidget);
    expect(find.text('10:00 – 11:00'), findsOneWidget);
    expect(find.byIcon(Icons.chat_outlined), findsOneWidget);
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    expect(picked, 'edit');
  });

  testWidgets('panel aligns its children as asked', (tester) async {
    await tester.pumpWidget(
      host(
        const OchatPanel(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text('왼쪽')],
        ),
      ),
    );
    final column = tester.widget<Column>(
      find.descendant(
        of: find.byType(OchatPanel),
        matching: find.byType(Column),
      ),
    );
    expect(column.crossAxisAlignment, CrossAxisAlignment.start);
  });

  testWidgets('components render in the light theme', (tester) async {
    var on = false;
    await tester.pumpWidget(
      host(
        theme: ochatLightTheme(),
        StatefulBuilder(
          builder: (context, setState) => ListView(
            children: [
              const OchatPageHeading(title: '알림', description: '설명'),
              OchatSectionHeader(
                title: '오늘',
                icon: Icons.today,
                countLabel: '2건',
                actionLabel: '전체 보기',
                onAction: () {},
              ),
              const OchatPanel(children: [OchatEmpty('항목이 없습니다.')]),
              OchatBanner(message: '불러오지 못했습니다.', onAction: () {}),
              const OchatTag(label: '높음', icon: Icons.flag, emphasized: true),
              OchatTag(label: '마감', color: OchatPalette.light.danger),
              OchatListCard(title: '보고서.pdf', subtitle: '1.2 MB', onTap: () {}),
              OchatSwitchTile(
                title: '알림 소리',
                subtitle: '수신음을 재생합니다.',
                value: on,
                onChanged: (value) => setState(() => on = value),
              ),
              const SizedBox(height: 80, child: OchatLoading()),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('전체 보기'), findsOneWidget);
    await tester.tap(find.byType(OchatSwitch));
    await tester.pump();
    expect(on, isTrue);
    final tag = tester.widget<Text>(find.text('높음'));
    expect(tag.style!.color, OchatPalette.light.primary);
  });
}
