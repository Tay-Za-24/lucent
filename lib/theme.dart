import 'package:flutter/material.dart';

/// Fluorite colour tokens from docs/design-system/tokens.json.
@immutable
class LucentColors extends ThemeExtension<LucentColors> {
  const LucentColors({
    required this.bg,
    required this.surface,
    required this.raised,
    required this.line,
    required this.lineStrong,
    required this.keycap,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.accent,
    required this.accentKeycap,
    required this.onAccent,
    required this.accentSoft,
    required this.caution,
    required this.over,
    required this.categories,
  });

  final Color bg, surface, raised, line, lineStrong, keycap;
  final Color ink, ink2, ink3;
  final Color accent, accentKeycap, onAccent, accentSoft, caution, over;

  /// Muted category swatches (slate, teal, olive, ochre, clay, rose, violet, graphite).
  final List<Color> categories;

  Color category(int i) => categories[i % categories.length];

  static const light = LucentColors(
    bg: Color(0xFFF2F3F5),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFFFFFFF),
    line: Color(0xFFDADDE3),
    lineStrong: Color(0xFF808692),
    keycap: Color(0xFFC3C8D2),
    ink: Color(0xFF16181E),
    ink2: Color(0xFF525866),
    ink3: Color(0xFF7D838F),
    accent: Color(0xFF0F7260),
    accentKeycap: Color(0xFF0A4A3E),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDCF0EB),
    caution: Color(0xFF8A5A00),
    over: Color(0xFFB0412A),
    categories: [
      Color(0xFF4F72A8), Color(0xFF2F7F79), Color(0xFF6C7A2E), Color(0xFF95701F),
      Color(0xFFA65A3F), Color(0xFFA34F6D), Color(0xFF6E58A6), Color(0xFF62666D),
    ],
  );

  static const dark = LucentColors(
    bg: Color(0xFF0D0E12),
    surface: Color(0xFF15171D),
    raised: Color(0xFF1C1F27),
    line: Color(0xFF2A2E39),
    lineStrong: Color(0xFF6A7080),
    keycap: Color(0xFF050608),
    ink: Color(0xFFECEAE4),
    ink2: Color(0xFFA2A6B2),
    ink3: Color(0xFF737885),
    accent: Color(0xFF7DDBC4),
    accentKeycap: Color(0xFF2F8F7A),
    onAccent: Color(0xFF0D0E12),
    accentSoft: Color(0xFF173A33),
    caution: Color(0xFFE7B85C),
    over: Color(0xFFF08A74),
    categories: [
      Color(0xFF8FA9D6), Color(0xFF6FB8B1), Color(0xFFA9B866), Color(0xFFD2AE5E),
      Color(0xFFDE9679), Color(0xFFD98FA9), Color(0xFFAC9BDB), Color(0xFFA2A6AD),
    ],
  );

  @override
  LucentColors copyWith() => this;

  @override
  LucentColors lerp(ThemeExtension<LucentColors>? other, double t) =>
      (other is LucentColors && t > 0.5) ? other : this;
}

/// 4pt-based spacing scale from tokens.json.
class Space {
  Space._();
  static const double s1 = 4, s2 = 8, s3 = 12, s4 = 16, s5 = 24, s6 = 32, s7 = 48;
}

/// Type roles from docs/design-system/tokens.json. Amount styles use tabular figures.
@immutable
class LucentText extends ThemeExtension<LucentText> {
  const LucentText({
    required this.displayAmount,
    required this.headlineAmount,
    required this.bodyAmount,
    required this.title,
    required this.item,
    required this.button,
    required this.body,
    required this.caption,
    required this.label,
    required this.pixelDisplay,
  });

  final TextStyle displayAmount, headlineAmount, bodyAmount;
  final TextStyle title, item, button, body, caption, label, pixelDisplay;

  static const _tnum = [FontFeature.tabularFigures()];
  static const _mono = 'Geist Mono';
  static const _sans = 'Geist';
  static const _pixel = 'Departure Mono';

  factory LucentText.of(LucentColors c) => LucentText(
        displayAmount: TextStyle(
            fontFamily: _mono, fontWeight: FontWeight.w600, fontSize: 40,
            height: 44 / 40, letterSpacing: -1, color: c.ink, fontFeatures: _tnum),
        headlineAmount: TextStyle(
            fontFamily: _mono, fontWeight: FontWeight.w600, fontSize: 28,
            height: 32 / 28, letterSpacing: -0.5, color: c.ink, fontFeatures: _tnum),
        bodyAmount: TextStyle(
            fontFamily: _mono, fontWeight: FontWeight.w500, fontSize: 15,
            height: 20 / 15, color: c.ink, fontFeatures: _tnum),
        title: TextStyle(
            fontFamily: _mono, fontWeight: FontWeight.w600, fontSize: 18,
            height: 24 / 18, letterSpacing: -0.2, color: c.ink),
        item: TextStyle(
            fontFamily: _mono, fontWeight: FontWeight.w500, fontSize: 15,
            height: 20 / 15, color: c.ink),
        button: TextStyle(
            fontFamily: _mono, fontWeight: FontWeight.w600, fontSize: 14,
            height: 20 / 14, letterSpacing: 0.2, color: c.ink),
        body: TextStyle(
            fontFamily: _sans, fontWeight: FontWeight.w400, fontSize: 15,
            height: 22 / 15, color: c.ink),
        caption: TextStyle(
            fontFamily: _sans, fontWeight: FontWeight.w400, fontSize: 13,
            height: 18 / 13, color: c.ink2),
        label: TextStyle(
            fontFamily: _pixel, fontWeight: FontWeight.w400, fontSize: 11,
            height: 16 / 11, letterSpacing: 0.6, color: c.ink2),
        pixelDisplay: TextStyle(
            fontFamily: _pixel, fontWeight: FontWeight.w400, fontSize: 22,
            height: 24 / 22, letterSpacing: 0.5, color: c.ink),
      );

  @override
  LucentText copyWith() => this;

  @override
  LucentText lerp(ThemeExtension<LucentText>? other, double t) =>
      (other is LucentText && t > 0.5) ? other : this;
}

extension LucentThemeX on BuildContext {
  LucentColors get colors => Theme.of(this).extension<LucentColors>()!;
  LucentText get text => Theme.of(this).extension<LucentText>()!;
}

ThemeData buildTheme(Brightness b) {
  final c = b == Brightness.light ? LucentColors.light : LucentColors.dark;
  final t = LucentText.of(c);
  final scheme = ColorScheme(
    brightness: b,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.accent,
    onSecondary: c.onAccent,
    error: c.over,
    onError: c.onAccent,
    surface: c.bg,
    onSurface: c.ink,
    onSurfaceVariant: c.ink2,
    outline: c.lineStrong,
    outlineVariant: c.line,
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surface,
    surfaceContainerHighest: c.raised,
  );
  const r2 = BorderRadius.all(Radius.circular(2));
  const r4 = BorderRadius.all(Radius.circular(4));
  final hair = BorderSide(color: c.line, width: 1);
  final strong = BorderSide(color: c.lineStrong, width: 1);
  // Until the notch border arrives, floating surfaces are a 4px-radius box with a hairline.
  final floating = RoundedRectangleBorder(borderRadius: r4, side: hair);
  OutlineInputBorder field(BorderSide side) =>
      OutlineInputBorder(borderRadius: r2, borderSide: side);
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    fontFamily: 'Geist',
    scaffoldBackgroundColor: c.bg,
    extensions: [c, t],
    splashFactory: NoSplash.splashFactory,
    textTheme: TextTheme(
      titleLarge: t.title,
      titleMedium: t.item,
      bodyLarge: t.body,
      bodyMedium: t.body,
      bodySmall: t.caption,
      labelLarge: t.button,
      labelSmall: t.label,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.accent,
      selectionColor: c.accent.withValues(alpha: 0.3),
      selectionHandleColor: c.accent,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: t.title,
    ),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: c.accentSoft,
      labelTextStyle: WidgetStatePropertyAll(t.caption.copyWith(color: c.ink)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.accent,
      foregroundColor: c.onAccent,
      elevation: 0,
      highlightElevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: r4),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: r2),
        textStyle: t.button,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        elevation: 0,
        side: strong,
        shape: const RoundedRectangleBorder(borderRadius: r2),
        textStyle: t.button,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: r2),
        textStyle: t.button,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        side: strong,
        elevation: 0,
        selectedBackgroundColor: c.accentSoft,
        selectedForegroundColor: c.ink,
        textStyle: t.button,
        shape: const RoundedRectangleBorder(borderRadius: r2),
      ),
    ),
    chipTheme: ChipThemeData(
      side: strong,
      elevation: 0,
      pressElevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: r2),
      backgroundColor: c.bg,
      selectedColor: c.accentSoft,
      labelStyle: t.button,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      labelStyle: t.caption,
      hintStyle: t.body.copyWith(color: c.ink3),
      border: field(strong),
      enabledBorder: field(strong),
      focusedBorder: field(BorderSide(color: c.accent, width: 2)),
      errorBorder: field(BorderSide(color: c.over, width: 2)),
      focusedErrorBorder: field(BorderSide(color: c.over, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: floating,
      titleTextStyle: t.title,
      contentTextStyle: t.body,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      shape: floating,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: floating,
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 8,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      titleTextStyle: t.item,
      subtitleTextStyle: t.caption,
      iconColor: c.ink2,
    ),
    iconTheme: IconThemeData(color: c.ink2, size: 24),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: c.surface,
      contentTextStyle: t.body,
      shape: floating,
    ),
  );
}
