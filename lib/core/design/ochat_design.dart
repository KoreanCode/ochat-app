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
}

abstract final class OchatText {
  static const display = TextStyle(
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w700,
  );
  static const heading1 = TextStyle(
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w700,
  );
  static const heading2 = TextStyle(
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w700,
  );
  static const heading3 = TextStyle(
    fontSize: 16,
    height: 1.5,
    fontWeight: FontWeight.w600,
  );
  static const body = TextStyle(fontSize: 15, height: 22 / 15);
  static const bodyStrong = TextStyle(
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w600,
  );
  static const label = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w600,
  );
  static const caption = TextStyle(fontSize: 12, height: 16 / 12);
}

ThemeData ochatTheme() => ThemeData(
  brightness: Brightness.dark,
  extensions: const [OchatPalette.dark],
  useMaterial3: true,
  fontFamily: 'Pretendard',
  scaffoldBackgroundColor: OchatColor.canvas,
  colorScheme: const ColorScheme.dark(
    primary: OchatColor.primary,
    onPrimary: OchatColor.onPrimary,
    surface: OchatColor.surface,
    onSurface: OchatColor.primaryText,
    error: OchatColor.danger,
  ),
  textTheme:
      const TextTheme(
        displaySmall: OchatText.display,
        headlineMedium: OchatText.heading1,
        titleLarge: OchatText.heading2,
        titleMedium: OchatText.heading3,
        bodyMedium: OchatText.body,
        labelLarge: OchatText.bodyStrong,
        labelMedium: OchatText.label,
        bodySmall: OchatText.caption,
      ).apply(
        bodyColor: OchatColor.primaryText,
        displayColor: OchatColor.primaryText,
      ),
  appBarTheme: const AppBarTheme(
    backgroundColor: OchatColor.content,
    foregroundColor: OchatColor.primaryText,
    surfaceTintColor: Colors.transparent,
    toolbarHeight: 52,
  ),
  dividerTheme: const DividerThemeData(color: OchatColor.border, thickness: 1),
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    fillColor: OchatColor.input,
    contentPadding: EdgeInsets.symmetric(
      horizontal: OchatSpace.x3,
      vertical: OchatSpace.x3,
    ),
    labelStyle: OchatText.label,
    hintStyle: TextStyle(
      color: OchatColor.tertiaryText,
      fontSize: 14,
      height: 1.5,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.all(OchatRadius.control),
      borderSide: BorderSide(color: OchatColor.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(OchatRadius.control),
      borderSide: BorderSide(color: OchatColor.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(OchatRadius.control),
      borderSide: BorderSide(color: OchatColor.strongBorder, width: 2),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: OchatColor.primary,
      foregroundColor: OchatColor.onPrimary,
      minimumSize: const Size(44, OchatSpace.control),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(OchatRadius.control),
      ),
      textStyle: OchatText.bodyStrong,
    ),
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: OchatColor.content,
    indicatorColor: Colors.transparent,
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    iconTheme: WidgetStateProperty.resolveWith(
      (states) => IconThemeData(
        color: states.contains(WidgetState.selected)
            ? OchatColor.primaryText
            : OchatColor.tertiaryText,
      ),
    ),
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => OchatText.caption.copyWith(
        color: states.contains(WidgetState.selected)
            ? OchatColor.primaryText
            : OchatColor.tertiaryText,
      ),
    ),
  ),
  cardTheme: const CardThemeData(
    color: OchatColor.surface,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.all(OchatRadius.surface),
    ),
    margin: EdgeInsets.zero,
  ),
);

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
        );
}

extension OchatThemeContext on BuildContext {
  OchatPalette get colors =>
      Theme.of(this).extension<OchatPalette>() ?? OchatPalette.dark;
}

ThemeData ochatLightTheme() {
  final p = OchatPalette.light;
  return ochatTheme().copyWith(
    brightness: Brightness.light,
    extensions: [p],
    scaffoldBackgroundColor: p.canvas,
    colorScheme: ColorScheme.light(
      primary: p.primary,
      onPrimary: p.onPrimary,
      surface: p.surface,
      onSurface: p.primaryText,
      error: p.danger,
    ),
    textTheme: ochatTheme().textTheme.apply(
      bodyColor: p.primaryText,
      displayColor: p.primaryText,
    ),
    appBarTheme: ochatTheme().appBarTheme.copyWith(
      backgroundColor: p.content,
      foregroundColor: p.primaryText,
    ),
    cardTheme: ochatTheme().cardTheme.copyWith(color: p.surface),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surfaceRaised),
    dialogTheme: DialogThemeData(backgroundColor: p.surfaceRaised),
    navigationBarTheme: ochatTheme().navigationBarTheme.copyWith(
      backgroundColor: p.content,
      iconTheme: WidgetStatePropertyAll(IconThemeData(color: p.secondaryText)),
      labelTextStyle: WidgetStatePropertyAll(
        OchatText.caption.copyWith(color: p.secondaryText),
      ),
    ),
    inputDecorationTheme: ochatTheme().inputDecorationTheme.copyWith(
      fillColor: p.input,
      hintStyle: TextStyle(color: p.tertiaryText, fontSize: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(OchatRadius.control),
        borderSide: BorderSide(color: p.border),
      ),
    ),
  );
}
