import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Bahasa visual "kaca di atas kertas" (tema terang) dan "kaca di atas tinta"
/// (tema gelap). Token di sini sengaja datar dan semantik supaya layar baru
/// tidak menulis warna mentah.
abstract final class Glass {
  // Netral
  static const ink = Color(0xFF111522);
  static const ink2 = Color(0xFF4E5468);
  static const ink3 = Color(0xFF8B8FA0);
  static const paper = Color(0xFFF3EEE3);
  static const card = Color(0xFFFFFDF6);
  static const navy = Color(0xFF0B1733);

  // Aksen
  static const lime = Color(0xFFC9FF4A);
  static const mint = Color(0xFF6FEFBF);
  static const pink = Color(0xFFFF7AB8);
  static const yellow = Color(0xFFFFD84D);
  static const blue = Color(0xFF5B7CFF);
  static const green = Color(0xFF19A974);

  // Teks mode gelap
  static const fgDark = Color(0xFFEAF0FF);
  static const fgDark2 = Color(0xFFA6B2D0);
  static const fgDark3 = Color(0xFF7280A3);

  static const displayFamily = 'Bricolage Grotesque';
  static const bodyFamily = 'DM Sans';
}

/// Gaya visual yang bisa dipilih lewat preset tema. Semua tetap memakai
/// bahasa kaca ServerSaku; preset hanya mengubah aksen, radius, dan bloom.
enum GlassStyle { glass, ios, oneui, hyperos }

/// Token gaya tema yang disuntikkan lewat [ThemeData.extensions].
class GlassThemeExt extends ThemeExtension<GlassThemeExt> {
  const GlassThemeExt({
    this.style = GlassStyle.glass,
    required this.colors,
    this.radiusScale = 1,
    this.bloomOpacity = 1,
    this.blooms = defaultBlooms,
  });

  static const defaultBlooms = [
    Glass.lime,
    Glass.blue,
    Glass.pink,
    Glass.yellow,
    Glass.mint,
  ];

  final GlassStyle style;
  final GlassColors colors;
  final double radiusScale;
  final double bloomOpacity;
  final List<Color> blooms;

  static GlassThemeExt of(BuildContext context) {
    final ext = Theme.of(context).extension<GlassThemeExt>();
    if (ext != null) return ext;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GlassThemeExt(colors: dark ? GlassColors.dark : GlassColors.light);
  }

  @override
  GlassThemeExt copyWith({
    GlassStyle? style,
    GlassColors? colors,
    double? radiusScale,
    double? bloomOpacity,
    List<Color>? blooms,
  }) => GlassThemeExt(
    style: style ?? this.style,
    colors: colors ?? this.colors,
    radiusScale: radiusScale ?? this.radiusScale,
    bloomOpacity: bloomOpacity ?? this.bloomOpacity,
    blooms: blooms ?? this.blooms,
  );

  @override
  GlassThemeExt lerp(covariant ThemeExtension<GlassThemeExt>? other, double t) {
    if (other is! GlassThemeExt) return this;
    return t < 0.5 ? this : other;
  }
}

/// Kumpulan warna untuk satu mode. Ambil lewat [GlassColors.of].
class GlassColors {
  const GlassColors({
    required this.isDark,
    required this.bg,
    required this.fg,
    required this.fg2,
    required this.fg3,
    required this.glassTop,
    required this.glassBottom,
    required this.hairline,
    required this.edge,
    required this.track,
    required this.dot,
    required this.shadow,
    required this.panelShadow,
    required this.softShadow,
    this.accent = Glass.lime,
    this.onAccent = Glass.ink,
    this.accentAlt = Glass.blue,
    this.danger = Glass.pink,
  });

  final bool isDark;
  final Color bg;
  final Color fg;
  final Color fg2;
  final Color fg3;
  final Color glassTop;
  final Color glassBottom;
  final Color hairline;
  final Color edge;
  final Color track;
  final Color dot;
  final Color shadow;
  final List<BoxShadow> panelShadow;
  final List<BoxShadow> softShadow;
  final Color accent;
  final Color onAccent;
  final Color accentAlt;
  final Color danger;

  static const light = GlassColors(
    isDark: false,
    bg: Glass.paper,
    fg: Glass.ink,
    fg2: Glass.ink2,
    fg3: Glass.ink3,
    glassTop: Color(0xD1FFFDF6),
    glassBottom: Color(0x8AFFFDF6),
    hairline: Color(0xD9FFFFFF),
    edge: Color(0xE6FFFFFF),
    track: Color(0x1F111522),
    dot: Color(0x12111522),
    shadow: Color(0x40111522),
    // `.form`: box-shadow 0 22px 46px -26px rgba(17,21,34,.55)
    panelShadow: [
      BoxShadow(
        color: Color(0x8C111522),
        blurRadius: 46,
        spreadRadius: -26,
        offset: Offset(0, 22),
      ),
    ],
    // Kartu isi yang lebih kecil: bayangan lebih tipis supaya tidak menjadi
    // garis gelap di bawah kartu pendek.
    softShadow: [
      BoxShadow(
        color: Color(0x2E111522),
        blurRadius: 30,
        spreadRadius: -20,
        offset: Offset(0, 12),
      ),
    ],
  );

  static const dark = GlassColors(
    isDark: true,
    bg: Glass.navy,
    fg: Glass.fgDark,
    fg2: Glass.fgDark2,
    fg3: Glass.fgDark3,
    glassTop: Color(0x1CFFFFFF),
    glassBottom: Color(0x09FFFFFF),
    hairline: Color(0x29FFFFFF),
    edge: Color(0x33FFFFFF),
    track: Color(0x1FFFFFFF),
    dot: Color(0x0FFFFFFF),
    shadow: Color(0x99000000),
    // `.form`: box-shadow 0 26px 50px -28px rgba(0,0,0,.9)
    panelShadow: [
      BoxShadow(
        color: Color(0xE6000000),
        blurRadius: 50,
        spreadRadius: -28,
        offset: Offset(0, 26),
      ),
    ],
    softShadow: [
      BoxShadow(
        color: Color(0x66000000),
        blurRadius: 34,
        spreadRadius: -22,
        offset: Offset(0, 14),
      ),
    ],
  );

  static GlassColors of(BuildContext context) =>
      Theme.of(context).extension<GlassThemeExt>()?.colors ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);
}

/// Tipografi bersama: Bricolage Grotesque untuk display, DM Sans untuk teks.
abstract final class GlassText {
  /// Emoji tetap tampil walau teks memakai font merek.
  static const _fallback = ['Noto Color Emoji'];

  static TextStyle display(
    double size, {
    FontWeight weight = FontWeight.w800,
    Color? color,
    double letterSpacing = 0,
    double? height,
  }) => TextStyle(
    fontFamily: Glass.displayFamily,
    fontFamilyFallback: _fallback,
    fontSize: size,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    height: height,
    color: color,
  );

  static TextStyle body(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double letterSpacing = 0,
    double? height,
  }) => TextStyle(
    fontFamily: Glass.bodyFamily,
    fontFamilyFallback: _fallback,
    fontSize: size,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    height: height,
    color: color,
  );

  /// Label kecil berhuruf kapital dengan jarak lebar (eyebrow).
  static TextStyle eyebrow(
    Color color, {
    double size = 9.5,
    double spacing = 1.6,
  }) =>
      body(size, weight: FontWeight.w700, color: color, letterSpacing: spacing);
}

/// Ragam bloom latar: mock dashboard dan mock login memakai sebaran yang
/// sedikit berbeda, jadi tiap layar memilih yang paling dekat.
enum GlassBloom { dashboard, auth, splash }

/// Latar: warna dasar + bloom warna + dot grid. Semua statis dan di-cache.
class GlassBackground extends StatelessWidget {
  const GlassBackground({
    super.key,
    required this.child,
    this.blooms = GlassBloom.dashboard,
  });

  final Widget child;
  final GlassBloom blooms;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final spec = GlassThemeExt.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: c.bg),
        // Bloom digambar sampai keluar batas layar (center-nya bisa di luar
        // viewport), jadi clip wajib supaya tidak menimpa layar sebelah saat
        // dua tema dirender berdampingan.
        ClipRect(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _BloomPainter(
                c.isDark,
                blooms,
                palette: spec.blooms,
                opacityScale: spec.bloomOpacity,
              ),
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(painter: DotGridPainter(color: c.dot)),
        ),
        child,
      ],
    );
  }
}

class _Bloom {
  const _Bloom(this.x, this.y, this.rx, this.ry, this.color, this.opacity);

  final double x;
  final double y;
  final double rx;
  final double ry;
  final Color color;
  final double opacity;
}

const _lightBlooms = [
  _Bloom(0.12, 0.08, 0.34, 0.30, Glass.lime, 0.68),
  _Bloom(0.92, 0.12, 0.30, 0.26, Glass.blue, 0.42),
  _Bloom(0.88, 0.62, 0.32, 0.28, Glass.pink, 0.45),
  _Bloom(0.08, 0.78, 0.36, 0.30, Glass.yellow, 0.60),
  _Bloom(0.55, 0.98, 0.30, 0.26, Glass.mint, 0.45),
];

/// Tema gelap memakai `inset:-20%` + blur 30px di CSS, jadi bloom-nya lebih
/// lebar dan lembut; lihat [BloomPainter.inset].
const _darkBlooms = [
  _Bloom(0.10, 0.04, 0.36, 0.30, Glass.blue, 0.65),
  _Bloom(0.96, 0.16, 0.30, 0.26, Glass.mint, 0.40),
  _Bloom(0.88, 0.72, 0.34, 0.30, Glass.pink, 0.42),
  _Bloom(0.04, 0.84, 0.30, 0.26, Glass.lime, 0.30),
  _Bloom(0.52, 1.08, 0.26, 0.22, Glass.blue, 0.60),
];

/// Login/splash memakai bloom yang lebih kalem (lihat `login-a/b.html`).
const _authLightBlooms = [
  _Bloom(0.12, 0.04, 0.32, 0.26, Glass.lime, 0.62),
  _Bloom(0.94, 0.10, 0.30, 0.24, Glass.blue, 0.36),
  _Bloom(0.90, 0.58, 0.32, 0.26, Glass.pink, 0.38),
  _Bloom(0.04, 0.88, 0.34, 0.26, Glass.yellow, 0.55),
  _Bloom(0.50, 0.96, 0.26, 0.20, Glass.mint, 0.42),
];

/// Splash memakai bloom yang lebih terkumpul di tengah (mint di 50%/30%).
const _splashLightBlooms = [
  _Bloom(0.12, 0.10, 0.34, 0.30, Glass.lime, 0.70),
  _Bloom(0.92, 0.14, 0.30, 0.26, Glass.blue, 0.42),
  _Bloom(0.88, 0.66, 0.32, 0.28, Glass.pink, 0.42),
  _Bloom(0.06, 0.82, 0.34, 0.28, Glass.yellow, 0.62),
  _Bloom(0.50, 0.30, 0.24, 0.20, Glass.mint, 0.40),
];

const _splashDarkBlooms = [
  _Bloom(0.12, 0.10, 0.34, 0.30, Glass.blue, 0.70),
  _Bloom(0.92, 0.16, 0.30, 0.26, Glass.mint, 0.42),
  _Bloom(0.86, 0.68, 0.32, 0.28, Glass.pink, 0.40),
  _Bloom(0.06, 0.84, 0.30, 0.26, Glass.lime, 0.34),
  _Bloom(0.50, 0.34, 0.26, 0.22, Glass.blue, 0.55),
];

const _authDarkBlooms = [
  _Bloom(0.10, 0.04, 0.32, 0.26, Glass.blue, 0.62),
  _Bloom(0.94, 0.12, 0.30, 0.24, Glass.mint, 0.36),
  _Bloom(0.90, 0.62, 0.32, 0.26, Glass.pink, 0.36),
  _Bloom(0.04, 0.90, 0.30, 0.24, Glass.lime, 0.30),
  _Bloom(0.50, 0.96, 0.26, 0.20, Glass.blue, 0.50),
];

class _BloomPainter extends CustomPainter {
  const _BloomPainter(
    this.dark,
    this.variant, {
    this.palette = GlassThemeExt.defaultBlooms,
    this.opacityScale = 1,
  });

  final bool dark;
  final GlassBloom variant;
  final List<Color> palette;
  final double opacityScale;

  /// Area bloom yang diperluas keluar layar (CSS `inset:-20%`).
  double get _inset => 0.2;

  @override
  void paint(Canvas canvas, Size size) {
    final blooms = switch ((variant, dark)) {
      (GlassBloom.auth, true) => _authDarkBlooms,
      (GlassBloom.auth, false) => _authLightBlooms,
      (GlassBloom.splash, true) => _splashDarkBlooms,
      (GlassBloom.splash, false) => _splashLightBlooms,
      (GlassBloom.dashboard, true) => _darkBlooms,
      (GlassBloom.dashboard, false) => _lightBlooms,
    };
    final inset = _inset;
    final box = Size(
      size.width * (1 + inset * 2),
      size.height * (1 + inset * 2),
    );
    final origin = Offset(-size.width * inset, -size.height * inset);
    for (var i = 0; i < blooms.length; i++) {
      final b = blooms[i];
      final color = palette.isEmpty ? b.color : palette[i % palette.length];
      final center = origin + Offset(b.x * box.width, b.y * box.height);
      final opacity = (b.opacity * opacityScale).clamp(0.0, 1.0).toDouble();
      // `radial-gradient(34% 30% at …)` adalah elips: skala kanvas ke radii
      // lalu gambar lingkaran satuan. Stops 0→0.7 meniru `transparent 70%`.
      final paint = Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1,
          [color.withValues(alpha: opacity), color.withValues(alpha: 0)],
          const [0.0, 0.7],
        );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(b.rx * box.width, b.ry * box.height);
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BloomPainter old) =>
      old.dark != dark ||
      old.variant != variant ||
      old.palette != palette ||
      old.opacityScale != opacityScale;
}

/// Grid titik 17px seperti kertas catatan di situs referensi.
class DotGridPainter extends CustomPainter {
  const DotGridPainter({required this.color, this.step = 17, this.radius = 1});

  final Color color;
  final double step;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (double y = 0; y < size.height; y += step) {
      for (double x = 0; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant DotGridPainter old) =>
      old.color != color || old.step != step || old.radius != radius;
}

/// Panel kaca: isi semi-transparan, blur opsional, garis tepi tipis.
///
/// Blur itu mahal (`saveLayer`), jadi pakai [blur] hanya untuk 2–3 panel per
/// layar dan biarkan kartu kecil memakai [blur] = 0.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 22,
    this.blur = 0,
    this.tint,
    this.borderColor,
    this.borderWidth = 1,
    this.shadow = true,
    this.clip = false,
    this.gradient,
    this.shadows,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final Color? tint;
  final Color? borderColor;
  final double borderWidth;
  final bool shadow;
  final bool clip;
  final Gradient? gradient;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final spec = GlassThemeExt.of(context);
    final effectiveRadius = radius * spec.radiusScale;
    final shape = BorderRadius.circular(effectiveRadius);
    final tinted = tint != null;
    final grad =
        gradient ??
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: tinted
              ? [
                  tint!.withValues(alpha: c.isDark ? 0.26 : 0.34),
                  c.glassTop.withValues(alpha: c.isDark ? 0.06 : 0.30),
                ]
              : [c.glassTop, c.glassBottom],
        );

    Widget inner = DecoratedBox(
      decoration: BoxDecoration(
        gradient: grad,
        borderRadius: shape,
        border: Border.all(
          color: borderColor ?? c.hairline,
          width: borderWidth,
        ),
      ),
      child: Stack(
        children: [
          Padding(padding: padding, child: child),
          // Garis kilau 1px di tepi atas, seperti `inset 0 1px 0` di CSS.
          Positioned(
            top: 0,
            left: effectiveRadius * 0.45,
            right: effectiveRadius * 0.45,
            child: IgnorePointer(
              child: Container(
                height: 1,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      c.edge.withValues(alpha: 0),
                      c.edge,
                      c.edge.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (blur > 0) {
      inner = ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: inner,
        ),
      );
    } else if (clip) {
      inner = ClipRRect(borderRadius: shape, child: inner);
    }

    if (!shadow) return RepaintBoundary(child: inner);
    // Di CSS bayangan `box-shadow` luar tidak digambar di bawah border-box,
    // sedangkan Flutter menggambarnya di belakang kaca yang semi-transparan
    // (kaca jadi kelabu). Jadi bayangan digambar manual dan dipotong ke area
    // luar panel saja.
    return RepaintBoundary(
      child: CustomPaint(
        painter: _OutsideShadowPainter(
          shadows: shadows ?? c.panelShadow,
          radius: effectiveRadius,
        ),
        child: inner,
      ),
    );
  }
}

class _OutsideShadowPainter extends CustomPainter {
  const _OutsideShadowPainter({required this.shadows, required this.radius});

  final List<BoxShadow> shadows;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect(rect.inflate(120)),
      Path()..addRRect(rrect),
    );
    canvas.save();
    canvas.clipPath(outside);
    for (final s in shadows) {
      canvas.drawRRect(
        rrect.shift(s.offset).inflate(s.spreadRadius),
        s.toPaint(),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OutsideShadowPainter old) =>
      old.radius != radius || old.shadows != shadows;
}

/// Skor dengan stabilo di belakangnya.
class MarkedScore extends StatelessWidget {
  const MarkedScore({
    super.key,
    required this.text,
    required this.style,
    required this.mark,
    this.markHeight = 12,
    this.markBottom = 4,
  });

  final String text;
  final TextStyle style;
  final Color mark;
  final double markHeight;
  final double markBottom;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -2,
          right: -2,
          bottom: markBottom,
          height: markHeight,
          child: Transform.rotate(
            angle: -1 * math.pi / 180,
            child: ColoredBox(color: mark),
          ),
        ),
        Text(text, style: style),
      ],
    );
  }
}

/// Cincin progres (dipakai untuk skor layanan aktif).
class GaugeRing extends StatelessWidget {
  const GaugeRing({
    super.key,
    required this.value,
    required this.color,
    required this.track,
    this.size = 72,
    this.stroke = 7,
    this.center,
  });

  final double value;
  final Color color;
  final Color track;
  final double size;
  final double stroke;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _GaugePainter(
              value: value.clamp(0, 1).toDouble(),
              color: color,
              track: track,
              stroke: stroke,
            ),
          ),
          ?center,
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({
    required this.value,
    required this.color,
    required this.track,
    required this.stroke,
  });

  final double value;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (size.shortestSide - stroke) / 2;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(center, radius, base);
    if (value <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * value,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.stroke != stroke;
}

/// Batang progres tipis bergradasi.
class GlassBar extends StatelessWidget {
  const GlassBar({
    super.key,
    required this.value,
    required this.colors,
    this.height = 5,
    this.track,
  });

  final double value;
  final List<Color> colors;
  final double height;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Stack(
        children: [
          Container(height: height, color: track ?? c.track),
          FractionallySizedBox(
            widthFactor: (value / 100).clamp(0, 1).toDouble(),
            child: Container(
              height: height,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: colors),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol pil kecil bergaya stiker (border tinta + hard shadow).
class StickerButton extends StatelessWidget {
  const StickerButton({
    super.key,
    required this.label,
    required this.color,
    this.onTap,
    this.icon,
    this.fontSize = 10.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    this.radius = 11,
  });

  final String label;
  final Color color;
  final VoidCallback? onTap;
  final IconData? icon;
  final double fontSize;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: c.isDark ? Colors.transparent : Glass.ink,
          width: 1.5,
        ),
        boxShadow: c.isDark
            ? null
            : const [BoxShadow(color: Glass.ink, offset: Offset(2, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GlassText.body(
              fontSize,
              weight: FontWeight.w700,
              color: Glass.ink,
              letterSpacing: -0.1,
            ),
          ),
          if (icon != null) ...[
            const SizedBox(width: 4),
            Icon(icon, size: fontSize + 3, color: Glass.ink),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: content,
    );
  }
}
