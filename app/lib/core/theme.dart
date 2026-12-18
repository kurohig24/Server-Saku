import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'glass.dart';

/// Satu preset tema: warna aksen, latar terang/gelap, dan gradasi brand.
class AppThemePreset {
  final String id;
  final Color seed;
  final Color accentDeep;

  /// Aksen utama tombol/pilihan. Null berarti memakai [seed].
  final Color? accent;

  /// Gaya visual: kaca hangat bawaan, iOS, One UI, atau HyperOS.
  final GlassStyle style;
  final Color lightBackground;
  final Color lightSurface;
  final Color lightSurfaceAlt;
  final Color darkBackground;
  final Color darkSurface;
  final Color darkSurfaceAlt;
  final Color lightLine;
  final Color darkLine;
  final List<Color> gradient;

  const AppThemePreset({
    required this.id,
    required this.seed,
    required this.accentDeep,
    this.accent,
    this.style = GlassStyle.glass,
    required this.lightBackground,
    required this.lightSurface,
    required this.lightSurfaceAlt,
    required this.darkBackground,
    required this.darkSurface,
    required this.darkSurfaceAlt,
    required this.lightLine,
    required this.darkLine,
    required this.gradient,
  });

  LinearGradient get brandGradient => LinearGradient(
    colors: gradient,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Palet hangat khas ServerSaku: cream, tangerine, pine, ink.
/// Warna tambahan dipakai untuk status dan aksen yang lebih modern.
abstract final class Palette {
  // Alias lama menunjuk ke token kaca supaya layar yang belum ditulis ulang
  // otomatis ikut palet baru tanpa mengubah nama variabelnya.
  static const cream = Glass.paper;
  static const creamSoft = Glass.card;
  static const creamDeep = Color(0xFFE7DFCF);
  static const ink = Glass.ink;
  static const inkSoft = Glass.ink2;
  static const tangerine = Color(0xFFF08A3C);
  static const tangerineDeep = Color(0xFFC96A1E);
  static const pine = Color(0xFF2F6153);
  static const rose = Color(0xFFC75D5D);
  static const inkDeep = Glass.navy;
  static const surfaceDark = Color(0xFF131C33);
  static const surfaceDarkAlt = Color(0xFF1A2440);
  static const neoYellow = Glass.lime;
  static const neoBlue = Glass.blue;
  static const neoGreen = Glass.mint;
  static const neoPink = Glass.pink;
  static const neoBorder = Glass.ink;
  static const mint = Glass.mint;
  static const lavender = Color(0xFF9A8CF2);
  static const sky = Glass.blue;
  static const peach = Color(0xFFFFB38A);
  static const lineLight = Color(0xFFE4D7C2);
  static const lineDark = Color(0xFF3D3732);

  /// Preset yang sedang aktif. Diubah dari pengaturan lalu dibaca oleh ThemeData.
  static AppThemePreset themePreset = AppThemes.saku;

  static LinearGradient get brandGradient => themePreset.brandGradient;

  static LinearGradient warmGradient(Brightness brightness) => LinearGradient(
    colors: brightness == Brightness.dark
        ? const [Color(0xFF3B2D24), Color(0xFF241F1B)]
        : const [Color(0xFFFFE4C7), Color(0xFFFDF7EC)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient pineGradient = LinearGradient(
    colors: [Color(0xFF3E7C6C), Color(0xFF214A40)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Daftar tema bawaan. Semua bisa dipakai di mode terang maupun gelap.
abstract final class AppThemes {
  static const saku = AppThemePreset(
    id: 'saku',
    seed: Palette.tangerine,
    accent: Glass.lime,
    accentDeep: Palette.tangerineDeep,
    lightBackground: Palette.cream,
    lightSurface: Palette.creamSoft,
    lightSurfaceAlt: Colors.white,
    darkBackground: Palette.inkDeep,
    darkSurface: Palette.surfaceDark,
    darkSurfaceAlt: Palette.surfaceDarkAlt,
    lightLine: Palette.lineLight,
    darkLine: Palette.lineDark,
    gradient: [Color(0xFFF7A34C), Palette.tangerineDeep, Color(0xFF9E4A13)],
  );

  static const ocean = AppThemePreset(
    id: 'ocean',
    seed: Color(0xFF2C7DA0),
    accentDeep: Color(0xFF1B5A78),
    lightBackground: Color(0xFFEAF4F9),
    lightSurface: Color(0xFFF5FBFE),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF0D1B22),
    darkSurface: Color(0xFF12252F),
    darkSurfaceAlt: Color(0xFF1A3240),
    lightLine: Color(0xFFCFE3EC),
    darkLine: Color(0xFF2A4A5A),
    gradient: [Color(0xFF54B8D8), Color(0xFF2C7DA0), Color(0xFF1B5A78)],
  );

  static const forest = AppThemePreset(
    id: 'forest',
    seed: Color(0xFF3E7C59),
    accentDeep: Color(0xFF245239),
    lightBackground: Color(0xFFEDF5EE),
    lightSurface: Color(0xFFF6FBF6),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF0E1A13),
    darkSurface: Color(0xFF14251B),
    darkSurfaceAlt: Color(0xFF1D3327),
    lightLine: Color(0xFFD2E4D6),
    darkLine: Color(0xFF2C4636),
    gradient: [Color(0xFF6FBF8B), Color(0xFF3E7C59), Color(0xFF245239)],
  );

  static const sunset = AppThemePreset(
    id: 'sunset',
    seed: Color(0xFFD95F59),
    accentDeep: Color(0xFFA63A44),
    lightBackground: Color(0xFFFFF0E9),
    lightSurface: Color(0xFFFFF8F4),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF1E1210),
    darkSurface: Color(0xFF2A1A17),
    darkSurfaceAlt: Color(0xFF3A2420),
    lightLine: Color(0xFFF1D3C6),
    darkLine: Color(0xFF4A302A),
    gradient: [Color(0xFFF59E7C), Color(0xFFD95F59), Color(0xFFA63A44)],
  );

  static const lavender = AppThemePreset(
    id: 'lavender',
    seed: Color(0xFF7B61C9),
    accentDeep: Color(0xFF5B45A0),
    lightBackground: Color(0xFFF2EFFB),
    lightSurface: Color(0xFFFAF8FF),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF14111F),
    darkSurface: Color(0xFF1E1A2D),
    darkSurfaceAlt: Color(0xFF2A2440),
    lightLine: Color(0xFFDDD6F2),
    darkLine: Color(0xFF3A3358),
    gradient: [Color(0xFFA78BFA), Color(0xFF7B61C9), Color(0xFF5B45A0)],
  );

  static const midnight = AppThemePreset(
    id: 'midnight',
    seed: Color(0xFF4C6FBF),
    accentDeep: Color(0xFF2D4A8A),
    lightBackground: Color(0xFFEEF2FA),
    lightSurface: Color(0xFFF7F9FE),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF0B0F18),
    darkSurface: Color(0xFF121826),
    darkSurfaceAlt: Color(0xFF1B2436),
    lightLine: Color(0xFFD3DBEC),
    darkLine: Color(0xFF2C3850),
    gradient: [Color(0xFF6C8FE0), Color(0xFF4C6FBF), Color(0xFF2D4A8A)],
  );

  static const kali = AppThemePreset(
    id: 'kali',
    seed: Color(0xFF3FA9D9),
    accentDeep: Color(0xFF1E6F94),
    lightBackground: Color(0xFFEAF1F5),
    lightSurface: Color(0xFFF5F9FC),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF070B0E),
    darkSurface: Color(0xFF0F151A),
    darkSurfaceAlt: Color(0xFF182129),
    lightLine: Color(0xFFCBD9E2),
    darkLine: Color(0xFF263440),
    gradient: [Color(0xFF59C7F0), Color(0xFF2A87B3), Color(0xFF12506E)],
  );

  static const aapanel = AppThemePreset(
    id: 'aapanel',
    seed: Color(0xFF2AA84A),
    accentDeep: Color(0xFF1B7A33),
    lightBackground: Color(0xFFEDF7EF),
    lightSurface: Color(0xFFF6FCF7),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF07130B),
    darkSurface: Color(0xFF0E2114),
    darkSurfaceAlt: Color(0xFF16301D),
    lightLine: Color(0xFFCDE6D3),
    darkLine: Color(0xFF24422C),
    gradient: [Color(0xFF57C96F), Color(0xFF2AA84A), Color(0xFF186B2C)],
  );

  static const naruto = AppThemePreset(
    id: 'naruto',
    seed: Color(0xFFF08A24),
    accentDeep: Color(0xFFB85C0E),
    lightBackground: Color(0xFFFFF3E4),
    lightSurface: Color(0xFFFFF9F1),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF0B1220),
    darkSurface: Color(0xFF111B2E),
    darkSurfaceAlt: Color(0xFF1A2740),
    lightLine: Color(0xFFF2D8B8),
    darkLine: Color(0xFF2C3D5C),
    gradient: [Color(0xFFFFC24D), Color(0xFFF08A24), Color(0xFFB85C0E)],
  );

  static const onePiece = AppThemePreset(
    id: 'onepiece',
    seed: Color(0xFFD64545),
    accentDeep: Color(0xFF9E2F3A),
    lightBackground: Color(0xFFFFF3E6),
    lightSurface: Color(0xFFFFFAF3),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF081824),
    darkSurface: Color(0xFF0E2433),
    darkSurfaceAlt: Color(0xFF153144),
    lightLine: Color(0xFFF0D9BF),
    darkLine: Color(0xFF24465C),
    gradient: [Color(0xFFF4C542), Color(0xFFD64545), Color(0xFF8E2A33)],
  );

  static const blackClover = AppThemePreset(
    id: 'blackclover',
    seed: Color(0xFF2E9E63),
    accentDeep: Color(0xFF1C6E44),
    lightBackground: Color(0xFFEEF6F1),
    lightSurface: Color(0xFFF7FCF9),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF050A07),
    darkSurface: Color(0xFF0C1710),
    darkSurfaceAlt: Color(0xFF142419),
    lightLine: Color(0xFFCFE4D7),
    darkLine: Color(0xFF223A2A),
    gradient: [Color(0xFFD9B44A), Color(0xFF2E9E63), Color(0xFF144C2F)],
  );

  static const waifu = AppThemePreset(
    id: 'waifu',
    seed: Color(0xFFE86FA6),
    accentDeep: Color(0xFFB34A82),
    lightBackground: Color(0xFFFFF0F6),
    lightSurface: Color(0xFFFFF8FB),
    lightSurfaceAlt: Colors.white,
    darkBackground: Color(0xFF1B1016),
    darkSurface: Color(0xFF271821),
    darkSurfaceAlt: Color(0xFF37222E),
    lightLine: Color(0xFFF3D3E2),
    darkLine: Color(0xFF4A3040),
    gradient: [Color(0xFFFFB3D1), Color(0xFFE86FA6), Color(0xFFB34A82)],
  );

  static const ios = AppThemePreset(
    id: 'ios',
    style: GlassStyle.ios,
    seed: Color(0xFF0A84FF),
    accentDeep: Color(0xFF0060DF),
    lightBackground: Color(0xFFF2F2F7),
    lightSurface: Color(0xFFFFFFFF),
    lightSurfaceAlt: Color(0xFFFFFFFF),
    darkBackground: Color(0xFF000000),
    darkSurface: Color(0xFF1C1C1E),
    darkSurfaceAlt: Color(0xFF2C2C2E),
    lightLine: Color(0xFFD1D1D6),
    darkLine: Color(0xFF38383A),
    gradient: [Color(0xFF64D2FF), Color(0xFF0A84FF), Color(0xFF0060DF)],
  );

  static const oneUi = AppThemePreset(
    id: 'oneui',
    style: GlassStyle.oneui,
    seed: Color(0xFF3E7BFA),
    accentDeep: Color(0xFF1E5BD8),
    lightBackground: Color(0xFFF4F5F7),
    lightSurface: Color(0xFFFFFFFF),
    lightSurfaceAlt: Color(0xFFECEFF4),
    darkBackground: Color(0xFF000000),
    darkSurface: Color(0xFF16181D),
    darkSurfaceAlt: Color(0xFF22252C),
    lightLine: Color(0xFFDDE1E8),
    darkLine: Color(0xFF2F333C),
    gradient: [Color(0xFF6EA8FF), Color(0xFF3E7BFA), Color(0xFF1E5BD8)],
  );

  static const hyperOs = AppThemePreset(
    id: 'hyperos',
    style: GlassStyle.hyperos,
    seed: Color(0xFFFF6A00),
    accentDeep: Color(0xFFD94800),
    lightBackground: Color(0xFFF7F5F2),
    lightSurface: Color(0xFFFFFFFF),
    lightSurfaceAlt: Color(0xFFF0ECE6),
    darkBackground: Color(0xFF0A0A0C),
    darkSurface: Color(0xFF17181C),
    darkSurfaceAlt: Color(0xFF23252B),
    lightLine: Color(0xFFE6DFD5),
    darkLine: Color(0xFF333640),
    gradient: [Color(0xFFFFB340), Color(0xFFFF6A00), Color(0xFFD94800)],
  );

  static const all = [
    saku,
    ios,
    oneUi,
    hyperOs,
    ocean,
    forest,
    sunset,
    lavender,
    midnight,
    kali,
    aapanel,
    naruto,
    onePiece,
    blackClover,
    waifu,
  ];

  static AppThemePreset byId(String? id) =>
      all.firstWhere((theme) => theme.id == id, orElse: () => saku);

  static String normalize(String? id) => byId(id).id;
}

abstract final class AppFonts {
  static const all = ['saku', 'modern', 'tech', 'soft', 'editorial', 'rounded'];

  static TextStyle display(String? id) => switch (id) {
    'modern' => GoogleFonts.outfit(),
    'tech' => GoogleFonts.spaceGrotesk(),
    'soft' => GoogleFonts.nunito(),
    'editorial' => GoogleFonts.playfairDisplay(),
    'rounded' => GoogleFonts.rubik(),
    _ => GoogleFonts.baloo2(),
  };

  static TextStyle body(String? id) => switch (id) {
    'modern' => GoogleFonts.inter(),
    'tech' => GoogleFonts.inter(),
    'soft' => GoogleFonts.nunito(),
    'editorial' => GoogleFonts.lora(),
    'rounded' => GoogleFonts.rubik(),
    _ => GoogleFonts.plusJakartaSans(),
  };

  static String normalize(String? id) => all.contains(id) ? id! : 'saku';
}

/// Token kaca yang dipakai bersama tema Material.
extension AppThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  Color get background => Theme.of(this).scaffoldBackgroundColor;
  Color get surface => Theme.of(this).colorScheme.surface;
  Color get surfaceAlt => Theme.of(this).colorScheme.surfaceContainerHighest;
  Color get border => isDark
      ? Colors.white.withValues(alpha: 0.10)
      : Glass.ink.withValues(alpha: 0.10);
  Color get text => Theme.of(this).colorScheme.onSurface;
  Color get textSoft => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get accent => GlassColors.of(this).accent;
  Color get accentSoft =>
      GlassColors.of(this).accent.withValues(alpha: isDark ? 0.20 : 0.24);
  Color get elevated => surface;

  List<BoxShadow> get softShadow => [
    BoxShadow(
      color: isDark
          ? Colors.black.withValues(alpha: 0.50)
          : Glass.ink.withValues(alpha: 0.10),
      blurRadius: 30,
      spreadRadius: -18,
      offset: const Offset(0, 14),
    ),
  ];
}

/// Tema "kaca di atas kertas" dengan preset pilihan: Saku (kaca hangat),
/// iOS, One UI, HyperOS, dan palet lain. Semua tetap memakai token kaca
/// [GlassPanel]/[SoftCard] supaya identitas ServerSaku terjaga.
ThemeData buildTheme(
  Brightness brightness, {
  Color? seedColor,
  AppThemePreset? preset,
  String fontId = 'saku',
}) {
  final dark = brightness == Brightness.dark;
  final chosen = preset ?? AppThemes.saku;
  final style = chosen.style;
  final accent = seedColor ?? chosen.accent ?? chosen.seed;
  final onAccent = accent.computeLuminance() > 0.45 ? Glass.ink : Colors.white;

  final colors = _glassColors(chosen, dark: dark, accent: accent);
  final blooms = _bloomsFor(chosen, accent);
  final radiusScale = switch (style) {
    GlassStyle.ios => 0.72,
    GlassStyle.oneui => 1.15,
    GlassStyle.hyperos => 0.9,
    GlassStyle.glass => 1.0,
  };
  final bloomOpacity = switch (style) {
    GlassStyle.ios => 0.68,
    GlassStyle.oneui => 0.9,
    GlassStyle.hyperos => 0.88,
    GlassStyle.glass => 1.0,
  };

  const display = TextStyle(fontFamily: Glass.displayFamily);
  const body = TextStyle(fontFamily: Glass.bodyFamily);

  final paper = colors.bg;
  final card = dark ? chosen.darkSurface : chosen.lightSurface;
  final cardAlt = dark ? chosen.darkSurfaceAlt : chosen.lightSurfaceAlt;
  final textColor = colors.fg;
  final softColor = colors.fg2;
  final faintColor = colors.fg3;
  final line = dark
      ? Colors.white.withValues(alpha: 0.12)
      : Glass.ink.withValues(alpha: 0.10);
  final hard = dark ? Colors.white.withValues(alpha: 0.85) : colors.fg;

  final base = ColorScheme.fromSeed(seedColor: accent, brightness: brightness);
  final scheme = base.copyWith(
    primary: accent,
    onPrimary: onAccent,
    secondary: colors.accentAlt,
    onSecondary: colors.accentAlt.computeLuminance() > 0.45
        ? Glass.ink
        : Colors.white,
    error: colors.danger,
    onError: Glass.ink,
    surface: card,
    onSurface: textColor,
    onSurfaceVariant: softColor,
    surfaceContainerHighest: cardAlt,
    outline: line,
    outlineVariant: line,
  );

  final controlRadius = switch (style) {
    GlassStyle.ios => 12.0,
    GlassStyle.oneui => 26.0,
    GlassStyle.hyperos => 22.0,
    GlassStyle.glass => 20.0,
  };
  final fieldRadius = switch (style) {
    GlassStyle.ios => 10.0,
    GlassStyle.oneui => 16.0,
    GlassStyle.hyperos => 14.0,
    GlassStyle.glass => 14.0,
  };
  final buttonShape = style == GlassStyle.glass
      ? const StadiumBorder(side: BorderSide(color: Glass.ink, width: 1.4))
      : RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            style == GlassStyle.ios ? 12 : 999,
          ),
        );
  final displayWeight = style == GlassStyle.ios
      ? FontWeight.w700
      : FontWeight.w800;
  final titleSpacing = style == GlassStyle.ios ? -0.2 : -0.4;

  RoundedRectangleBorder rounded(double radius, {BorderSide? side}) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius * radiusScale),
        side: side ?? BorderSide(color: line),
      );

  OutlineInputBorder field(double radius, {BorderSide? side}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius * radiusScale),
        borderSide: side ?? BorderSide(color: line),
      );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: paper,
    colorScheme: scheme,
    splashFactory: style == GlassStyle.ios
        ? InkRipple.splashFactory
        : InkSparkle.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.fuchsia: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
    visualDensity: style == GlassStyle.oneui
        ? VisualDensity.comfortable
        : VisualDensity.standard,
    extensions: [
      GlassThemeExt(
        style: style,
        colors: colors,
        radiusScale: radiusScale,
        bloomOpacity: bloomOpacity,
        blooms: blooms,
      ),
    ],
    textTheme: TextTheme(
      displayLarge: display.copyWith(
        fontSize: 44,
        fontWeight: displayWeight,
        height: 1.03,
        letterSpacing: -1.6,
      ),
      displayMedium: display.copyWith(
        fontSize: 34,
        fontWeight: displayWeight,
        height: 1.08,
        letterSpacing: -1.2,
      ),
      displaySmall: display.copyWith(
        fontSize: 26,
        fontWeight: displayWeight,
        height: 1.12,
        letterSpacing: style == GlassStyle.ios ? -0.5 : -0.8,
      ),
      headlineMedium: display.copyWith(
        fontSize: 21,
        fontWeight: displayWeight,
        letterSpacing: -0.4,
      ),
      titleLarge: display.copyWith(
        fontSize: 19,
        fontWeight: displayWeight,
        letterSpacing: -0.3,
      ),
      titleMedium: display.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
      titleSmall: body.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        height: 1.3,
        letterSpacing: -0.1,
      ),
      headlineSmall: display.copyWith(
        fontSize: 24,
        fontWeight: displayWeight,
        height: 1.12,
        letterSpacing: -0.6,
      ),
      bodyLarge: body.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        height: 1.45,
      ),
      bodyMedium: body.copyWith(fontSize: 13.5, height: 1.5),
      bodySmall: body.copyWith(fontSize: 11.5, height: 1.45, color: softColor),
      labelLarge: body.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
      labelMedium: body.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600),
      labelSmall: body.copyWith(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: style == GlassStyle.ios,
      elevation: 0,
      titleTextStyle: display.copyWith(
        fontSize: 20,
        fontWeight: displayWeight,
        letterSpacing: titleSpacing,
        color: textColor,
      ),
      iconTheme: IconThemeData(color: textColor, size: 21),
      actionsIconTheme: IconThemeData(color: textColor, size: 21),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: cardAlt,
      surfaceTintColor: Colors.transparent,
      shape: rounded(20),
      margin: EdgeInsets.zero,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: onAccent,
        disabledBackgroundColor: accent.withValues(alpha: 0.35),
        disabledForegroundColor: onAccent.withValues(alpha: 0.55),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: buttonShape,
        textStyle: display.copyWith(
          fontWeight: FontWeight.w800,
          fontSize: 13.5,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: cardAlt,
        foregroundColor: textColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: rounded(14),
        textStyle: body.copyWith(fontWeight: FontWeight.w700, fontSize: 13.5),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: textColor,
        side: BorderSide(color: line, width: 1.2),
        backgroundColor: cardAlt.withValues(alpha: dark ? 0.35 : 0.55),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        shape: rounded(999),
        textStyle: body.copyWith(fontWeight: FontWeight.w700, fontSize: 12.5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: textColor,
        textStyle: body.copyWith(fontWeight: FontWeight.w700),
        shape: rounded(12, side: BorderSide.none),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cardAlt.withValues(alpha: dark ? 0.55 : 0.70),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: field(fieldRadius),
      enabledBorder: field(fieldRadius),
      focusedBorder: field(
        fieldRadius,
        side: BorderSide(
          color: style == GlassStyle.glass ? hard : accent,
          width: 1.4,
        ),
      ),
      errorBorder: field(
        fieldRadius,
        side: BorderSide(color: colors.danger, width: 1.2),
      ),
      hintStyle: body.copyWith(color: faintColor, fontSize: 13),
      labelStyle: body.copyWith(color: softColor, fontSize: 13),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent,
      foregroundColor: onAccent,
      elevation: style == GlassStyle.glass ? 6 : 2,
      focusElevation: 6,
      hoverElevation: 8,
      highlightElevation: 4,
      extendedTextStyle: display.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w800,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(controlRadius * radiusScale),
        side: style == GlassStyle.glass
            ? const BorderSide(color: Glass.ink, width: 1.6)
            : BorderSide.none,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? accent
              : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? onAccent : softColor,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: line)),
        textStyle: WidgetStatePropertyAll(
          body.copyWith(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: card,
      surfaceTintColor: Colors.transparent,
      elevation: 10,
      shape: rounded(16),
      textStyle: body.copyWith(fontSize: 13.5, color: textColor),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: textColor,
      unselectedLabelColor: softColor,
      indicatorColor: accent,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: line,
      labelStyle: display.copyWith(fontSize: 13, fontWeight: FontWeight.w800),
      unselectedLabelStyle: body.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(foregroundColor: WidgetStatePropertyAll(textColor)),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: Colors.transparent,
      selectedItemColor: textColor,
      unselectedItemColor: faintColor,
      type: BottomNavigationBarType.fixed,
      selectedLabelStyle: body.copyWith(
        fontWeight: FontWeight.w700,
        fontSize: 10.5,
      ),
      unselectedLabelStyle: body.copyWith(
        fontWeight: FontWeight.w600,
        fontSize: 10.5,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: style == GlassStyle.glass
          ? (dark ? accent : colors.fg)
          : (dark
                ? cardAlt
                : (style == GlassStyle.ios
                      ? const Color(0xFF1C1C1E)
                      : colors.fg)),
      contentTextStyle: body.copyWith(
        color: style == GlassStyle.glass
            ? (dark ? onAccent : colors.bg)
            : Colors.white,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      shape: rounded(14, side: BorderSide.none),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: rounded(style == GlassStyle.ios ? 18 : 24),
      titleTextStyle: display.copyWith(
        fontSize: 20,
        fontWeight: displayWeight,
        letterSpacing: titleSpacing,
        color: textColor,
      ),
      contentTextStyle: body.copyWith(
        fontSize: 13.5,
        height: 1.5,
        color: softColor,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(style == GlassStyle.ios ? 14 : 26),
        ),
      ),
      showDragHandle: true,
      dragHandleColor: line,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: cardAlt.withValues(alpha: dark ? 0.55 : 0.75),
      selectedColor: accent,
      side: BorderSide(color: line),
      shape: rounded(12, side: BorderSide(color: line)),
      labelStyle: body.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: textColor,
      ),
      secondaryLabelStyle: body.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: onAccent,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    ),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: accent,
      linearTrackColor: dark
          ? Colors.white.withValues(alpha: 0.10)
          : Glass.ink.withValues(alpha: 0.08),
      linearMinHeight: 7,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? (style == GlassStyle.glass ? onAccent : Colors.white)
            : (dark ? faintColor : Colors.white),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent
            : (dark
                  ? Colors.white.withValues(alpha: 0.10)
                  : Glass.ink.withValues(alpha: 0.14)),
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? Colors.transparent : line,
      ),
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) && style == GlassStyle.glass
            ? Icon(Icons.check_rounded, size: 12, color: onAccent)
            : null,
      ),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? (style == GlassStyle.glass ? colors.fg : accent)
            : softColor,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? accent : null,
      ),
      checkColor: WidgetStatePropertyAll(onAccent),
      side: BorderSide(color: line, width: 1.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: softColor,
      textColor: textColor,
      subtitleTextStyle: body.copyWith(fontSize: 12, color: softColor),
      titleTextStyle: body.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: dark ? accent : colors.fg,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: body.copyWith(
        color: dark ? onAccent : colors.bg,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

GlassColors _glassColors(
  AppThemePreset preset, {
  required bool dark,
  required Color accent,
}) {
  final bg = dark ? preset.darkBackground : preset.lightBackground;
  final surface = dark ? preset.darkSurface : preset.lightSurface;
  final fg = dark ? Glass.fgDark : Glass.ink;
  final fg2 = dark ? Glass.fgDark2 : Glass.ink2;
  final fg3 = dark ? Glass.fgDark3 : Glass.ink3;
  final style = preset.style;
  final onAccent = accent.computeLuminance() > 0.45 ? Glass.ink : Colors.white;
  final accentAlt = preset.accentDeep.computeLuminance() > 0.08
      ? preset.accentDeep
      : preset.gradient.first;
  final danger = dark ? const Color(0xFFFF6B81) : Palette.rose;
  final isGlass = style == GlassStyle.glass;

  return GlassColors(
    isDark: dark,
    bg: bg,
    fg: fg,
    fg2: fg2,
    fg3: fg3,
    glassTop: surface.withValues(
      alpha: switch (style) {
        GlassStyle.ios => dark ? 0.22 : 0.92,
        GlassStyle.oneui => dark ? 0.18 : 0.94,
        GlassStyle.hyperos => dark ? 0.16 : 0.88,
        GlassStyle.glass => dark ? 0.11 : 0.82,
      },
    ),
    glassBottom: surface.withValues(
      alpha: switch (style) {
        GlassStyle.ios => dark ? 0.14 : 0.78,
        GlassStyle.oneui => dark ? 0.10 : 0.84,
        GlassStyle.hyperos => dark ? 0.09 : 0.70,
        GlassStyle.glass => dark ? 0.035 : 0.54,
      },
    ),
    hairline: isGlass
        ? (dark
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.85))
        : (dark ? preset.darkLine : Colors.white),
    edge: isGlass
        ? (dark
              ? Colors.white.withValues(alpha: 0.20)
              : Colors.white.withValues(alpha: 0.90))
        : (dark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.94)),
    track: (dark ? Colors.white : Glass.ink).withValues(
      alpha: dark ? 0.12 : 0.12,
    ),
    dot: (dark ? Colors.white : Glass.ink).withValues(
      alpha: dark ? 0.06 : (isGlass ? 0.07 : 0.05),
    ),
    shadow: (dark ? Colors.black : Glass.ink).withValues(
      alpha: dark ? 0.60 : 0.25,
    ),
    panelShadow: [
      BoxShadow(
        color: (dark ? Colors.black : Glass.ink).withValues(
          alpha: dark ? (isGlass ? 0.90 : 0.55) : (isGlass ? 0.55 : 0.12),
        ),
        blurRadius: switch (style) {
          GlassStyle.ios => 30,
          GlassStyle.oneui => 34,
          GlassStyle.hyperos => 36,
          GlassStyle.glass => 46,
        },
        spreadRadius: switch (style) {
          GlassStyle.ios => -16,
          GlassStyle.oneui => -20,
          GlassStyle.hyperos => -20,
          GlassStyle.glass => -26,
        },
        offset: switch (style) {
          GlassStyle.ios => const Offset(0, 10),
          GlassStyle.oneui => const Offset(0, 12),
          GlassStyle.hyperos => const Offset(0, 14),
          GlassStyle.glass => const Offset(0, 22),
        },
      ),
    ],
    softShadow: [
      BoxShadow(
        color: (dark ? Colors.black : Glass.ink).withValues(
          alpha: dark ? (isGlass ? 0.40 : 0.30) : (isGlass ? 0.18 : 0.07),
        ),
        blurRadius: style == GlassStyle.ios ? 20 : 30,
        spreadRadius: -20,
        offset: Offset(0, style == GlassStyle.ios ? 7 : 12),
      ),
    ],
    accent: accent,
    onAccent: onAccent,
    accentAlt: accentAlt,
    danger: danger,
  );
}

List<Color> _bloomsFor(AppThemePreset preset, Color accent) {
  if (preset.id == 'saku' && accent == Glass.lime) {
    return GlassThemeExt.defaultBlooms;
  }
  switch (preset.id) {
    case 'ios':
      return const [
        Color(0xFF0A84FF),
        Color(0xFF5AC8FA),
        Color(0xFFAF52DE),
        Color(0xFFFF9F0A),
        Color(0xFF34C759),
      ];
    case 'oneui':
      return const [
        Color(0xFF3E7BFA),
        Color(0xFF6EA8FF),
        Color(0xFF36C5F0),
        Color(0xFF8E7CFF),
        Color(0xFF4CD2A5),
      ];
    case 'hyperos':
      return const [
        Color(0xFFFF6A00),
        Color(0xFFFFB340),
        Color(0xFF3D7EFF),
        Color(0xFFFF5A5F),
        Color(0xFF29C7AC),
      ];
  }
  return [
    preset.gradient[0],
    accent,
    preset.accentDeep,
    preset.gradient.length > 2 ? preset.gradient[2] : preset.seed,
    accent.withValues(alpha: 0.9),
  ];
}
