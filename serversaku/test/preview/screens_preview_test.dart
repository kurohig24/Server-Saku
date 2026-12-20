import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:serversaku/core/l10n.dart';
import 'package:serversaku/core/theme.dart';
import 'package:serversaku/data/models.dart';
import 'package:serversaku/screens/app_store_screen.dart';
import 'package:serversaku/screens/architecture_map_screen.dart';
import 'package:serversaku/screens/playbook_editor_screen.dart';
import 'package:serversaku/screens/push_alerts_screen.dart';
import 'package:serversaku/screens/settings/diagnostics_screen.dart';
import 'package:serversaku/screens/settings/notifications_settings_screen.dart';
import 'package:serversaku/screens/settings/pin_settings_screen.dart';
import 'package:serversaku/screens/settings/server_settings_screen.dart';
import 'package:serversaku/screens/settings/widget_settings_screen.dart';
import 'package:serversaku/screens/wp_create_screen.dart';
import 'package:serversaku/screens/doctor_screen.dart';
import 'package:serversaku/screens/hermes_settings_screen.dart';
import 'package:serversaku/screens/notifications_screen.dart';
import 'package:serversaku/screens/pin_lock_screen.dart';
import 'package:serversaku/screens/processes_screen.dart';
import 'package:serversaku/screens/ssl_auto_screen.dart';
import 'package:serversaku/screens/wp_toolkit_screen.dart';
import 'package:serversaku/screens/audit_log_screen.dart';
import 'package:serversaku/screens/backup_center_screen.dart';
import 'package:serversaku/screens/database_screen.dart';
import 'package:serversaku/screens/disk_rescue_screen.dart';
import 'package:serversaku/screens/docker_screen.dart';
import 'package:serversaku/screens/logs_screen.dart';
import 'package:serversaku/screens/nginx_sites_screen.dart';
import 'package:serversaku/screens/playbooks_screen.dart';
import 'package:serversaku/screens/security_screen.dart';
import 'package:serversaku/screens/ssl_monitor_screen.dart';
import 'package:serversaku/screens/cron_screen.dart';
import 'package:serversaku/screens/file_browser_screen.dart';
import 'package:serversaku/screens/ops_screen.dart';
import 'package:serversaku/screens/onboarding_screen.dart';
import 'package:serversaku/screens/services_screen.dart';
import 'package:serversaku/screens/about_screen.dart';
import 'package:serversaku/screens/monitoring_screen.dart';
import 'package:serversaku/screens/servers_screen.dart';
import 'package:serversaku/screens/settings_screen.dart';
import 'package:serversaku/screens/transfers_screen.dart';
import 'package:serversaku/screens/web_apps_screen.dart';
import 'package:serversaku/state/app_state.dart';

/// Pratinjau layar dalam (Layanan, Web, Ops, Cron) tanpa server.
///
/// Jalankan: flutter test test/preview/screens_preview_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  debugDisableShadows = false;

  setUpAll(_loadFonts);

  final pages = <String, Widget Function()>{
    'svc': () => const ServicesScreen(),
    'web': () => const WebAppsScreen(),
    'ops': () => const OpsScreen(),
    'cron': () => const CronScreen(),
    'files': () => const FileBrowserScreen(),
    'settings': () => const SettingsScreen(),
    'about': () => const AboutScreen(),
    'servers': () => const ServersScreen(),
    'monitoring': () => const MonitoringScreen(),
    'audit': () => const AuditLogScreen(),
    'playbooks': () => const PlaybooksScreen(),
    'database': () => const DatabaseScreen(),
    'security': () => const SecurityScreen(),
    'docker': () => const DockerScreen(),
    'backup': () => const BackupCenterScreen(),
    'nginx': () => const NginxSitesScreen(),
    'logs': () => const LogsScreen(),
    'ssl': () => const SslMonitorScreen(),
    'disk': () => const DiskRescueScreen(),
    'store': () => const AppStoreScreen(),
    'playbook_edit': () => const PlaybookEditorScreen(),
    'push': () => const PushAlertsScreen(),
    'diagnostics': () => const DiagnosticsScreen(),
    'notif_settings': () => const NotificationsSettingsScreen(),
    'pin_settings': () => const PinSettingsScreen(),
    'server_settings': () => const ServerSettingsScreen(),
    'widget_settings': () => const WidgetSettingsScreen(),
    'wp_create': () => const WpCreateScreen(),
    'notifications': () => const NotificationsScreen(),
    'hermes_settings': () => const HermesSettingsScreen(),
    'processes': () => const ProcessesScreen(),
    'ssl_auto': () => const SslAutoScreen(),
    'doctor': () => const DoctorScreen(),
    'pin_lock': () => const PinLockScreen(),
    'wp_toolkit': () => const WpToolkitScreen(),
    'transfers': () => const TransfersScreen(),
    'onboarding1': () => const OnboardingScreen(),
    'onboarding2': () => const OnboardingScreen(initialPage: 1),
    'onboarding3': () => const OnboardingScreen(initialPage: 2, replay: true),
    'demo_map': () => const ArchitectureMapScreen(demo: true),
  };

  for (final entry in pages.entries) {
    testWidgets('render ${entry.key} light + dark', (tester) async {
      addTearDown(() => debugDisableShadows = true);
      L10n.current = AppLanguage.id;
      tester.view.physicalSize = const Size(1560, 1688);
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
              home: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 390,
                    child: _Screen(
                      theme: buildTheme(Brightness.light),
                      child: entry.value(),
                    ),
                  ),
                  SizedBox(
                    width: 390,
                    child: _Screen(
                      theme: buildTheme(Brightness.dark),
                      child: entry.value(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('preview')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('/tmp/opencode/preview')
          ..createSync(recursive: true);
        File(
          '${dir.path}/${entry.key}_pair.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        debugPrint('preview: wrote ${entry.key}_pair.png (${image.width})');
        image.dispose();
      });
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}

class _Screen extends StatelessWidget {
  const _Screen({required this.theme, required this.child});

  final ThemeData theme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: theme,
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(padding: const EdgeInsets.only(top: 46)),
        child: child,
      ),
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
  final extras = {
    'MaterialIcons': [
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ],
    'Noto Color Emoji': ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf'],
    'monospace': [
      '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',
      '/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf',
    ],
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
