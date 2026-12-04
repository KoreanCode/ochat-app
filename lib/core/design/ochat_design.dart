import 'package:flutter/material.dart';

abstract final class OchatColor {
  static const canvas = Color(0xff181513);
  static const content = Color(0xff151312);
  static const surface = Color(0xff26201c);
  static const surfaceRaised = Color(0xff211c19);
  static const input = Color(0xff1b1715);
  static const subtle = Color(0xff28221e);
  static const selected = Color(0x1fff7e12);
  static const primaryText = Color(0xfff4ece4);
  static const secondaryText = Color(0xffc8bbb2);
  static const tertiaryText = Color(0xff968c85);
  static const border = Color(0x1ff4ece4);
  static const strongBorder = Color(0x4dff7e12);
  static const primary = Color(0xffff7e12);
  static const mentionBackground = Color(0x2effffff);
  static const primaryPressed = Color(0xffff9a3d);
  static const onPrimary = Color(0xff282625);
  static const accent = Color(0xffff9a3d);
  static const danger = Color(0xffff6b6b);
  static const success = Color(0xff22c55e);
  static const ownMessage = Color(0xff8f4300);
  static const badge = Color(0xfff52e2e);
  static const onStrong = Color(0xffffffff);
  static const scrim = Color(0x8a000000);
  static const segmentSelected = Color(0xff3a281a);
}

abstract final class OchatSpace {
  static const x1 = 4.0;
  static const x2 = 8.0;
  static const x3 = 12.0;
  static const x4 = 16.0;
  static const x5 = 20.0;
  static const x6 = 24.0;
  static const x8 = 32.0;
  static const control = 44.0;
}

abstract final class OchatRadius {
  static const control = Radius.circular(8);
  static const surface = Radius.circular(10);
  static const dialog = Radius.circular(12);
  static const pill = Radius.circular(999);
}

/// [OchatRadius]를 네 모서리에 모두 적용한 값. 위젯에는 이쪽을 쓴다.
abstract final class OchatCorners {
  static const control = BorderRadius.all(OchatRadius.control);
  static const surface = BorderRadius.all(OchatRadius.surface);
  static const dialog = BorderRadius.all(OchatRadius.dialog);
  static const pill = BorderRadius.all(OchatRadius.pill);
}

/// 요소 사이 빈칸. `h`는 세로, `w`는 가로이고 숫자는 [OchatSpace] 단계다.
abstract final class OchatGap {
  static const h1 = SizedBox(height: OchatSpace.x1);
  static const h2 = SizedBox(height: OchatSpace.x2);
  static const h3 = SizedBox(height: OchatSpace.x3);
  static const h4 = SizedBox(height: OchatSpace.x4);
  static const h5 = SizedBox(height: OchatSpace.x5);
  static const h6 = SizedBox(height: OchatSpace.x6);
  static const w1 = SizedBox(width: OchatSpace.x1);
  static const w2 = SizedBox(width: OchatSpace.x2);
  static const w3 = SizedBox(width: OchatSpace.x3);
}

/// 글자 크기와 굵기. 테마 밖에서 직접 써도 앱 글꼴이 적용되도록 글꼴을 함께 둔다.
abstract final class OchatText {
  static const family = 'Pretendard';
  static const display = TextStyle(
    fontFamily: family,
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w700,
  );
  static const heading1 = TextStyle(
    fontFamily: family,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w700,
  );
  static const heading2 = TextStyle(
    fontFamily: family,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w700,
  );
  static const heading3 = TextStyle(
    fontFamily: family,
    fontSize: 16,
    height: 1.5,
    fontWeight: FontWeight.w600,
  );
  static const body = TextStyle(
    fontFamily: family,
    fontSize: 15,
    height: 22 / 15,
  );
  static const bodyStrong = TextStyle(
    fontFamily: family,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w600,
  );
  static const label = TextStyle(
    fontFamily: family,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w600,
  );
  static const caption = TextStyle(
    fontFamily: family,
    fontSize: 12,
    height: 16 / 12,
  );
}

ThemeData ochatTheme() => _theme(OchatPalette.dark, Brightness.dark);
ThemeData ochatLightTheme() => _theme(OchatPalette.light, Brightness.light);

/// 두 테마가 같은 규칙을 쓰도록 팔레트만 바꿔 만든다. 컴포넌트 모양은 화면이
/// 아니라 여기서 정한다.
ThemeData _theme(OchatPalette p, Brightness brightness) {
  const controlShape = RoundedRectangleBorder(
    borderRadius: OchatCorners.control,
  );
  OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: OchatCorners.control,
        borderSide: BorderSide(color: color, width: width),
      );
  Color whenSelected(Set<WidgetState> states, Color on, Color off) =>
      states.contains(WidgetState.selected) ? on : off;
  return ThemeData(
    brightness: brightness,
    extensions: [p],
    useMaterial3: true,
    fontFamily: OchatText.family,
    scaffoldBackgroundColor: p.canvas,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.accent,
      onSecondary: p.onPrimary,
      surface: p.surface,
      onSurface: p.primaryText,
      error: p.danger,
      onError: p.onStrong,
    ),
    textTheme: const TextTheme(
      displaySmall: OchatText.display,
      headlineMedium: OchatText.heading1,
      titleLarge: OchatText.heading2,
      titleMedium: OchatText.heading3,
      bodyMedium: OchatText.body,
      labelLarge: OchatText.bodyStrong,
      labelMedium: OchatText.label,
      bodySmall: OchatText.caption,
    ).apply(bodyColor: p.primaryText, displayColor: p.primaryText),
    appBarTheme: AppBarTheme(
      backgroundColor: p.content,
      foregroundColor: p.primaryText,
      surfaceTintColor: Colors.transparent,
      toolbarHeight: 52,
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.input,
      contentPadding: const EdgeInsets.all(OchatSpace.x3),
      labelStyle: OchatText.label,
      hintStyle: OchatText.body.copyWith(
        color: p.tertiaryText,
        fontSize: 14,
        height: 1.5,
      ),
      border: inputBorder(p.border),
      enabledBorder: inputBorder(p.border),
      focusedBorder: inputBorder(p.strongBorder, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        minimumSize: const Size(44, OchatSpace.control),
        shape: controlShape,
        textStyle: OchatText.bodyStrong,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.primaryText,
        minimumSize: const Size(44, OchatSpace.control),
        side: BorderSide(color: p.border),
        shape: controlShape,
        textStyle: OchatText.bodyStrong,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accent,
        minimumSize: const Size(44, OchatSpace.control),
        shape: controlShape,
        textStyle: OchatText.label,
      ),
    ),
    chipTheme: ChipThemeData(
      showCheckmark: false,
      backgroundColor: p.surface,
      selectedColor: p.primary,
      side: BorderSide(color: p.border),
      shape: const RoundedRectangleBorder(borderRadius: OchatCorners.pill),
      labelStyle: OchatText.label.copyWith(
        color: WidgetStateColor.resolveWith(
          (states) => whenSelected(states, p.onPrimary, p.secondaryText),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              whenSelected(states, p.segmentSelected, Colors.transparent),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => whenSelected(states, p.primaryText, p.secondaryText),
        ),
        side: WidgetStatePropertyAll(BorderSide(color: p.border)),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.secondaryText,
      selectedColor: p.primaryText,
      selectedTileColor: p.selected,
      subtitleTextStyle: OchatText.label.copyWith(
        color: p.tertiaryText,
        fontWeight: FontWeight.w400,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.primary,
      linearTrackColor: p.subtle,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.subtle,
      contentTextStyle: OchatText.body.copyWith(color: p.primaryText),
      actionTextColor: p.accent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: p.border,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: OchatRadius.dialog),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: OchatCorners.dialog),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.content,
      indicatorColor: Colors.transparent,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: whenSelected(states, p.primaryText, p.tertiaryText),
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => OchatText.caption.copyWith(
          color: whenSelected(states, p.primaryText, p.tertiaryText),
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: OchatCorners.surface),
      margin: EdgeInsets.zero,
    ),
  );
}

class OchatPalette extends ThemeExtension<OchatPalette> {
  const OchatPalette({
    required this.canvas,
    required this.content,
    required this.surface,
    required this.surfaceRaised,
    required this.input,
    required this.subtle,
    required this.selected,
    required this.primaryText,
    required this.secondaryText,
    required this.tertiaryText,
    required this.border,
    required this.strongBorder,
    required this.primary,
    required this.primaryPressed,
    required this.onPrimary,
    required this.accent,
    required this.danger,
    required this.success,
    required this.ownMessage,
    required this.badge,
    required this.onStrong,
    required this.scrim,
    required this.segmentSelected,
  });
  final Color canvas;
  final Color content;
  final Color surface;
  final Color surfaceRaised;
  final Color input;
  final Color subtle;
  final Color selected;
  final Color primaryText;
  final Color secondaryText;
  final Color tertiaryText;
  final Color border;
  final Color strongBorder;
  final Color primary;
  final Color primaryPressed;
  final Color onPrimary;
  final Color accent;
  final Color danger;
  final Color success;
  final Color ownMessage;

  /// 안 읽은 수 배지 바탕.
  final Color badge;

  /// 강조색이나 배지 위에 올리는 글자와 아이콘.
  final Color onStrong;

  /// 화면을 덮어 어둡게 하는 막.
  final Color scrim;

  /// 구간 선택 버튼에서 고른 칸의 바탕.
  final Color segmentSelected;
  static const dark = OchatPalette(
    canvas: OchatColor.canvas,
    content: OchatColor.content,
    surface: OchatColor.surface,
    surfaceRaised: OchatColor.surfaceRaised,
    input: OchatColor.input,
    subtle: OchatColor.subtle,
    selected: OchatColor.selected,
    primaryText: OchatColor.primaryText,
    secondaryText: OchatColor.secondaryText,
    tertiaryText: OchatColor.tertiaryText,
    border: OchatColor.border,
    strongBorder: OchatColor.strongBorder,
    primary: OchatColor.primary,
    primaryPressed: OchatColor.primaryPressed,
    onPrimary: OchatColor.onPrimary,
    accent: OchatColor.accent,
    danger: OchatColor.danger,
    success: OchatColor.success,
    ownMessage: OchatColor.ownMessage,
    badge: OchatColor.badge,
    onStrong: OchatColor.onStrong,
    scrim: OchatColor.scrim,
    segmentSelected: OchatColor.segmentSelected,
  );
  static const light = OchatPalette(
    canvas: Color(0xfffffaf6),
    content: Color(0xffffffff),
    surface: Color(0xfffffdfb),
    surfaceRaised: Color(0xfffffdfb),
    input: Color(0xffffffff),
    subtle: Color(0xfff3eee9),
    selected: Color(0x1aff7e12),
    primaryText: Color(0xff282625),
    secondaryText: Color(0xff6b6461),
    tertiaryText: Color(0xff756d68),
    border: Color(0x24282625),
    strongBorder: Color(0x4d893f00),
    primary: Color(0xffff7e12),
    primaryPressed: Color(0xffff9a3d),
    onPrimary: Color(0xff282625),
    accent: Color(0xff893f00),
    danger: Color(0xffb42318),
    success: Color(0xff16a34a),
    ownMessage: Color(0xffffe8d2),
    badge: Color(0xfff52e2e),
    onStrong: Color(0xffffffff),
    scrim: Color(0x8a000000),
    segmentSelected: Color(0xffffe8d2),
  );
  @override
  OchatPalette copyWith() => this;
  @override
  OchatPalette lerp(covariant OchatPalette? other, double t) => other == null
      ? this
      : OchatPalette(
          canvas: Color.lerp(canvas, other.canvas, t)!,
          content: Color.lerp(content, other.content, t)!,
          surface: Color.lerp(surface, other.surface, t)!,
          surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
          input: Color.lerp(input, other.input, t)!,
          subtle: Color.lerp(subtle, other.subtle, t)!,
          selected: Color.lerp(selected, other.selected, t)!,
          primaryText: Color.lerp(primaryText, other.primaryText, t)!,
          secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
          tertiaryText: Color.lerp(tertiaryText, other.tertiaryText, t)!,
          border: Color.lerp(border, other.border, t)!,
          strongBorder: Color.lerp(strongBorder, other.strongBorder, t)!,
          primary: Color.lerp(primary, other.primary, t)!,
          primaryPressed: Color.lerp(primaryPressed, other.primaryPressed, t)!,
          onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
          accent: Color.lerp(accent, other.accent, t)!,
          danger: Color.lerp(danger, other.danger, t)!,
          success: Color.lerp(success, other.success, t)!,
          ownMessage: Color.lerp(ownMessage, other.ownMessage, t)!,
          badge: Color.lerp(badge, other.badge, t)!,
          onStrong: Color.lerp(onStrong, other.onStrong, t)!,
          scrim: Color.lerp(scrim, other.scrim, t)!,
          segmentSelected: Color.lerp(
            segmentSelected,
            other.segmentSelected,
            t,
          )!,
        );
}

extension OchatThemeContext on BuildContext {
  OchatPalette get colors =>
      Theme.of(this).extension<OchatPalette>() ?? OchatPalette.dark;
}
