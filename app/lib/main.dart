import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/app_dock.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'screens/about_screen.dart';
import 'screens/ai_chat_screen.dart';
import 'screens/connect_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/file_browser_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/servers_screen.dart';
import 'screens/services_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/terminal_screen.dart';
import 'screens/web_apps_screen.dart';
import 'services/notification_service.dart';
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
          title: 'ServerSaku',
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
            '/terminal': (_) => const TerminalScreen(),
            '/servers': (_) => const ServersScreen(),
            '/notifications': (_) => const NotificationsScreen(),
            '/about': (_) => const AboutScreen(),
            '/settings': (_) => const SettingsScreen(),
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

class _SplashScreenState extends State<SplashScreen> {
  static const _minimumDisplay = Duration(milliseconds: 1900);
  late final DateTime _startedAt = DateTime.now();
  bool _navigated = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _navigate(AppState state) {
    if (_navigated || !mounted) return;
    _navigated = true;
    final target = state.isConnected ? '/home' : '/connect';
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
          const Positioned(
            bottom: 64,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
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
    context.watch<AppState>();
    // Saat keyboard muncul, dock disembunyikan supaya tidak tertutup IME.
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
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
    );
  }

  Future<void> _handleAction(DockAction action) async {
    final state = context.read<AppState>();
    switch (action) {
      case DockAction.terminal:
        await Navigator.of(context).pushNamed('/terminal');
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
