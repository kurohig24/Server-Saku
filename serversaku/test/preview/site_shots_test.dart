import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:serversaku/core/app_dock.dart';
import 'package:serversaku/core/glass.dart';
import 'package:serversaku/core/l10n.dart';
import 'package:serversaku/core/theme.dart';
import 'package:serversaku/data/models.dart';
import 'package:serversaku/screens/architecture_map_screen.dart';
import 'package:serversaku/screens/dashboard_screen.dart';
import 'package:serversaku/screens/onboarding_screen.dart';
import 'package:serversaku/screens/ops_screen.dart';
import 'package:serversaku/screens/settings_screen.dart';
import 'package:serversaku/state/app_state.dart';

/// Screenshot mode terang untuk situs promosi (satu layar per file,
/// 390×844 @2x) ke /tmp/opencode/site-shots.
///
/// Jalankan: flutter test test/preview/site_shots_test.dart
/// Lalu salin hasilnya ke site/assets/shots.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  debugDisableShadows = false;

  setUpAll(_loadFonts);

  final pages = <String, Widget Function()>{
    'orientasi': () => const OnboardingScreen(),
    'peta': () => const ArchitectureMapScreen(demo: true),
    'dashboard': () => _DashboardShot(),
    'ops': () => const OpsScreen(),
    'setelan': () => const SettingsScreen(),
  };

  for (final entry in pages.entries) {
    testWidgets('shot ${entry.key}', (tester) async {
      addTearDown(() => debugDisableShadows = true);
      L10n.current = AppLanguage.id;
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      tester.view.padding = const FakeViewPadding(top: 92);
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final state = AppState()
        ..profile = const ServerProfile(
          name: 'KopiInLombok',
          host: '103.150.62.11',
          port: 22,
          username: 'root',
          password: '',
        )
        ..services = List.unmodifiable(defaultServices)
        ..webApps = List.unmodifiable(defaultWebApps);

      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('preview'),
          child: ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildTheme(Brightness.light),
              home: Theme(
                data: buildTheme(Brightness.light),
                child: Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      padding: const EdgeInsets.only(top: 46),
                    ),
                    child: entry.value(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('preview')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('/tmp/opencode/site-shots')
          ..createSync(recursive: true);
        File(
          '${dir.path}/${entry.key}.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        debugPrint('site shot: wrote ${entry.key}.png (${image.width})');
        image.dispose();
      });
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}

class _DashboardShot extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor: Glass.paper,
      body: GlassBackground(
        child: SafeArea(
          bottom: false,
          child: DashboardView(
            data: _fixture(),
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
    );
  }
}

DashboardData _fixture() {
  final services = defaultServices.take(3).toList();
  return DashboardData(
    name: 'Kuro',
    now: DateTime(2026, 12, 20, 9, 41),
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
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    final loader = FontLoader(entry.key)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}
