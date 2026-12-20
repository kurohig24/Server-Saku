import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/core/glass.dart';

/// Merender kartu OG 1200×630 untuk situs ke /tmp/opencode/site-og/og.png.
///
/// Jalankan: flutter test test/preview/site_og_export_test.dart
/// Lalu salin ke site/assets/og.png.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  debugDisableShadows = false;

  setUpAll(_loadFonts);

  testWidgets('render og image', (tester) async {
    addTearDown(() => debugDisableShadows = true);
    tester.view.physicalSize = const Size(1200, 630);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('og'),
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: _OgCard(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('og')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/opencode/site-og')..createSync(recursive: true);
      File(
        '${dir.path}/og.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
      debugPrint('og: wrote og.png (${image.width}x${image.height})');
      image.dispose();
    });
  }, timeout: const Timeout(Duration(minutes: 2)));
}

class _OgCard extends StatelessWidget {
  const _OgCard();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 1200,
      height: 630,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Glass.paper)),
          // Bloom lembut seperti latar situs.
          Positioned(
            left: -160,
            top: -200,
            child: _bloom(const Color(0xB3C9FF4A), 640),
          ),
          Positioned(
            right: -180,
            bottom: -240,
            child: _bloom(const Color(0x59FF7AB8), 620),
          ),
          Positioned(
            right: 220,
            top: -160,
            child: _bloom(const Color(0x335B7CFF), 460),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(64, 52, 64, 52),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Glass.lime,
                                  Color(0xFF9BE63A),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Glass.ink,
                                width: 2.4,
                              ),
                            ),
                            child: const Icon(
                              Icons.terminal_rounded,
                              color: Glass.ink,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Text(
                            'ServerSaku',
                            style: GlassText.display(30, color: Glass.ink),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        'GRATIS · MIT · TANPA AKUN',
                        style: GlassText.eyebrow(
                          Glass.ink3,
                          size: 14,
                          spacing: 2.4,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Kelola VPS\ndari HP-mu.',
                        style: GlassText.display(
                          82,
                          color: Glass.ink,
                          height: 1.04,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'SSH, Docker, Nginx, file manager, dan\nPeta Arsitektur interaktif di Android.',
                        style: GlassText.body(
                          24,
                          color: Glass.ink2,
                          height: 1.45,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          _tag('Gratis & open source'),
                          const SizedBox(width: 10),
                          _tag('Data di perangkat'),
                          const SizedBox(width: 10),
                          _tag('Android 7.0+'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 48),
                _serverCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bloom(Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
      ),
    ),
  );

  Widget _tag(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xD1FFFDF6),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: const Color(0x26111522)),
    ),
    child: Text(
      text,
      style: GlassText.body(14, weight: FontWeight.w600, color: Glass.ink2),
    ),
  );

  Widget _serverCard() {
    return Transform.rotate(
      angle: -0.025,
      child: Container(
        width: 360,
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xE6FFFDF6), Color(0x8AFFFDF6)],
          ),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0x26111522)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x29111522),
              blurRadius: 60,
              offset: Offset(0, 30),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: Glass.green,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  'server-01',
                  style: GlassText.body(16, weight: FontWeight.w700),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x4D19A974),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'online',
                    style: GlassText.body(11, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _meter('CPU', 0.12, Glass.lime, '12%'),
            const SizedBox(height: 14),
            _meter('RAM', 0.38, const Color(0xFF9A8CF2), '38%'),
            const SizedBox(height: 14),
            _meter('Disk', 0.61, const Color(0xFFF08A3C), '61%'),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final h in const [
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
                        height: h,
                        decoration: BoxDecoration(
                          color: Glass.lime.withValues(alpha: 0.55),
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
    );
  }

  Widget _meter(String label, double value, Color color, String text) {
    return Row(
      children: [
        SizedBox(
          width: 40,
          child: Text(label, style: GlassText.body(12, color: Glass.ink2)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 7,
              backgroundColor: const Color(0x1A111522),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            text,
            textAlign: TextAlign.right,
            style: GlassText.body(12, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

Future<void> _loadFonts() async {
  const families = {
    'Bricolage Grotesque': [
      'assets/fonts/BricolageGrotesque-600.ttf',
      'assets/fonts/BricolageGrotesque-700.ttf',
      'assets/fonts/BricolageGrotesque-800.ttf',
    ],
    'DM Sans': [
      'assets/fonts/DMSans-400.ttf',
      'assets/fonts/DMSans-500.ttf',
      'assets/fonts/DMSans-600.ttf',
      'assets/fonts/DMSans-700.ttf',
    ],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(rootBundle.load(path));
    }
    await loader.load();
  }
  const root = '/home/kuro/snap/flutter/common/flutter';
  final file = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (!file.existsSync()) return;
  final bytes = await file.readAsBytes();
  final loader = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}
