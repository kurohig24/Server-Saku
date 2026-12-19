import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/core/glass.dart';
import 'package:serversaku/core/theme.dart';

void main() {
  tearDown(() => Palette.themePreset = AppThemes.saku);

  group('Preset tema iOS / One UI / HyperOS', () {
    test('daftar tema punya id unik dan urutan baru', () {
      expect(
        AppThemes.all.map((theme) => theme.id).toSet().length,
        AppThemes.all.length,
      );
      expect(AppThemes.all.take(4).map((theme) => theme.id).toList(), [
        'saku',
        'ios',
        'oneui',
        'hyperos',
      ]);
      expect(AppThemes.byId('tidak-ada'), AppThemes.saku);
      expect(AppThemes.byId('ios'), AppThemes.ios);
      expect(AppThemes.byId('oneui'), AppThemes.oneUi);
      expect(AppThemes.byId('hyperos'), AppThemes.hyperOs);
    });

    test('setiap preset memakai gaya, aksen, dan radius berbeda', () {
      final ios = buildTheme(Brightness.light, preset: AppThemes.ios);
      final oneUi = buildTheme(Brightness.light, preset: AppThemes.oneUi);
      final hyper = buildTheme(Brightness.light, preset: AppThemes.hyperOs);
      final saku = buildTheme(Brightness.light, preset: AppThemes.saku);

      expect(ios.extension<GlassThemeExt>()?.style, GlassStyle.ios);
      expect(oneUi.extension<GlassThemeExt>()?.style, GlassStyle.oneui);
      expect(hyper.extension<GlassThemeExt>()?.style, GlassStyle.hyperos);
      expect(saku.extension<GlassThemeExt>()?.style, GlassStyle.glass);

      expect(ios.colorScheme.primary, const Color(0xFF0A84FF));
      expect(oneUi.colorScheme.primary, const Color(0xFF3E7BFA));
      expect(hyper.colorScheme.primary, const Color(0xFFFF6A00));
      expect(saku.colorScheme.primary, Glass.lime);

      expect(ios.extension<GlassThemeExt>()?.radiusScale, 0.72);
      expect(oneUi.extension<GlassThemeExt>()?.radiusScale, 1.15);
      expect(hyper.extension<GlassThemeExt>()?.radiusScale, 0.9);

      expect(ios.scaffoldBackgroundColor, const Color(0xFFF2F2F7));
      expect(oneUi.scaffoldBackgroundColor, const Color(0xFFF4F5F7));
      expect(hyper.scaffoldBackgroundColor, const Color(0xFFF7F5F2));

      // Palet bloom khas tiap gaya.
      expect(
        ios.extension<GlassThemeExt>()?.blooms,
        contains(const Color(0xFF0A84FF)),
      );
      expect(
        hyper.extension<GlassThemeExt>()?.blooms,
        contains(const Color(0xFFFF6A00)),
      );
      expect(
        saku.extension<GlassThemeExt>()?.blooms,
        GlassThemeExt.defaultBlooms,
      );
    });

    test('mode gelap mengikuti palet preset', () {
      final iosDark = buildTheme(Brightness.dark, preset: AppThemes.ios);
      final oneUiDark = buildTheme(Brightness.dark, preset: AppThemes.oneUi);
      final hyperDark = buildTheme(Brightness.dark, preset: AppThemes.hyperOs);
      expect(iosDark.brightness, Brightness.dark);
      expect(iosDark.scaffoldBackgroundColor, const Color(0xFF000000));
      expect(iosDark.colorScheme.surface, const Color(0xFF1C1C1E));
      expect(
        iosDark.extension<GlassThemeExt>()?.colors.accent,
        const Color(0xFF0A84FF),
      );
      expect(oneUiDark.colorScheme.surface, const Color(0xFF16181D));
      expect(hyperDark.colorScheme.surface, const Color(0xFF17181C));
      expect(
        hyperDark.extension<GlassThemeExt>()?.colors.accent,
        const Color(0xFFFF6A00),
      );
      expect(oneUiDark.scaffoldBackgroundColor, const Color(0xFF000000));
      expect(hyperDark.scaffoldBackgroundColor, const Color(0xFF0A0A0C));
    });

    test('seedColor kustom menimpa aksen preset tanpa mengganti gaya', () {
      final custom = buildTheme(
        Brightness.light,
        preset: AppThemes.ios,
        seedColor: const Color(0xFF123456),
      );
      expect(custom.colorScheme.primary, const Color(0xFF123456));
      expect(custom.extension<GlassThemeExt>()?.style, GlassStyle.ios);
      expect(
        custom.extension<GlassThemeExt>()?.colors.accent,
        const Color(0xFF123456),
      );
    });

    test('Palette.themePreset dipakai gradien brand', () {
      Palette.themePreset = AppThemes.hyperOs;
      expect(
        Palette.brandGradient.colors.first,
        AppThemes.hyperOs.gradient.first,
      );
      expect(
        Palette.brandGradient.colors.last,
        AppThemes.hyperOs.gradient.last,
      );
    });
  });
}
