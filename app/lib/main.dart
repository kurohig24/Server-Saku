import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/app_dock.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'screens/about_screen.dart';
import 'screens/ai_chat_screen.dart';
import 'screens/audit_log_screen.dart';
import 'screens/connect_screen.dart';
import 'screens/doctor_screen.dart';
import 'screens/monitoring_screen.dart';
import 'screens/security_screen.dart';
import 'screens/ssl_monitor_screen.dart';
import 'screens/transfers_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/file_browser_screen.dart';
import 'screens/docker_screen.dart';
import 'screens/logs_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/ops_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'screens/processes_screen.dart';
import 'screens/servers_screen.dart';
import 'screens/services_screen.dart';
import 'screens/settings/diagnostics_screen.dart';
import 'screens/settings/notifications_settings_screen.dart';
import 'screens/settings/pin_settings_screen.dart';
import 'screens/settings/widget_settings_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/terminal_screen.dart';
import 'screens/web_apps_screen.dart';
import 'services/audit_service.dart';
import 'services/notification_service.dart';
import 'services/pin_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await NotificationService.init();

  /// Kalau ada error build, tampilkan di layar supaya tidak cuma putih.
  /// Berguna untuk diagnosa di perangkat tanpa adb/logcat.
  ErrorWidget.builder = (details) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Palette.cream,
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: SelectableText(
            'Aplikasi error:\n\n${details.exception}\n\n${details.stack ?? ''}',
            style: const TextStyle(
              color: Palette.rose,
              fontFamily: 'monospace',
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  };

  runApp(const ServerSakuApp());
}

class ServerSakuApp extends StatelessWidget {
  const ServerSakuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState()..bootstrap(),
      child: const AppView(),
    );
  }
}

/// MaterialApp dibuat sekali dengan konfigurasi tetap. Mengganti `home` ke
/// `routes` setelah loading bisa membuat Navigator memegang route lama dan
/// menyebabkan layar putih (null check pada `widget.home`).
class AppView extends StatelessWidget {
  const AppView({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    Widget app() => MaterialApp(
          title: 'Server Saku',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(
            Brightness.light,
            seedColor: state.dynamicColor && state.accentColor != null
                ? Color(state.accentColor!)
                : null,
          ),
          darkTheme: buildTheme(
            Brightness.dark,
            seedColor: state.dynamicColor && state.accentColor != null
                ? Color(state.accentColor!)
                : null,
          ),
          themeMode: state.dark ? ThemeMode.dark : ThemeMode.light,
          locale: L10n.locale,
          supportedLocales: L10n.supportedLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          initialRoute: '/',
          routes: {
            '/': (_) => const SplashScreen(),
            '/connect': (_) => const ConnectScreen(),
            '/home': (_) => const MainShell(),
            '/ai': (_) => const MainShell(initialIndex: 4),
            '/files': (_) => const MainShell(initialIndex: 3),
            '/services': (_) => const MainShell(initialIndex: 1),
            '/terminal': (_) => const TerminalScreen(),
            '/ops': (_) => const OpsScreen(),
            '/ops/logs': (_) => const LogsScreen(),
            '/ops/docker': (_) => const DockerScreen(),
            '/ops/processes': (_) => const ProcessesScreen(),
            '/ops/doctor': (_) => const DoctorScreen(),
            '/ops/ssl': (_) => const SslMonitorScreen(),
            '/ops/security': (_) => const SecurityScreen(),
            '/audit': (_) => const AuditLogScreen(),
            '/transfers': (_) => const TransfersScreen(),
            '/settings/monitoring': (_) => const MonitoringScreen(),
            '/servers': (_) => const ServersScreen(),
            '/notifications': (_) => const NotificationsScreen(),
            '/about': (_) => const AboutScreen(),
            '/settings': (_) => const SettingsScreen(),
            '/settings/notifications': (_) =>
                const NotificationsSettingsScreen(),
            '/settings/widget': (_) => const WidgetSettingsScreen(),
            '/settings/pin': (_) => const PinSettingsScreen(),
            '/settings/diagnostics': (_) => const DiagnosticsScreen(),
            '/pin': (_) => const PinLockScreen(),
          },
        );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness:
            state.dark ? Brightness.light : Brightness.dark,
        systemNavigationBarIconBrightness:
            state.dark ? Brightness.light : Brightness.dark,
      ),
      child: app(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const _minimumDisplay = Duration(milliseconds: 1900);
  late final DateTime _startedAt = DateTime.now();
  late final AnimationController _run = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat();
  late final AnimationController _progress = AnimationController(
      vsync: this, duration: _minimumDisplay);
  bool _navigated = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _progress.forward();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _run.dispose();
    _progress.dispose();
    super.dispose();
  }

  Future<void> _navigate(AppState state) async {
    if (_navigated || !mounted) return;
    _navigated = true;
    final locked = await PinService.instance.hasPin();
    final target = locked
        ? '/pin'
        : (state.isConnected ? (state.pendingRoute ?? '/home') : '/connect');
    state.pendingRoute = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pushReplacementNamed(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final elapsed = DateTime.now().difference(_startedAt);
    if (state.ready && elapsed >= _minimumDisplay) {
      _navigate(state);
    } else if (state.ready && _timer == null) {
      final wait = _minimumDisplay - elapsed;
      _timer = Timer(wait, () => _navigate(state));
    }

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/splash.png',
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
          // Progress bar di bagian paling bawah + kucing yang berlari.
          Positioned(
            left: 0,
            right: 0,
            bottom: 42,
            child: AnimatedBuilder(
              animation: Listenable.merge([_run, _progress]),
              builder: (context, _) {
                final phase = _run.value;
                final travel = phase < 0.5 ? phase * 2 : (1 - phase) * 2;
                final bounce = math.sin(phase * 4 * math.pi).abs() * 6;
                const catSize = 78.0;
                final width = MediaQuery.sizeOf(context).width;
                final catLeft = 16 + travel * (width - catSize - 32);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Tinggi kotak harus lebih besar dari ukuran kucing supaya
                    // telinga dan badan maskot tidak terpotong.
                    SizedBox(
                      height: catSize + 12,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: catLeft,
                            bottom: 4,
                            child: Transform.translate(
                              offset: Offset(0, -bounce),
                              child: Transform.rotate(
                                angle: (phase - 0.5) * 0.1,
                                child: Image.asset(
                                  'assets/icon/cat.png',
                                  width: catSize,
                                  height: catSize,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Palette.neoBorder,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: _progress.value,
                            minHeight: 11,
                            backgroundColor: Palette.creamDeep,
                            color: Palette.tangerine,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, 4);
  }
  bool _updateShown = false;
  static const _pages = [
    DashboardScreen(),
    ServicesScreen(),
    WebAppsScreen(),
    FileBrowserScreen(),
    AiChatScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    // Dengar perubahan state supaya label dock ikut berubah saat bahasa
    // diganti dari halaman Setelan.
    final state = context.watch<AppState>();
    final release = state.latestRelease;
    if (state.updateAvailable && release != null && !_updateShown) {
      _updateShown = true;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _showUpdateDialog(context, release.url));
    }
    // Saat keyboard muncul, dock disembunyikan supaya tidak tertutup IME.
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      // Klik back dua kali untuk keluar aplikasi, sekali lagi tampil notif.
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: Scaffold(
        // Edge-to-edge: konten tidak boleh tertutup status bar / notch.
        body: SafeArea(
          top: true,
          bottom: false,
          child: IndexedStack(index: _index, children: _pages),
        ),
        bottomNavigationBar: keyboardVisible
            ? null
            : AppDock(
                index: _index,
                onDestination: (index) => setState(() => _index = index),
                onAction: _handleAction,
                onSettings: () => Navigator.of(context).pushNamed('/settings'),
              ),
      ),
    );
  }

  DateTime? _lastBackAt;

  void _handleSystemBack() {
    final now = DateTime.now();
    final last = _lastBackAt;
    _lastBackAt = now;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      // Kedua kali dalam 2 detik: keluar aplikasi.
      SystemNavigator.pop();
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(L10n.t('app.exitHint')),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }


  void _showUpdateDialog(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(L10n.t('update.title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(L10n.t('update.body')),
            const SizedBox(height: 8),
            SelectableText(
              url,
              style: const TextStyle(fontSize: 11, color: Palette.inkSoft),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(L10n.t('update.later'))),
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(L10n.t('common.copied'))),
              );
            },
            child: Text(L10n.t('common.copy')),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(
                Uri.parse(url),
                mode: LaunchMode.externalApplication,
              );
            },
            child: Text(L10n.t('update.open')),
          ),
        ],
      ),
    );
  }

  Future<void> _handleAction(DockAction action) async {
    final state = context.read<AppState>();
    switch (action) {
      case DockAction.terminal:
        await Navigator.of(context).pushNamed('/terminal');
        return;
      case DockAction.tools:
        await Navigator.of(context).pushNamed('/ops');
        return;
      case DockAction.backup:
        final ok = await _confirm(
          L10n.t('dash.backupTitle'),
          L10n.t('dash.backupBody'),
        );
        if (ok != true || !mounted) return;
        try {
          final output = await state.ssh.run(
            'bash /root/scripts/backup-db.sh 2>&1',
          );
          AuditService.instance.log(
            'Jalankan backup database',
            'bash /root/scripts/backup-db.sh',
            server: state.serverKey,
            risk: 'warn',
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(output.isEmpty
                  ? 'Backup selesai.'
                  : output.substring(0, output.length.clamp(0, 200))),
            ),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Gagal: $e')));
        }
        return;
      case DockAction.restart:
        final ok = await _confirm(
          L10n.t('dash.restartTitle'),
          L10n.t('dash.restartBody'),
          destructive: true,
        );
        if (ok != true || !mounted) return;
        try {
          await state.ssh.run('reboot');
        } catch (_) {
          // Server memutus koneksi lebih cepat sebelum perintah selesai.
        }
        AuditService.instance.log(
          'Reboot server',
          'Perintah reboot dikirim ke server.',
          server: state.serverKey,
          risk: 'danger',
        );
        if (!mounted) return;
        state.disconnect();
        Navigator.of(context).pushReplacementNamed('/connect');
        return;
    }
  }

  Future<bool?> _confirm(String title, String body,
      {bool destructive = false}) async {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(L10n.t('common.cancel'))),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: Palette.rose)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(destructive
                ? L10n.t('dash.restartConfirm')
                : L10n.t('common.run')),
          ),
        ],
      ),
    );
  }
}
