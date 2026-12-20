import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/app_dock.dart';
import 'core/glass.dart';
import 'core/tab_scope.dart';
import 'core/l10n.dart';
import 'core/responsive.dart';
import 'core/theme.dart';
import 'data/models.dart';
import 'services/app_version.dart';
import 'screens/agent_skills_screen.dart';
import 'screens/agent_supervision_screen.dart';
import 'screens/agent_tasks_screen.dart';
import 'screens/ai_ops_screen.dart';
import 'screens/ai_usage_screen.dart';
import 'screens/mcp_client_screen.dart';
import 'screens/mcp_manager_screen.dart';
import 'screens/about_screen.dart';
import 'screens/app_deploy_screen.dart';
import 'screens/alert_actions.dart';
import 'screens/ai_agent_sheet.dart';
import 'screens/ai_chat_screen.dart';
import 'screens/audit_log_screen.dart';
import 'screens/backup_center_screen.dart';
import 'screens/connect_screen.dart';
import 'screens/disk_rescue_screen.dart';
import 'screens/doctor_screen.dart';
import 'screens/domain_dns_screen.dart';
import 'screens/hermes_chat_screen.dart';
import 'screens/monitoring_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/security_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/ssl_auto_screen.dart';
import 'screens/ssl_monitor_screen.dart';
import 'screens/transfers_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/file_browser_screen.dart';
import 'screens/docker_screen.dart';
import 'screens/logs_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/ops_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'screens/playbooks_screen.dart';
import 'screens/processes_screen.dart';
import 'screens/renewal_reminders_screen.dart';
import 'screens/push_alerts_screen.dart';
import 'screens/servers_screen.dart';
import 'screens/services_screen.dart';
import 'screens/settings/diagnostics_screen.dart';
import 'screens/settings/notifications_settings_screen.dart';
import 'screens/settings/pin_settings_screen.dart';
import 'screens/settings/widget_settings_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/terminal_screen.dart';
import 'screens/web_apps_screen.dart';
import 'services/notification_service.dart';
import 'services/pin_service.dart';
import 'state/app_state.dart';

/// Konfigurasi tema yang memicu rebuild MaterialApp.
typedef _AppThemeConfig = ({
  bool dark,
  String themeId,
  String language,
  int? customAccent,
  bool dynamicColor,
  int? accentColor,
});

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Jangan tahan frame pertama dengan inisialisasi plugin. Keduanya cukup
  // dikirim tanpa ditunggu; inisialisasi notifikasi berjalan setelah UI tampil.
  unawaited(
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
    ).catchError((_) {}),
  );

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
class AppView extends StatefulWidget {
  const AppView({super.key});

  @override
  State<AppView> createState() => _AppViewState();
}

class _AppViewState extends State<AppView> {
  NotificationActionIntent? _deferredIntent;

  @override
  void initState() {
    super.initState();
    NotificationService.actionTick.addListener(_onNotificationAction);
    // Inisialisasi notifikasi setelah frame pertama; kalau aplikasi dibuka
    // dari notifikasi, aksinya diambil setelah plugin siap.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await NotificationService.init().timeout(
        const Duration(seconds: 2),
        onTimeout: () {},
      );
      if (!mounted) return;
      _onNotificationAction();
    });
    // Minta izin notifikasi setelah UI tampil supaya tidak menahan splash.
    Future<void>.delayed(
      const Duration(milliseconds: 1800),
      NotificationService.requestPermission,
    );
    // Penanganan intent tunda (butuh koneksi) memakai listener agar tidak
    // perlu rebuild MaterialApp setiap kali koneksi berubah.
    context.read<AppState>().addListener(_onAppStateChanged);
  }

  @override
  void dispose() {
    NotificationService.actionTick.removeListener(_onNotificationAction);
    context.read<AppState>().removeListener(_onAppStateChanged);
    super.dispose();
  }

  void _onAppStateChanged() {
    final intent = _deferredIntent;
    if (intent == null) return;
    final state = context.read<AppState>();
    if (!state.isConnected) return;
    _deferredIntent = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navContext = NotificationService.navigatorKey.currentContext;
      if (navContext == null || !navContext.mounted) return;
      handleNotificationIntent(navContext, intent);
    });
  }

  void _onNotificationAction() {
    final intent = NotificationService.takePendingAction();
    if (intent == null) return;
    _handleIntent(intent);
  }

  void _handleIntent(NotificationActionIntent intent) {
    final state = context.read<AppState>();
    final needsConnection =
        intent.action == 'restart' ||
        intent.action == 'logs' ||
        intent.action == 'diskRescue' ||
        intent.action == 'ssl';
    if (needsConnection && !state.isConnected) {
      // Aksi dari notifikasi saat aplikasi mati: tunggu koneksi siap.
      _deferredIntent = intent;
      return;
    }
    _deferredIntent = null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final navContext = NotificationService.navigatorKey.currentContext;
      if (navContext == null || !navContext.mounted) return;
      await handleNotificationIntent(navContext, intent);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild MaterialApp hanya saat yang perlu: tema, bahasa, aksen.
    // Koneksi/notifikasi tidak lagi memicu rebuild seluruh UI.
    final config = context.select<AppState, _AppThemeConfig>(
      (s) => (
        dark: s.dark,
        themeId: s.themeId,
        language: s.language,
        customAccent: s.customAccent,
        dynamicColor: s.dynamicColor,
        accentColor: s.accentColor,
      ),
    );
    final customAccent = config.customAccent != null
        ? Color(config.customAccent!)
        : config.dynamicColor && config.accentColor != null
        ? Color(config.accentColor!)
        : null;
    final dark = config.dark;
    Widget app() => MaterialApp(
      navigatorKey: NotificationService.navigatorKey,
      title: 'Server Saku',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(
        Brightness.light,
        preset: AppThemes.byId(config.themeId),
        seedColor: customAccent,
      ),
      darkTheme: buildTheme(
        Brightness.dark,
        preset: AppThemes.byId(config.themeId),
        seedColor: customAccent,
      ),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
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
        '/onboarding': (_) => const OnboardingScreen(),
        '/connect': (_) => const ConnectScreen(),
        '/home': (_) => const MainShell(),
        '/ai': (_) => const MainShell(initialIndex: 4),
        '/files': (_) => const MainShell(initialIndex: 3),
        '/services': (_) => const MainShell(initialIndex: 1),
        '/web': (_) => const MainShell(initialIndex: 2),
        '/terminal': (_) => const TerminalScreen(),
        '/ops': (_) => const OpsScreen(),
        '/ai-ops': (_) => const AiOpsScreen(),
        '/ai-ops/mcp': (_) => const McpManagerScreen(),
        '/ai-ops/client': (_) => const McpClientScreen(),
        '/ai-ops/agents': (_) => const AgentSupervisionScreen(),
        '/ai-ops/usage': (_) => const AiUsageScreen(),
        '/ai-ops/skills': (_) => const AgentSkillsScreen(),
        '/ai-ops/tasks': (_) => const AgentTasksScreen(),
        '/ops/logs': (_) => const LogsScreen(),
        '/ops/docker': (_) => const DockerScreen(),
        '/ops/processes': (_) => const ProcessesScreen(),
        '/ops/playbooks': (_) => const PlaybooksScreen(),
        '/ops/disk': (_) => const DiskRescueScreen(),
        '/ops/doctor': (_) => const DoctorScreen(),
        '/ops/ssl': (_) => const SslMonitorScreen(),
        '/ops/ssl-auto': (_) => const SslAutoScreen(),
        '/ops/backup': (_) => const BackupCenterScreen(),
        '/ops/security': (_) => const SecurityScreen(),
        '/audit': (_) => const AuditLogScreen(),
        '/transfers': (_) => const TransfersScreen(),
        '/settings/monitoring': (_) => const MonitoringScreen(),
        '/settings/dns': (_) => const DomainDnsScreen(),
        '/settings/renewals': (_) => const RenewalRemindersScreen(),
        '/settings/deploy': (_) => const AppDeployScreen(),
        '/renewals': (_) => const RenewalRemindersScreen(),
        '/servers': (_) => const ServersScreen(),
        '/notifications': (_) => const NotificationsScreen(),
        '/about': (_) => const AboutScreen(),
        '/settings': (_) => const SettingsScreen(),
        '/settings/notifications': (_) => const NotificationsSettingsScreen(),
        '/settings/push': (_) => const PushAlertsScreen(),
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
        statusBarIconBrightness: config.dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarIconBrightness: config.dark
            ? Brightness.light
            : Brightness.dark,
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

/// Field yang dibutuhkan splash dari AppState.
class _SplashInfo {
  const _SplashInfo({
    required this.ready,
    required this.connected,
    required this.pendingRoute,
    required this.onboardingDone,
    required this.hasProfile,
  });

  final bool ready;
  final bool connected;
  final String? pendingRoute;
  final bool onboardingDone;
  final bool hasProfile;
}

/// Rute tujuan setelah splash/ PIN. Fungsi murni supaya mudah dites.
String splashTarget({
  required bool locked,
  required bool ready,
  required bool onboardingDone,
  required bool hasProfile,
  required bool connected,
  String? pendingRoute,
}) {
  if (locked) return '/pin';
  if (!ready) return '/connect';
  if (!onboardingDone && !hasProfile) return '/onboarding';
  return connected ? (pendingRoute ?? '/home') : '/connect';
}

_SplashInfo _splashInfoOf(AppState state) => _SplashInfo(
  ready: state.ready,
  connected: state.isConnected,
  pendingRoute: state.pendingRoute,
  onboardingDone: state.onboardingDone,
  hasProfile: state.profile != null,
);

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _minDisplay = Duration(milliseconds: 450);
  static const _maxWait = Duration(seconds: 4);

  late final DateTime _startedAt = DateTime.now();
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final Future<bool> _pinFuture;
  AppState? _state;
  Timer? _minTimer;
  Timer? _deadline;
  bool _navigated = false;
  bool _completing = false;
  bool _deadlineHit = false;
  String _version = '';

  @override
  void initState() {
    super.initState();
    _pinFuture = PinService.instance.hasPin().catchError((_) => false);
    // Bar berhenti di 92% sampai data benar-benar siap, jadi tidak terlihat
    // "penuh tapi masih menunggu".
    _progress.animateTo(
      0.92,
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
    );
    _deadline = Timer(_maxWait, () {
      if (!mounted) return;
      _deadlineHit = true;
      final state = _state;
      if (state != null) _maybeAdvance(_splashInfoOf(state));
    });
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    await AppVersion.load();
    if (mounted) setState(() => _version = AppVersion.version);
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    _deadline?.cancel();
    _progress.dispose();
    super.dispose();
  }

  void _maybeAdvance(_SplashInfo state) {
    if (_navigated || _completing) return;
    if (!state.ready && !_deadlineHit) return;
    final elapsed = DateTime.now().difference(_startedAt);
    if (elapsed < _minDisplay && !_deadlineHit) {
      _minTimer ??= Timer(_minDisplay - elapsed, () {
        if (!mounted) return;
        final current = _state;
        if (current != null) _maybeAdvance(_splashInfoOf(current));
      });
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _complete(state);
    });
  }

  Future<void> _complete(_SplashInfo state) async {
    if (_completing || _navigated) return;
    _completing = true;
    _minTimer?.cancel();
    _deadline?.cancel();
    try {
      await _progress
          .animateTo(1, duration: const Duration(milliseconds: 180))
          .orCancel;
    } catch (_) {
      return;
    }
    if (!mounted || _navigated) return;
    var locked = false;
    try {
      locked = await _pinFuture.timeout(
        const Duration(milliseconds: 400),
        onTimeout: () => false,
      );
    } catch (_) {
      locked = false;
    }
    if (!mounted || _navigated) return;
    _navigated = true;
    final target = splashTarget(
      locked: locked,
      ready: state.ready,
      onboardingDone: state.onboardingDone,
      hasProfile: state.hasProfile,
      connected: state.connected,
      pendingRoute: state.pendingRoute,
    );
    context.read<AppState>().pendingRoute = null;
    Navigator.of(context).pushReplacementNamed(target);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild splash hanya saat readiness/isConnected/pendingRoute berubah.
    final splashInfo = context.select<AppState, _SplashInfo>(
      (s) => _SplashInfo(
        ready: s.ready,
        connected: s.isConnected,
        pendingRoute: s.pendingRoute,
        onboardingDone: s.onboardingDone,
        hasProfile: s.profile != null,
      ),
    );
    _state = context.read<AppState>();
    _maybeAdvance(splashInfo);
    return SplashView(progress: _progress, version: _version);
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
    if (_index == 4) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickAgent());
    }
  }

  bool _updateShown = false;
  static const _pageBuilders = <Widget Function()>[
    DashboardScreen.new,
    ServicesScreen.new,
    WebAppsScreen.new,
    FileBrowserScreen.new,
    AiChatScreen.new,
  ];

  // Halaman yang sudah dibangun; tab belum pernah dibuka tidak dibangun
  // (IndexedStack tetap memuat tab aktif saja).
  final Map<int, Widget> _builtPages = {};

  @override
  Widget build(BuildContext context) {
    // Rebuild hanya saat update/bahasa berubah.
    final updateInfo = context
        .select<AppState, ({bool update, String? url, String language})>(
          (s) => (
            update: s.updateAvailable,
            url: s.latestRelease?.url,
            language: s.language,
          ),
        );
    if (updateInfo.update && updateInfo.url != null && !_updateShown) {
      _updateShown = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _showUpdateDialog(context, updateInfo.url!),
      );
    }
    // Saat keyboard muncul, dock disembunyikan supaya tidak tertutup IME.
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final wide = isExpandedLayout(context);
    final pages = IndexedStack(index: _index, children: _pageChildren());
    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
          _selectTab(0),
      const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
          _selectTab(1),
      const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
          _selectTab(2),
      const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
          _selectTab(3),
      const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
          _selectTab(4),
      const SingleActivator(LogicalKeyboardKey.digit1, meta: true): () =>
          _selectTab(0),
      const SingleActivator(LogicalKeyboardKey.digit2, meta: true): () =>
          _selectTab(1),
      const SingleActivator(LogicalKeyboardKey.digit3, meta: true): () =>
          _selectTab(2),
      const SingleActivator(LogicalKeyboardKey.digit4, meta: true): () =>
          _selectTab(3),
      const SingleActivator(LogicalKeyboardKey.digit5, meta: true): () =>
          _selectTab(4),
      const SingleActivator(LogicalKeyboardKey.f1): _showShortcuts,
      const SingleActivator(LogicalKeyboardKey.slash, shift: true):
          _showShortcuts,
      const SingleActivator(LogicalKeyboardKey.escape): () {
        FocusScope.of(context).unfocus();
      },
    };
    return CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(
        autofocus: true,
        child: PopScope(
          // Klik back dua kali untuk keluar aplikasi, sekali lagi tampil notif.
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            _handleSystemBack();
          },
          child: Scaffold(
            // Dock kaca mengambang di atas konten, seperti di mockup.
            // Di layar lebar tidak ada dock bawah; rail samping yang dipakai.
            extendBody: !wide && !keyboardVisible,
            // Warna dasar layar baru; layar lain tetap memakai Scaffold sendiri.
            backgroundColor: Theme.of(context).brightness == Brightness.dark
                ? Glass.navy
                : Glass.paper,
            // Edge-to-edge: konten tidak boleh tertutup status bar / notch.
            // Bloom kaca digambar di belakang SafeArea supaya area status bar
            // ikut berwarna seperti mockup.
            body: GlassBackground(
              child: AppDockScope(
                visible: !keyboardVisible && !wide,
                child: SafeArea(
                  top: true,
                  bottom: false,
                  child: wide
                      ? Row(
                          children: [
                            AppSideRail(
                              index: _index,
                              onDestination: _selectTab,
                              onSettings: () =>
                                  Navigator.of(context).pushNamed('/settings'),
                            ),
                            Expanded(child: pages),
                          ],
                        )
                      : pages,
                ),
              ),
            ),
            bottomNavigationBar: wide || keyboardVisible
                ? null
                : AppDock(
                    index: _index,
                    onDestination: _selectTab,
                    onSettings: () =>
                        Navigator.of(context).pushNamed('/settings'),
                  ),
          ),
        ),
      ),
    );
  }

  List<Widget> _pageChildren() {
    final children = <Widget>[];
    for (var i = 0; i < 5; i++) {
      final built = _builtPages[i];
      if (built != null) {
        children.add(
          TabScope(
            tabIndex: i,
            active: i == _index,
            child: TickerMode(enabled: i == _index, child: built),
          ),
        );
      } else if (i == _index) {
        final widget = _pageBuilders[i]();
        _builtPages[i] = widget;
        children.add(
          TabScope(
            tabIndex: i,
            active: true,
            child: TickerMode(enabled: true, child: widget),
          ),
        );
      } else {
        children.add(const SizedBox.shrink());
      }
    }
    return children;
  }

  void _selectTab(int index) {
    if (index == 4) {
      _pickAgent();
      return;
    }
    setState(() => _index = index);
    // Saat tab Web dibuka, langsung pindai supaya domain baru
    // muncul tanpa menunggu siklus watcher.
    if (index == 2) {
      context.read<AppState>().refreshWebApps(showSpinner: true);
    }
  }

  void _showShortcuts() {
    final rows = <(String, String)>[
      ('Ctrl/Cmd + 1', L10n.t('nav.dashboard')),
      ('Ctrl/Cmd + 2', L10n.t('nav.services')),
      ('Ctrl/Cmd + 3', L10n.t('nav.web')),
      ('Ctrl/Cmd + 4', L10n.t('nav.files')),
      ('Ctrl/Cmd + 5', L10n.t('nav.ai')),
      ('F1 / Shift + /', L10n.t('shortcuts.help')),
      ('Esc', L10n.t('shortcuts.escape')),
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(L10n.t('shortcuts.title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              L10n.t('shortcuts.subtitle'),
              style: ctx.theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: ctx.border,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        row.$1,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(row.$2)),
                  ],
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L10n.t('common.close')),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAgent() async {
    if (!mounted) return;
    final agent = await chooseAiAgent(context);
    if (!mounted || agent == null) return;
    if (agent == AiAgent.hermes) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => HermesChatScreen(
            onSwitchAgent: () {
              Navigator.of(context).pop();
              _pickAgent();
            },
          ),
        ),
      );
      return;
    }
    setState(() => _index = 4);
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
            child: Text(L10n.t('update.later')),
          ),
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(L10n.t('common.copied'))));
            },
            child: Text(L10n.t('common.copy')),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            },
            child: Text(L10n.t('update.open')),
          ),
        ],
      ),
    );
  }
}
