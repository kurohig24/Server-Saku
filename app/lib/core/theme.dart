import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet hangat terinspirasi meowslim.id: cream, tangerine, pine, ink.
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
  static const inkDeep = Color(0xFF1A1817);
  static const surfaceDark = Color(0xFF2A2724);
  static const surfaceDarkAlt = Color(0xFF342F2B);
  static const neoYellow = Color(0xFFFFD84D);
  static const neoBlue = Color(0xFF55C7F4);
  static const neoGreen = Color(0xFFB9E986);
  static const neoPink = Color(0xFFFF97B8);
  static const neoBorder = Color(0xFF1A1817);
}

extension AppThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  Color get background => isDark ? Palette.inkDeep : Palette.cream;
  Color get surface => isDark ? Palette.surfaceDark : Palette.creamSoft;
  Color get surfaceAlt => isDark ? Palette.surfaceDarkAlt : Colors.white;
  Color get border => isDark ? const Color(0xFF3F3934) : Palette.creamDeep;
  Color get text => isDark ? Palette.cream : Palette.ink;
  Color get textSoft => isDark ? const Color(0xFFB8ADA0) : Palette.inkSoft;
  Color get accent => Palette.tangerine;
}

ThemeData buildTheme(Brightness brightness, {Color? seedColor}) {
  final dark = brightness == Brightness.dark;
  final display = GoogleFonts.baloo2();
  final body = GoogleFonts.nunito();
  final baseScheme = ColorScheme.fromSeed(
    seedColor: seedColor ?? Palette.tangerine,
    brightness: brightness,
  );
  final scheme = baseScheme.copyWith(
    primary: seedColor == null ? Palette.tangerine : baseScheme.primary,
    onPrimary: seedColor == null ? Colors.white : baseScheme.onPrimary,
    secondary: seedColor == null ? Palette.pine : baseScheme.secondary,
    surface: dark ? Palette.surfaceDark : Palette.creamSoft,
    onSurface: dark ? Palette.cream : Palette.ink,
    error: Palette.rose,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: dark ? Palette.inkDeep : Palette.cream,
    colorScheme: scheme,
    textTheme: TextTheme(
      displayLarge: display.copyWith(fontSize: 44, fontWeight: FontWeight.w800, height: 1.05),
      displayMedium: display.copyWith(fontSize: 34, fontWeight: FontWeight.w800, height: 1.1),
      displaySmall: display.copyWith(fontSize: 26, fontWeight: FontWeight.w700),
      headlineMedium: display.copyWith(fontSize: 22, fontWeight: FontWeight.w800),
      titleLarge: display.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
      titleMedium: display.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      bodyLarge: body.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      bodyMedium: body.copyWith(fontSize: 14),
      bodySmall: body.copyWith(fontSize: 12, color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft),
      labelLarge: body.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? Palette.surfaceDark : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: dark ? Palette.cream : Palette.neoBorder,
          width: 2.5,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Palette.tangerine,
        foregroundColor: Palette.ink,
        side: const BorderSide(color: Palette.neoBorder, width: 2.5),
        elevation: 0,
        shadowColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: body.copyWith(fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? Palette.cream : Palette.ink,
        side: const BorderSide(color: Palette.neoBorder, width: 2.5),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: body.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Palette.surfaceDarkAlt : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Palette.neoBorder, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Palette.neoBorder, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Palette.neoBorder, width: 2.5),
      ),
      labelStyle: TextStyle(color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: dark ? Palette.inkDeep : Palette.creamSoft,
      selectedItemColor: Palette.ink,
      unselectedItemColor: dark ? const Color(0xFF8E8378) : Palette.inkSoft,
      type: BottomNavigationBarType.fixed,
      selectedLabelStyle: body.copyWith(fontWeight: FontWeight.w800, fontSize: 11),
      unselectedLabelStyle: body.copyWith(fontWeight: FontWeight.w600, fontSize: 11),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
