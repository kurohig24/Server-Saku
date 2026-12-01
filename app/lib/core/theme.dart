import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet hangat khas ServerSaku: cream, tangerine, pine, ink.
/// Warna tambahan dipakai untuk status dan aksen yang lebih modern.
abstract final class Palette {
  static const cream = Color(0xFFF7ECDA);
  static const creamSoft = Color(0xFFFDF7EC);
  static const creamDeep = Color(0xFFE8DCC6);
  static const ink = Color(0xFF26221F);
  static const inkSoft = Color(0xFF6B6158);
  static const tangerine = Color(0xFFF08A3C);
  static const tangerineDeep = Color(0xFFC96A1E);
  static const pine = Color(0xFF2F6153);
  static const rose = Color(0xFFC75D5D);
  static const inkDeep = Color(0xFF171513);
  static const surfaceDark = Color(0xFF24211E);
  static const surfaceDarkAlt = Color(0xFF2F2A26);
  static const neoYellow = Color(0xFFFFD84D);
  static const neoBlue = Color(0xFF55C7F4);
  static const neoGreen = Color(0xFFB9E986);
  static const neoPink = Color(0xFFFF97B8);
  static const neoBorder = Color(0xFF1A1817);
  static const mint = Color(0xFF67C7A3);
  static const lavender = Color(0xFF9A8CF2);
  static const sky = Color(0xFF5BA8E8);
  static const peach = Color(0xFFFFB38A);
  static const lineLight = Color(0xFFE4D7C2);
  static const lineDark = Color(0xFF3D3732);

  static LinearGradient warmGradient(Brightness brightness) => LinearGradient(
        colors: brightness == Brightness.dark
            ? const [Color(0xFF3B2D24), Color(0xFF241F1B)]
            : const [Color(0xFFFFE4C7), Color(0xFFFDF7EC)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static const LinearGradient brandGradient = LinearGradient(
    colors: [Color(0xFFF7A34C), Palette.tangerineDeep, Color(0xFF9E4A13)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient pineGradient = LinearGradient(
    colors: [Color(0xFF3E7C6C), Color(0xFF214A40)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

extension AppThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  Color get background => isDark ? Palette.inkDeep : Palette.cream;
  Color get surface => isDark ? Palette.surfaceDark : Palette.creamSoft;
  Color get surfaceAlt => isDark ? Palette.surfaceDarkAlt : Colors.white;
  Color get border => isDark ? Palette.lineDark : Palette.lineLight;
  Color get text => isDark ? Palette.cream : Palette.ink;
  Color get textSoft => isDark ? const Color(0xFFB8ADA0) : Palette.inkSoft;
  Color get accent => Palette.tangerine;
  Color get accentSoft =>
      isDark ? const Color(0xFF4A3324) : const Color(0xFFFFE9D5);
  Color get elevated =>
      isDark ? const Color(0xFF302B27) : const Color(0xFFFFFBF4);
  List<BoxShadow> get softShadow => [
        BoxShadow(
          color: isDark
              ? Colors.black.withValues(alpha: 0.30)
              : const Color(0xFF8A6A45).withValues(alpha: 0.12),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];
}

ThemeData buildTheme(Brightness brightness, {Color? seedColor}) {
  final dark = brightness == Brightness.dark;
  final display = GoogleFonts.baloo2();
  final body = GoogleFonts.plusJakartaSans();
  final baseScheme = ColorScheme.fromSeed(
    seedColor: seedColor ?? Palette.tangerine,
    brightness: brightness,
  );
  final primary = seedColor ?? Palette.tangerine;
  final scheme = baseScheme.copyWith(
    primary: primary,
    onPrimary: seedColor == null ? Colors.white : baseScheme.onPrimary,
    secondary: seedColor == null ? Palette.pine : baseScheme.secondary,
    surface: dark ? Palette.surfaceDark : Palette.creamSoft,
    surfaceContainerHighest: dark ? Palette.surfaceDarkAlt : Colors.white,
    onSurface: dark ? Palette.cream : Palette.ink,
    error: Palette.rose,
  );
  final line = dark ? Palette.lineDark : Palette.lineLight;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: dark ? Palette.inkDeep : Palette.cream,
    colorScheme: scheme,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
    textTheme: TextTheme(
      displayLarge: display.copyWith(
          fontSize: 44, fontWeight: FontWeight.w800, height: 1.03),
      displayMedium: display.copyWith(
          fontSize: 34, fontWeight: FontWeight.w800, height: 1.08),
      displaySmall: display.copyWith(
          fontSize: 27, fontWeight: FontWeight.w800, height: 1.12),
      headlineMedium: display.copyWith(
          fontSize: 22, fontWeight: FontWeight.w800),
      titleLarge: display.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
      titleMedium: display.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700),
      bodyLarge: body.copyWith(
          fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.4),
      bodyMedium: body.copyWith(fontSize: 13.5, height: 1.45),
      bodySmall: body.copyWith(
        fontSize: 11.5,
        height: 1.4,
        color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft,
      ),
      labelLarge: body.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? Palette.inkDeep : Palette.cream,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      elevation: 0,
      titleTextStyle: display.copyWith(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        color: dark ? Palette.cream : Palette.ink,
      ),
      iconTheme: IconThemeData(
        color: dark ? Palette.cream : Palette.ink,
        size: 22,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? Palette.surfaceDark : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: line, width: 1),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: seedColor == null ? Colors.white : baseScheme.onPrimary,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: body.copyWith(fontWeight: FontWeight.w800, fontSize: 14),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: seedColor == null ? Colors.white : baseScheme.onPrimary,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: body.copyWith(fontWeight: FontWeight.w800, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? Palette.cream : Palette.ink,
        side: BorderSide(color: line, width: 1.4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: body.copyWith(fontWeight: FontWeight.w700, fontSize: 13),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? Palette.peach : Palette.tangerineDeep,
        textStyle: body.copyWith(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Palette.surfaceDarkAlt : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: line, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: line, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: primary, width: 1.8),
      ),
      hintStyle: body.copyWith(
        color: dark ? const Color(0xFF8E8378) : const Color(0xFF9B8F82),
        fontSize: 13,
      ),
      labelStyle: TextStyle(color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: dark ? Palette.inkDeep : Palette.creamSoft,
      selectedItemColor: Palette.ink,
      unselectedItemColor: dark ? const Color(0xFF8E8378) : Palette.inkSoft,
      type: BottomNavigationBarType.fixed,
      selectedLabelStyle:
          body.copyWith(fontWeight: FontWeight.w800, fontSize: 10.5),
      unselectedLabelStyle:
          body.copyWith(fontWeight: FontWeight.w600, fontSize: 10.5),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF3A342F) : Palette.ink,
      contentTextStyle: body.copyWith(color: Palette.cream, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? Palette.surfaceDark : Palette.creamSoft,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      titleTextStyle: display.copyWith(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        color: dark ? Palette.cream : Palette.ink,
      ),
      contentTextStyle: body.copyWith(
        fontSize: 13.5,
        height: 1.5,
        color: dark ? const Color(0xFFC9BEB1) : Palette.inkSoft,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? Palette.surfaceDark : Palette.creamSoft,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: dark ? Palette.surfaceDark : Palette.creamSoft,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      showDragHandle: true,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: dark ? Palette.surfaceDarkAlt : Colors.white,
      side: BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: body.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor:
          dark ? Colors.white.withValues(alpha: 0.08) : Palette.creamDeep,
      linearMinHeight: 7,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? primary : null),
    ),
  );
}
