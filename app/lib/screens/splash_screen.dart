import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/glass.dart';
import '../core/l10n.dart';
import '../core/widgets.dart';

/// Tampilan splash yang bisa dirender tanpa state aplikasi (pratinjau/golden).
class SplashView extends StatelessWidget {
  const SplashView({super.key, required this.progress, required this.version});

  final Animation<double> progress;
  final String version;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return GlassScaffold(
      blooms: GlassBloom.splash,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 52),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RepaintBoundary(child: _SplashDisc(colors: c)),
                        const SizedBox(height: 18),
                        // Jarak optis disc→wordmark di mock sedikit lebih
                        // lega; geser teksnya saja agar cakram tetap di
                        // posisi yang sama.
                        Transform.translate(
                          offset: const Offset(0, 5.5),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _Wordmark(colors: c),
                              const SizedBox(height: 13),
                              Text(
                                L10n.t('splash.tagline'),
                                textAlign: TextAlign.center,
                                style: GlassText.body(
                                  9.5,
                                  weight: FontWeight.w700,
                                  color: c.isDark ? c.fg3 : Glass.ink2,
                                  letterSpacing: 2.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 38),
                child: AnimatedBuilder(
                  animation: progress,
                  builder: (context, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SplashBar(value: progress.value, colors: c),
                      const SizedBox(height: 8),
                      Text(
                        L10n.t('splash.preparing'),
                        style: GlassText.body(
                          11.5,
                          weight: FontWeight.w600,
                          color: c.fg2,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        version.isEmpty
                            ? 'LOCAL-FIRST SSH'
                            : 'v$version · LOCAL-FIRST SSH',
                        style: GlassText.body(
                          9,
                          weight: FontWeight.w700,
                          color: c.fg3,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cakram kaca 304px dengan cincin putus-putus dan maskot Kuro di tengah.
class _SplashDisc extends StatelessWidget {
  const _SplashDisc({required this.colors});

  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    final dark = colors.isDark;
    final disc = Container(
      width: 304,
      height: 304,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.2, -0.4),
          radius: 0.9,
          colors: dark
              ? [const Color(0x2E5B7CFF), const Color(0x14111833)]
              : [
                  Colors.white.withValues(alpha: 0.66),
                  Colors.white.withValues(alpha: 0.18),
                  Colors.white.withValues(alpha: 0.05),
                ],
          stops: dark ? const [0, 1] : const [0, 0.62, 1],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? 0.12 : 0.80),
        ),
        boxShadow: [
          // 0 30px 60px -30px rgba(17,21,34,.5) / 0 30px 70px -30px #000
          BoxShadow(
            color: dark ? const Color(0xE6000000) : const Color(0x80111522),
            blurRadius: dark ? 70 : 60,
            spreadRadius: -30,
            offset: const Offset(0, 30),
          ),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: const SizedBox.expand(),
        ),
      ),
    );

    return SizedBox(
      width: 336,
      height: 336,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _DashedRingPainter(
                color: dark
                    ? Colors.white.withValues(alpha: 0.10)
                    : Glass.ink.withValues(alpha: 0.12),
              ),
            ),
          ),
          if (!dark)
            Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Glass.lime.withValues(alpha: 0.55),
                    Glass.lime.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.68],
                ),
              ),
            ),
          disc,
          // Bayangan maskot: siluet PNG yang diburamkan, pengganti
          // `filter: drop-shadow(...)` di CSS.
          Positioned(
            top: (336 - 250) / 2 + 18,
            child: Opacity(
              opacity: dark ? 0.55 : 0.28,
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 11, sigmaY: 11),
                child: ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Colors.black,
                    BlendMode.srcIn,
                  ),
                  child: Image.asset(
                    'assets/icon/cat.png',
                    width: 250,
                    cacheWidth: 500,
                  ),
                ),
              ),
            ),
          ),
          Image.asset('assets/icon/cat.png', width: 250, cacheWidth: 500),
        ],
      ),
    );
  }
}

/// "ServerSaku" dengan "Saku" distabilo lime (terang) atau lime menyala (gelap).
class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.colors});

  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    final style = GlassText.display(
      36,
      color: colors.fg,
      letterSpacing: -1.6,
      height: 1,
    );
    final saku = Text(
      'Saku',
      style: style.copyWith(color: colors.isDark ? Glass.lime : Glass.ink),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Server', style: style),
        if (colors.isDark)
          saku
        else
          Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -3,
                right: -3,
                bottom: 2,
                height: 15,
                child: Transform.rotate(
                  angle: -1 * math.pi / 180,
                  child: const ColoredBox(color: Glass.lime),
                ),
              ),
              saku,
            ],
          ),
      ],
    );
  }
}

class _SplashBar extends StatelessWidget {
  const _SplashBar({required this.value, required this.colors});

  final double value;
  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 12,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: colors.isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.50),
        border: Border.all(
          color: Colors.white.withValues(alpha: colors.isDark ? 0.18 : 0.80),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: value.clamp(0, 1).toDouble(),
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Glass.yellow, Glass.lime]),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRingPainter extends CustomPainter {
  const _DashedRingPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;
    final rect = (Offset.zero & size).deflate(1);
    const count = 84;
    const sweep = 2 * math.pi / count;
    for (var i = 0; i < count; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRingPainter old) => old.color != color;
}
