import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/core/app_dock.dart';
import 'package:serversaku/core/glass.dart';
import 'package:serversaku/core/l10n.dart';
import 'package:serversaku/data/models.dart';
import 'package:serversaku/screens/dashboard_screen.dart';

/// Pratinjau layar tanpa SSH: merender DashboardView dengan data contoh lalu
/// menyimpan PNG 390×844 @2x ke /tmp/opencode/preview.
///
/// Jalankan: flutter test test/preview/dashboard_preview_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Uji pratinjau butuh bayangan kaca yang sebenarnya (test default-nya mati).
  debugDisableShadows = false;

  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('render dashboard light + dark', (tester) async {
    addTearDown(() => debugDisableShadows = true);
    L10n.current = AppLanguage.id;
    // Dua ponsel 390×844 berdampingan → 780×844 logis, 1560×1688 fisik.
    tester.view.physicalSize = const Size(1560, 1688);
    tester.view.devicePixelRatio = 2;
    // Status bar 46pt seperti artboard HTML (92px fisik).
    tester.view.padding = const FakeViewPadding(top: 92);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('preview'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _theme(Brightness.light),
          home: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: const [
              SizedBox(width: 390, child: _Preview(dark: false)),
              SizedBox(width: 390, child: _Preview(dark: true)),
            ],
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      for (final dark in [false, true]) {
        await precacheImage(
          const AssetImage('assets/icon/cat_foreground.png'),
          tester.element(find.byType(DashboardView).at(dark ? 1 : 0)),
        );
      }
    });
    await tester.pump(const Duration(milliseconds: 60));

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('preview')),
    );
    // toImage memakai async nyata; tanpa runAsync test menggantung saat selesai.
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/opencode/preview')
        ..createSync(recursive: true);
      File(
        '${dir.path}/dash_pair.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
      debugPrint(
        'preview: wrote dash_pair.png (${image.width}x${image.height})',
      );
      image.dispose();
    });
  }, timeout: const Timeout(Duration(minutes: 3)));
}

class _Preview extends StatelessWidget {
  const _Preview({super.key, required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _theme(dark ? Brightness.dark : Brightness.light),
      child: Scaffold(
        extendBody: true,
        backgroundColor: dark ? Glass.navy : Glass.paper,
        body: GlassBackground(
          child: SafeArea(
            bottom: false,
            child: DashboardView(
              data: _fixture(dark),
              onRefresh: () async {},
              onTerminal: () {},
              onReboot: () {},
              onBackup: () {},
              onLogs: () {},
              onServices: () {},
              onServers: () {},
              onRestartService: (_) {},
              onToggleTheme: () {},
            ),
          ),
        ),
        bottomNavigationBar: AppDock(
          index: 0,
          onDestination: (_) {},
          onSettings: () {},
        ),
      ),
    );
  }
}

DashboardData _fixture(bool dark) {
  final services = defaultServices.take(3).toList();
  return DashboardData(
    name: 'Kuro',
    now: DateTime(2026, 12, 16, 9, 41),
    host: 'kopiinlombok-vps',
    ip: '103.150.62.11',
    connected: true,
    loading: false,
    metrics: const ServerMetrics(
      hostname: 'kopiinlombok-vps',
      os: 'Linux 6.8.0-45-generic x86_64',
      uptime: 'up 41 days, 3 hours',
      ip: '103.150.62.11',
      cpuPercent: 38,
      memTotalMb: 8192,
      memUsedMb: 5079,
      diskPercent: 71,
      diskSummary: '/dev/vda1 96G 68G 24G 71% /',
      load: '0.42, 0.38, 0.31',
    ),
    probeMs: 18,
    statuses: {
      services[0].unit: 'active',
      services[1].unit: 'active',
      services[2].unit: 'inactive',
    },
    services: services,
    english: false,
  );
}

ThemeData _theme(Brightness brightness) => ThemeData(
  useMaterial3: true,
  brightness: brightness,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Glass.lime,
    brightness: brightness,
  ),
  scaffoldBackgroundColor: brightness == Brightness.dark
      ? Glass.navy
      : Glass.paper,
  fontFamily: Glass.bodyFamily,
);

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
  final extras = {
    'MaterialIcons': [
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ],
    'Noto Color Emoji': ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf'],
  };
  for (final entry in extras.entries) {
    final file = File(entry.value.first);
    if (!file.existsSync()) {
      debugPrint('preview: missing font ${file.path}');
      continue;
    }
    final bytes = await file.readAsBytes();
    final loader = FontLoader(entry.key)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}
