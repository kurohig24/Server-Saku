import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/glass.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../state/app_state.dart';
import 'architecture_map_screen.dart';

/// Orientasi singkat saat pertama kali aplikasi dibuka.
///
/// Muncul sekali (flag `onboarding_v1_done`), lalu bisa dibuka lagi dari
/// Setelan → Bantuan dalam mode [replay] yang tidak menulis flag apa pun.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    this.replay = false,
    this.initialPage = 0,
  });

  /// Mode ulang: tombol akhir menutup layar alih-alih membuka form koneksi.
  final bool replay;

  /// Halaman awal; dipakai pratinjau dan nanti untuk tautan ke bagian tertentu.
  final int initialPage;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _slideCount = 3;

  late int _page = widget.initialPage.clamp(0, _slideCount - 1);
  late final _controller = PageController(initialPage: _page);
  bool _finishing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPageChanged(int page) {
    if (_page != page) HapticFeedback.selectionClick();
    setState(() => _page = page);
  }

  void _next() {
    _controller.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    if (widget.replay) {
      Navigator.of(context).pop();
      return;
    }
    await context.read<AppState>().completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/connect');
  }

  void _openDemo() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const ArchitectureMapScreen(demo: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260);
    final last = _page == _slideCount - 1;
    final label = !last
        ? L10n.t('onboarding.next')
        : widget.replay
        ? L10n.t('onboarding.done')
        : L10n.t('onboarding.connect');

    return GlassScaffold(
      blooms: GlassBloom.auth,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
                  child: Row(
                    children: [
                      _Wordmark(colors: c),
                      const Spacer(),
                      if (widget.replay)
                        IconButton(
                          tooltip: L10n.t('common.close'),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                        )
                      else
                        TextButton(
                          onPressed: _finish,
                          child: Text(L10n.t('onboarding.skip')),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _controller,
                    onPageChanged: _onPageChanged,
                    children: [
                      _Slide(
                        active: _page == 0,
                        duration: duration,
                        illustration: const _ServerPeekCard(),
                        eyebrow: L10n.t('onboarding.eyebrow'),
                        title: L10n.t('onboarding.title1'),
                        body: L10n.t('onboarding.body1'),
                      ),
                      _Slide(
                        active: _page == 1,
                        duration: duration,
                        illustration: _FeatureGrid(
                          onDemo: _openDemo,
                          colors: c,
                        ),
                        eyebrow: L10n.t('onboarding.eyebrow'),
                        title: L10n.t('onboarding.title2'),
                        body: L10n.t('onboarding.body2'),
                      ),
                      _Slide(
                        active: _page == 2,
                        duration: duration,
                        illustration: _TrustList(colors: c),
                        eyebrow: L10n.t('onboarding.eyebrow'),
                        title: L10n.t('onboarding.title3'),
                        body: L10n.t('onboarding.body3'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _slideCount; i++)
                            AnimatedContainer(
                              duration: duration,
                              curve: Curves.easeOut,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: i == _page ? 22 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: i == _page ? c.accent : c.track,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: last ? _finish : _next,
                          icon: Icon(
                            last
                                ? (widget.replay
                                      ? Icons.check_rounded
                                      : Icons.login_rounded)
                                : Icons.arrow_forward_rounded,
                          ),
                          label: AnimatedSwitcher(
                            duration: duration,
                            child: Text(
                              label,
                              key: ValueKey(label),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (last && !widget.replay) ...[
                        const SizedBox(height: 8),
                        Text(
                          L10n.t('onboarding.replayHint'),
                          textAlign: TextAlign.center,
                          style: GlassText.body(11, color: c.fg3, height: 1.5),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.colors});

  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            gradient: Palette.brandGradient,
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(Icons.terminal_rounded, size: 15, color: Glass.ink),
        ),
        const SizedBox(width: 9),
        Text('ServerSaku', style: GlassText.display(15, color: colors.fg)),
      ],
    );
  }
}

/// Satu halaman orientasi: ilustrasi, judul, dan penjelasan pendek.
class _Slide extends StatelessWidget {
  const _Slide({
    required this.active,
    required this.duration,
    required this.illustration,
    required this.eyebrow,
    required this.title,
    required this.body,
  });

  final bool active;
  final Duration duration;
  final Widget illustration;
  final String eyebrow;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 32),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedScale(
                scale: active ? 1 : 0.94,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: active ? 1 : 0.55,
                  duration: duration,
                  child: illustration,
                ),
              ),
              const SizedBox(height: 34),
              Text(
                eyebrow.toUpperCase(),
                style: GlassText.eyebrow(c.fg3, size: 10, spacing: 1.8),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: GlassText.display(30, color: c.fg, height: 1.12),
              ),
              const SizedBox(height: 12),
              Text(body, style: GlassText.body(14, color: c.fg2, height: 1.6)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ilustrasi slide 1: sekilas kartu status server.
class _ServerPeekCard extends StatelessWidget {
  const _ServerPeekCard();

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Transform.rotate(
          angle: -0.02,
          child: GlassPanel(
            blur: 24,
            radius: 26,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: Glass.green,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Glass.green.withValues(alpha: 0.5),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'server-01',
                      style: GlassText.body(13, weight: FontWeight.w700),
                    ),
                    const Spacer(),
                    _Pill(label: 'online', color: Glass.green, colors: c),
                  ],
                ),
                const SizedBox(height: 16),
                _Meter(
                  label: 'CPU',
                  value: '12%',
                  fraction: 0.12,
                  color: c.accent,
                  colors: c,
                ),
                const SizedBox(height: 12),
                _Meter(
                  label: 'RAM',
                  value: '38%',
                  fraction: 0.38,
                  color: Palette.lavender,
                  colors: c,
                ),
                const SizedBox(height: 12),
                _Meter(
                  label: 'Disk',
                  value: '61%',
                  fraction: 0.61,
                  color: Palette.tangerine,
                  colors: c,
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final height in const [
                      10.0,
                      16.0,
                      12.0,
                      22.0,
                      18.0,
                      26.0,
                      20.0,
                      30.0,
                      24.0,
                      34.0,
                      28.0,
                      38.0,
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Container(
                            height: height,
                            decoration: BoxDecoration(
                              color: c.accent.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: -14,
          right: 8,
          child: GlassPanel(
            blur: 18,
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.public_rounded, size: 14, color: Glass.blue),
                const SizedBox(width: 6),
                Text(
                  '3 situs aktif',
                  style: GlassText.body(11, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: -12,
          left: 16,
          child: GlassPanel(
            blur: 18,
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_rounded, size: 14, color: Glass.mint),
                const SizedBox(width: 6),
                Text(
                  'SSH via Keystore',
                  style: GlassText.body(11, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color, required this.colors});

  final String label;
  final Color color;
  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: GlassText.body(10, weight: FontWeight.w700, color: colors.fg),
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({
    required this.label,
    required this.value,
    required this.fraction,
    required this.color,
    required this.colors,
  });

  final String label;
  final String value;
  final double fraction;
  final Color color;
  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 34,
          child: Text(label, style: GlassText.body(10.5, color: colors.fg2)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 6,
              backgroundColor: colors.track,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
        SizedBox(
          width: 38,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GlassText.body(10.5, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Ilustrasi slide 2: grid fitur utama + jalan menuju contoh peta.
class _FeatureGrid extends StatelessWidget {
  const _FeatureGrid({required this.onDemo, required this.colors});

  final VoidCallback onDemo;
  final GlassColors colors;

  static const _features = <(IconData, String, String, Color)>[
    (
      Icons.insights_rounded,
      'Dashboard',
      'Metrik & grafik langsung',
      Glass.blue,
    ),
    (Icons.build_rounded, 'Ops', 'Docker, log, backup', Palette.tangerine),
    (
      Icons.account_tree_rounded,
      'Peta Arsitektur',
      'Lihat alur server',
      Palette.lavender,
    ),
    (Icons.auto_awesome_rounded, 'AI Copilot', 'Tanya & jalankan', Glass.mint),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var row = 0; row < 2; row++) ...[
          if (row > 0) const SizedBox(height: 10),
          Row(
            children: [
              for (var col = 0; col < 2; col++) ...[
                if (col > 0) const SizedBox(width: 10),
                Expanded(
                  child: _FeatureTile(
                    feature: _features[row * 2 + col],
                    colors: colors,
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onDemo,
            icon: const Icon(Icons.map_rounded, size: 18),
            label: Text(L10n.t('onboarding.demoMap')),
          ),
        ),
      ],
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.feature, required this.colors});

  final (IconData, String, String, Color) feature;
  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    final (icon, title, subtitle, color) = feature;
    return SoftCard(
      padding: const EdgeInsets.all(12),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GlassText.body(12.5, weight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GlassText.body(10, color: colors.fg2, height: 1.35),
          ),
        ],
      ),
    );
  }
}

/// Ilustrasi slide 3: tiga janji singkat (aman, lokal, gratis).
class _TrustList extends StatelessWidget {
  const _TrustList({required this.colors});

  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String, Color)>[
      (
        Icons.shield_rounded,
        L10n.t('onboarding.trust1'),
        L10n.t('onboarding.trust1Sub'),
        Glass.mint,
      ),
      (
        Icons.phone_android_rounded,
        L10n.t('onboarding.trust2'),
        L10n.t('onboarding.trust2Sub'),
        Glass.blue,
      ),
      (
        Icons.favorite_rounded,
        L10n.t('onboarding.trust3'),
        L10n.t('onboarding.trust3Sub'),
        Glass.pink,
      ),
    ];
    return GlassPanel(
      blur: 24,
      radius: 26,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 22),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: items[i].$4.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(items[i].$1, color: items[i].$4, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i].$2,
                        style: GlassText.body(13, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        items[i].$3,
                        style: GlassText.body(
                          11,
                          color: colors.fg2,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
