import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../services/audit_service.dart';
import '../services/discovery_service.dart';
import '../services/monitor_services.dart';
import '../services/multi_server_service.dart';
import '../services/notification_service.dart';
import '../services/permissions_service.dart';
import '../services/platform_service.dart';
import '../services/remote_file_service.dart';
import '../services/renewal_service.dart';
import '../services/server_probe.dart';
import '../services/ssh_service.dart';
import '../services/transfer_service.dart';
import '../services/update_service.dart';

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  final ssh = SshService();
  final store = AppStore();
  final audit = AuditService.instance;
  late final ServerProbe probe = ServerProbe(ssh);
  late final DiscoveryService discovery = DiscoveryService(ssh);
  late final MultiServerService multi = MultiServerService(store);
  late final RemoteFileService files = RemoteFileService(
    ssh,
    reconnect: reconnect,
  );

  ServerProfile? profile;
  String? serverKey;

  /// Metrik terakhir yang berhasil diambil, dipakai ulang oleh widget dan
  /// pratinjau widget supaya tidak hilang saat setelan lain diperbarui.
  ServerMetrics? lastMetrics;
  List<ServiceDef> services = List.unmodifiable(defaultServices);
  List<WebAppDef> webApps = List.unmodifiable(defaultWebApps);
  bool dark = true;
  String themeId = 'saku';
  int? customAccent;
  bool dynamicColor = true;
  int? accentColor;
  String language = 'id';
  bool onboardingDone = false;
  String? widgetHost;
  int widgetIntervalMinutes = 2;
  bool alertService = true;
  bool alertCpu = true;
  bool alertDisk = true;
  bool alertMemory = true;
  int quietStart = 22;
  int quietEnd = 7;
  Map<String, DateTime> alertSnoozes = {};
  Set<String> mutedServices = {};
  int backupHour = 2;
  int backupMinute = 30;
  bool monitorEnabled = true;
  int monitorIntervalMinutes = 2;
  int cpuThreshold = 85;
  int diskThreshold = 85;
  int memThreshold = 90;
  bool alertSsl = true;
  DateTime? _lastSslCheck;
  DateTime? connectedAt;
  Duration? lastConnectLatency;
  ReleaseInfo? latestRelease;
  bool updateAvailable = false;
  ServerPermissions permissions = const ServerPermissions.unknown();

  bool ready = false;
  bool connecting = false;
  String? lastError;

  /// Rute yang diminta dari widget layar utama (AI, File, Terminal, dll).
  String? pendingRoute;
  DateTime? _lastWidgetRefresh;
  Timer? _alertTimer;
  Map<String, String> _lastStatuses = {};

  /// Watcher web app/domain: pindai ringan tiap 20 detik saat terhubung
  /// dan aplikasi di foreground supaya entri baru muncul tanpa manual.
  static const webAppsRefreshInterval = Duration(seconds: 20);
  Timer? _webAppsTimer;
  bool _webAppsScanning = false;
  DateTime? lastWebAppsScan;
  bool webAppsRefreshing = false;

  AppState() {
    ssh.onReconnect = reconnect;
    WidgetsBinding.instance.addObserver(this);
  }

  bool get isConnected => ssh.isConnected;

  Future<T> _loadOrDefault<T>(
    Future<T> future,
    T fallback, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    try {
      return await future.timeout(timeout, onTimeout: () => fallback);
    } catch (_) {
      return fallback;
    }
  }

  Future<void> bootstrap() async {
    // Mulai semua pembacaan lokal sekaligus; sebelumnya berurutan dan
    // membuat splash terasa lama walau progress bar sudah penuh.
    final profileF = _loadOrDefault<ServerProfile?>(store.loadProfile(), null);
    final servicesF = _loadOrDefault(
      store.loadServices(),
      List<ServiceDef>.unmodifiable(defaultServices),
    );
    final webAppsF = _loadOrDefault(
      store.loadWebApps(),
      List<WebAppDef>.unmodifiable(defaultWebApps),
    );
    final darkF = _loadOrDefault(store.loadDarkMode(), true);
    final themeF = _loadOrDefault(store.loadThemePreset(), 'saku');
    final customAccentF = _loadOrDefault<int?>(store.loadCustomAccent(), null);
    final dynamicF = _loadOrDefault(store.loadDynamicColor(), true);
    final accentF = _loadOrDefault<int?>(
      PlatformService.systemAccentColor(),
      null,
    );
    final widgetTargetF = _loadOrDefault<String?>(
      PlatformService.consumeWidgetTarget(),
      null,
    );
    final languageF = _loadOrDefault(store.loadLanguage(), 'id');
    final onboardingF = _loadOrDefault(store.loadOnboardingDone(), false);
    final widgetHostF = _loadOrDefault<String?>(store.loadWidgetHost(), null);
    final widgetIntervalF = _loadOrDefault(store.loadWidgetInterval(), 2);
    final alertPrefsF = _loadOrDefault<Map<String, dynamic>>(
      store.loadAlertPrefs(),
      const {},
    );
    final monitorPrefsF = _loadOrDefault<Map<String, dynamic>>(
      store.loadMonitorPrefs(),
      const {},
    );
    final alertSnoozesF = _loadOrDefault<Map<String, DateTime>>(
      store.loadAlertSnoozes(),
      const {},
    );
    final mutedF = _loadOrDefault<Set<String>>(
      store.loadMutedServices(),
      <String>{},
    );
    final backupF = _loadOrDefault<({int hour, int minute})>(
      store.loadBackupTime(),
      (hour: 2, minute: 30),
    );
    final auditF = audit
        .load()
        .timeout(const Duration(seconds: 3), onTimeout: () {})
        .catchError((_) {});

    profile = await profileF;
    services = List.unmodifiable(await servicesF);
    webApps = List.unmodifiable(await webAppsF);
    dark = await darkF;
    themeId = AppThemes.normalize(await themeF);
    Palette.themePreset = AppThemes.byId(themeId);
    customAccent = await customAccentF;
    dynamicColor = await dynamicF;
    accentColor = await accentF;
    language = await languageF;
    L10n.current = language == 'en' ? AppLanguage.en : AppLanguage.id;
    onboardingDone = await onboardingF;

    final widgetTarget = await widgetTargetF;
    if (widgetTarget != null && widgetTarget.isNotEmpty) {
      pendingRoute = switch (widgetTarget) {
        'ai' => '/ai',
        'files' => '/files',
        'services' => '/services',
        'terminal' => '/terminal',
        'ops' => '/ops',
        _ => '/home',
      };
    }

    widgetHost = await widgetHostF;
    widgetIntervalMinutes = await widgetIntervalF;
    final alertPrefs = await alertPrefsF;
    alertService = alertPrefs['service'] as bool? ?? true;
    alertCpu = alertPrefs['cpu'] as bool? ?? true;
    alertDisk = alertPrefs['disk'] as bool? ?? true;
    alertMemory = alertPrefs['memory'] as bool? ?? true;
    quietStart = alertPrefs['quietStart'] as int? ?? 22;
    quietEnd = alertPrefs['quietEnd'] as int? ?? 7;
    final monitorPrefs = await monitorPrefsF;
    monitorEnabled = monitorPrefs['enabled'] as bool? ?? true;
    monitorIntervalMinutes = monitorPrefs['interval'] as int? ?? 2;
    cpuThreshold = monitorPrefs['cpu'] as int? ?? 85;
    diskThreshold = monitorPrefs['disk'] as int? ?? 85;
    memThreshold = monitorPrefs['memory'] as int? ?? 90;
    alertSsl = monitorPrefs['alertSsl'] as bool? ?? true;
    alertSnoozes = await alertSnoozesF;
    mutedServices = await mutedF;
    final backup = await backupF;
    backupHour = backup.hour;
    backupMinute = backup.minute;
    await auditF;

    TransferQueue.instance.attach(files);
    ready = true;
    notifyListeners();

    // Pekerjaan latar belakang tidak boleh menahan splash.
    unawaited(UpdateService.loadVersion());
    unawaited(checkUpdate());
    unawaited(PlatformService.ensureOutputFolder());
    unawaited(checkRenewalReminders());
  }

  Future<void> checkUpdate() async {
    final release = await UpdateService().latest();
    if (release == null) {
      updateAvailable = false;
      notifyListeners();
      return;
    }
    latestRelease = release;
    updateAvailable = UpdateService.isNewer(release.tag);
    notifyListeners();
  }

  Future<void> refreshPermissions() async {
    permissions = await PermissionsService(ssh).detect();
    notifyListeners();
  }

  Future<void> connect(
    ServerProfile candidate, {
    required Future<bool> Function(String, String) verifyHost,
  }) async {
    connecting = true;
    lastError = null;
    notifyListeners();
    final startedAt = DateTime.now();
    try {
      await ssh.connect(candidate, verifyHost: verifyHost);
      files.resetHome();
      lastConnectLatency = DateTime.now().difference(startedAt);
      connectedAt = DateTime.now();
      await store.saveProfile(candidate);
      await store.upsertProfile(candidate);
      profile = candidate;
      serverKey = '${candidate.host}:${candidate.port}';
      lastMetrics = null;
      await refreshPermissions();

      final savedServices = await store.loadServicesFor(serverKey!);
      final savedWebApps = await store.loadWebAppsFor(serverKey!);
      if (savedServices != null) {
        services = List.unmodifiable(savedServices);
        webApps = List.unmodifiable(savedWebApps ?? defaultWebApps);
      } else {
        final found = await discovery.discover();
        services = found.services.isNotEmpty
            ? found.services
            : List.unmodifiable(defaultServices);
        webApps = found.webApps.isNotEmpty
            ? found.webApps
            : List.unmodifiable(defaultWebApps);
        await store.saveDiscovery(serverKey!, services, webApps);
      }
      _startAlerts();
      _startWebAppsWatch();
      unawaited(refreshWebApps());
      await PlatformService.startBackground();
      await refreshWidget();
    } catch (e) {
      lastError = _friendlyError(e);
      rethrow;
    } finally {
      connecting = false;
      notifyListeners();
    }
  }

  /// Sambung ulang otomatis kalau koneksi SSH putus (host key sudah di-pin).
  /// Hanya satu proses reconnect yang berjalan; pemanggil lain menunggu hasil
  /// yang sama supaya tidak membuka beberapa koneksi sekaligus.
  Future<bool>? _reconnecting;

  Future<bool> reconnect() {
    return _reconnecting ??= _reconnectNow().whenComplete(
      () => _reconnecting = null,
    );
  }

  Future<bool> _reconnectNow() async {
    final saved = profile;
    if (saved == null) return false;
    try {
      await ssh.connect(saved, verifyHost: (_, __) async => true);
      if (lastError != null) {
        lastError = null;
        notifyListeners();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Simpan titik metrik terakhir untuk grafik riwayat kesehatan.
  Future<void> recordHealth(ServerMetrics metrics) async {
    lastMetrics = metrics;
    final key = serverKey;
    if (key == null) return;
    try {
      await store.addHealth(
        key,
        HealthPoint(
          time: DateTime.now(),
          cpu: metrics.cpuPercent,
          mem: metrics.memPercent,
          disk: metrics.diskPercent,
        ),
      );
    } catch (_) {}
  }

  Future<void> setWidgetHost(String? host) async {
    widgetHost = (host == null || host.isEmpty) ? null : host;
    await store.saveWidgetHost(widgetHost);
    await refreshWidget();
  }

  Future<void> setWidgetInterval(int minutes) async {
    widgetIntervalMinutes = minutes;
    await store.saveWidgetInterval(minutes);
    notifyListeners();
  }

  Future<void> setAlertPrefs({
    bool? service,
    bool? cpu,
    bool? disk,
    bool? memory,
    int? quietFrom,
    int? quietTo,
  }) async {
    alertService = service ?? alertService;
    alertCpu = cpu ?? alertCpu;
    alertDisk = disk ?? alertDisk;
    alertMemory = memory ?? alertMemory;
    quietStart = quietFrom ?? quietStart;
    quietEnd = quietTo ?? quietEnd;
    await store.saveAlertPrefs(
      service: alertService,
      cpu: alertCpu,
      disk: alertDisk,
      memory: alertMemory,
      quietStart: quietStart,
      quietEnd: quietEnd,
    );
    notifyListeners();
  }

  Future<void> setBackupTime(int hour, int minute) async {
    backupHour = hour;
    backupMinute = minute;
    await store.saveBackupTime(hour, minute);
    await refreshWidget();
    notifyListeners();
  }

  Future<void> setMonitorPrefs({
    bool? enabled,
    int? interval,
    int? cpu,
    int? disk,
    int? memory,
    bool? ssl,
  }) async {
    monitorEnabled = enabled ?? monitorEnabled;
    monitorIntervalMinutes = (interval ?? monitorIntervalMinutes).clamp(1, 60);
    cpuThreshold = (cpu ?? cpuThreshold).clamp(30, 100);
    diskThreshold = (disk ?? diskThreshold).clamp(30, 100);
    memThreshold = (memory ?? memThreshold).clamp(30, 100);
    alertSsl = ssl ?? alertSsl;
    await store.saveMonitorPrefs(
      enabled: monitorEnabled,
      interval: monitorIntervalMinutes,
      cpu: cpuThreshold,
      disk: diskThreshold,
      memory: memThreshold,
      alertSsl: alertSsl,
    );
    if (isConnected) _startAlerts();
    notifyListeners();
  }

  /// Apakah alert dengan kunci ini sedang dibisukan sementara.
  bool isAlertSnoozed(String key) {
    final until = alertSnoozes[key];
    if (until == null) return false;
    if (until.isAfter(DateTime.now())) return true;
    // Bersihkan entri yang sudah kedaluwarsa tanpa menunggu interaksi UI.
    alertSnoozes = Map.of(alertSnoozes)..remove(key);
    unawaited(store.saveAlertSnoozes(alertSnoozes));
    return false;
  }

  Future<void> snoozeAlert(
    String key, {
    Duration duration = const Duration(hours: 1),
  }) async {
    alertSnoozes = Map.of(alertSnoozes)..[key] = DateTime.now().add(duration);
    await store.saveAlertSnoozes(alertSnoozes);
    await audit.log(
      'Tunda alert',
      '$key dibisukan sampai ${_clock(alertSnoozes[key]!)}.',
      server: serverKey,
      risk: 'safe',
    );
    notifyListeners();
  }

  Future<void> clearAlertSnooze(String key) async {
    alertSnoozes = Map.of(alertSnoozes)..remove(key);
    await store.saveAlertSnoozes(alertSnoozes);
    notifyListeners();
  }

  Future<void> muteService(String unit) async {
    if (unit.trim().isEmpty) return;
    mutedServices = {...mutedServices, unit.trim()};
    await store.saveMutedServices(mutedServices);
    await audit.log(
      'Bisukan layanan',
      'Alert untuk $unit tidak akan dikirim.',
      server: serverKey,
      risk: 'safe',
    );
    notifyListeners();
  }

  Future<void> unmuteService(String unit) async {
    mutedServices = {...mutedServices}..remove(unit);
    await store.saveMutedServices(mutedServices);
    notifyListeners();
  }

  /// Restart layanan dari aksi notifikasi atau layar layanan. Layanan custom
  /// memakai perintah restart-nya sendiri, bukan systemctl.
  Future<String> restartService(String unit) async {
    ServiceDef? service;
    for (final candidate in services) {
      if (candidate.unit == unit) {
        service = candidate;
        break;
      }
    }
    final custom = service?.restartCommand.trim() ?? '';
    final output = service != null && service.isCustom && custom.isNotEmpty
        ? await ssh.run(custom, includeStderr: true)
        : await ssh.systemctl('restart', unit);
    await audit.log('Restart layanan', unit, server: serverKey, risk: 'warn');
    notifyListeners();
    return output.isEmpty ? 'Perintah restart dijalankan.' : output;
  }

  Future<void> sendTestNotification() async {
    await NotificationService.show(
      9100,
      'Server Saku aktif',
      'Notifikasi uji coba berhasil. Monitoring latar belakang siap.',
      server: serverKey,
      kind: 'test',
    );
  }

  /// Jam tenang: notifikasi tidak dikirim pada rentang ini.
  bool get inQuietHours {
    if (quietStart == quietEnd) return false;
    final hour = DateTime.now().hour;
    return quietStart < quietEnd
        ? hour >= quietStart && hour < quietEnd
        : hour >= quietStart || hour < quietEnd;
  }

  Future<void> refreshWidget({ServerMetrics? metrics}) async {
    if (metrics != null) lastMetrics = metrics;
    final snapshot = metrics ?? lastMetrics;
    ServerProfile? saved = profile;
    if (widgetHost != null && widgetHost!.isNotEmpty) {
      try {
        final profiles = await store.loadProfiles();
        for (final candidate in profiles) {
          if (candidate.host == widgetHost) {
            saved = candidate;
            break;
          }
        }
      } catch (_) {}
    }
    if (saved == null) return;
    _lastWidgetRefresh = DateTime.now();
    await PlatformService.updateWidget(
      name: saved.name,
      host: saved.address,
      online: isConnected,
      metrics: snapshot,
      updatedAt: _clock(DateTime.now()),
      updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
      backupHour: backupHour,
      backupMinute: backupMinute,
    );
  }

  static String _clock(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  /// Sinkronkan widget tanpa membawa data metrik (mis. setelah putus).
  Future<void> markWidgetOffline() async {
    final saved = profile;
    if (saved == null) return;
    await PlatformService.updateWidget(
      name: saved.name,
      host: saved.address,
      online: false,
      metrics: lastMetrics,
      updatedAt: _clock(DateTime.now()),
      updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
      backupHour: backupHour,
      backupMinute: backupMinute,
    );
  }

  /// Simpan perubahan nama/grup/warna/model dari halaman Setelan server.
  Future<void> updateProfile(ServerProfile updated) async {
    await store.saveProfile(updated);
    await store.upsertProfile(updated);
    if (profile?.host == updated.host && profile?.port == updated.port) {
      profile = updated;
    }
    notifyListeners();
    await refreshWidget();
  }

  /// Hapus profil dan host key yang dipin dari perangkat.
  Future<void> forgetServer(ServerProfile target) async {
    await store.removeProfile(target.host, target.port);
    final prefs = await SharedPreferences.getInstance();
    final key = '${target.host}:${target.port}';
    final known = prefs.getStringList('known_hosts') ?? <String>[];
    await prefs.setStringList(
      'known_hosts',
      known.where((entry) => !entry.startsWith('$key ')).toList(),
    );
    if (profile?.host == target.host && profile?.port == target.port) {
      await store.clearProfile();
      disconnect();
      profile = null;
      serverKey = null;
    }
    notifyListeners();
  }

  Future<void> rediscover() async {
    if (!isConnected || serverKey == null) return;
    final found = await discovery.discover();
    if (found.services.isNotEmpty) services = found.services;
    if (found.webApps.isNotEmpty) webApps = found.webApps;
    await store.saveDiscovery(serverKey!, services, webApps);
    lastWebAppsScan = DateTime.now();
    _startWebAppsWatch();
    notifyListeners();
  }

  /// Pindai ulang web app & domain tanpa memindai layanan systemd.
  /// Dipanggil otomatis oleh watcher (20 dtk) dan oleh tarik-untuk-refresh.
  Future<void> refreshWebApps({bool showSpinner = false}) async {
    if (!isConnected || serverKey == null || _webAppsScanning) return;
    _webAppsScanning = true;
    if (showSpinner) {
      webAppsRefreshing = true;
      notifyListeners();
    }
    var changed = false;
    try {
      final found = await discovery.discoverWebApps();
      if (found.isNotEmpty && !_sameWebApps(found, webApps)) {
        webApps = List.unmodifiable(found);
        await store.saveDiscovery(serverKey!, services, webApps);
        changed = true;
      }
    } catch (_) {
      // Koneksi bisa putus sesaat; pertahankan daftar terakhir yang valid.
    } finally {
      _webAppsScanning = false;
      webAppsRefreshing = false;
      lastWebAppsScan = DateTime.now();
      if (changed || showSpinner) notifyListeners();
    }
  }

  static bool _sameWebApps(List<WebAppDef> a, List<WebAppDef> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].name != b[i].name ||
          a[i].url != b[i].url ||
          a[i].description != b[i].description ||
          a[i].iconKey != b[i].iconKey ||
          a[i].remoteHost != b[i].remoteHost ||
          a[i].remotePort != b[i].remotePort ||
          a[i].sourceKey != b[i].sourceKey) {
        return false;
      }
    }
    return true;
  }

  void _startWebAppsWatch() {
    _webAppsTimer?.cancel();
    if (!isConnected) return;
    _webAppsTimer = Timer.periodic(
      webAppsRefreshInterval,
      (_) => refreshWebApps(),
    );
  }

  void _stopWebAppsWatch() {
    _webAppsTimer?.cancel();
    _webAppsTimer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (isConnected) {
        _startWebAppsWatch();
        unawaited(refreshWebApps());
      }
      unawaited(checkRenewalReminders());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _stopWebAppsWatch();
    }
  }

  void _startAlerts() {
    _alertTimer?.cancel();
    _lastStatuses = {};
    final minutes = monitorIntervalMinutes.clamp(1, 60);
    _alertTimer = Timer.periodic(Duration(minutes: minutes), (_) async {
      if (!isConnected) return;
      if (!monitorEnabled) return;
      try {
        final quiet = inQuietHours;
        unawaited(checkRenewalReminders());
        final statuses = await probe.serviceStatuses(services);
        for (final entry in statuses.entries) {
          final previous = _lastStatuses[entry.key];
          if (previous == 'active' && entry.value != 'active') {
            if (alertService &&
                !quiet &&
                !mutedServices.contains(entry.key) &&
                !isAlertSnoozed('service:${entry.key}')) {
              await NotificationService.show(
                entry.key.hashCode,
                'Layanan berhenti',
                '${entry.key} sekarang ${entry.value}.',
                server: serverKey,
                kind: 'service',
                unit: entry.key,
              );
              audit.log(
                'Layanan berhenti',
                '${entry.key} berubah menjadi ${entry.value}.',
                server: serverKey,
                risk: 'danger',
              );
            }
          }
        }
        _lastStatuses = statuses;

        final metrics = await probe.metrics();
        await recordHealth(metrics);
        final last = _lastWidgetRefresh;
        if (last == null ||
            DateTime.now().difference(last).inMinutes >=
                widgetIntervalMinutes) {
          await refreshWidget(metrics: metrics);
        }
        if (alertCpu &&
            !quiet &&
            metrics.cpuPercent >= cpuThreshold &&
            !isAlertSnoozed('cpu')) {
          await NotificationService.show(
            9001,
            'CPU tinggi',
            'Penggunaan CPU ${metrics.cpuPercent.toStringAsFixed(0)}% '
                '(ambang $cpuThreshold%).',
            server: serverKey,
            kind: 'cpu',
          );
        }
        if (alertDisk &&
            !quiet &&
            metrics.diskPercent >= diskThreshold &&
            !isAlertSnoozed('disk')) {
          await NotificationService.show(
            9002,
            'Disk hampir penuh',
            'Penyimpanan ${metrics.diskPercent.toStringAsFixed(0)}% '
                '(ambang $diskThreshold%).',
            server: serverKey,
            kind: 'disk',
          );
        }
        if (alertMemory &&
            !quiet &&
            metrics.memPercent >= memThreshold &&
            !isAlertSnoozed('memory')) {
          await NotificationService.show(
            9003,
            'Memori hampir penuh',
            'Pemakaian memori ${metrics.memPercent.toStringAsFixed(0)}% '
                '(ambang $memThreshold%).',
            server: serverKey,
            kind: 'memory',
          );
        }
        await _checkSslAlerts(quiet);
      } catch (_) {}
    });
  }

  /// Kirim notifikasi pengingat perpanjangan yang sudah jatuh tempo.
  /// Berjalan lokal tanpa SSH; aman dipanggil berulang karena dedupe harian.
  Future<void> checkRenewalReminders() async {
    try {
      if (inQuietHours) return;
      final items = await store.loadRenewals();
      if (items.isEmpty) {
        await RenewalService.purgeStale(const []);
        return;
      }
      await RenewalService.notifyDue(
        items: items,
        notify: (item, title, body) => NotificationService.show(
          item.id.hashCode,
          title,
          body,
          kind: 'renewal',
          unit: item.id,
        ),
      );
      await RenewalService.purgeStale(items.map((e) => e.id));
    } catch (_) {}
  }

  /// Cek sertifikat domain tersimpan maksimal setiap 6 jam.
  Future<void> _checkSslAlerts(bool quiet) async {
    if (!alertSsl || quiet || isAlertSnoozed('ssl')) return;
    final key = serverKey;
    if (key == null) return;
    final last = _lastSslCheck;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(hours: 6)) {
      return;
    }
    _lastSslCheck = DateTime.now();
    try {
      final domains = await store.loadDomains(key);
      if (domains.isEmpty) return;
      final checks = await SslService(ssh).checkMany(domains);
      for (final check in checks) {
        final days = check.daysLeft;
        if (days == null) continue;
        if (days <= 7) {
          await NotificationService.show(
            check.label.hashCode,
            'Sertifikat SSL segera kedaluwarsa',
            '${check.label}: $days hari lagi.',
            server: key,
            kind: 'ssl',
          );
        } else if (days <= 30) {
          await NotificationService.show(
            check.label.hashCode + 1,
            'Sertifikat SSL perlu diperpanjang',
            '${check.label}: $days hari lagi.',
            server: key,
            kind: 'ssl',
          );
        }
      }
    } catch (_) {}
  }

  void disconnect() {
    _alertTimer?.cancel();
    _alertTimer = null;
    _stopWebAppsWatch();
    markWidgetOffline();
    PlatformService.stopBackground();
    files.resetHome();
    ssh.disconnect();
    permissions = const ServerPermissions.unknown();
    notifyListeners();
  }

  Future<void> setDark(bool value) async {
    dark = value;
    await store.saveDarkMode(value);
    notifyListeners();
  }

  Future<void> setDynamicColor(bool value) async {
    dynamicColor = value;
    await store.saveDynamicColor(value);
    notifyListeners();
  }

  Future<void> setTheme(String id) async {
    themeId = AppThemes.normalize(id);
    Palette.themePreset = AppThemes.byId(themeId);
    await store.saveThemePreset(themeId);
    notifyListeners();
  }

  Future<void> setCustomAccent(int? value) async {
    customAccent = value;
    await store.saveCustomAccent(value);
    notifyListeners();
  }

  Future<void> setLanguage(String value) async {
    language = value == 'en' ? 'en' : 'id';
    L10n.current = language == 'en' ? AppLanguage.en : AppLanguage.id;
    await store.saveLanguage(language);
    notifyListeners();
  }

  /// Tandai orientasi pertama kali selesai (dilewati atau dituntaskan).
  Future<void> completeOnboarding() async {
    if (onboardingDone) return;
    onboardingDone = true;
    notifyListeners();
    await store.saveOnboardingDone(true);
  }

  Future<void> addService(ServiceDef service) async {
    services = List.unmodifiable([...services, service]);
    await _persistServices();
    notifyListeners();
  }

  Future<void> removeService(int index) async {
    if (index < 0 || index >= services.length) return;
    services = List.unmodifiable([...services]..removeAt(index));
    await _persistServices();
    notifyListeners();
  }

  /// Simpan daftar layanan global dan per server aktif supaya perubahan
  /// (tambah/hapus) tidak hilang saat aplikasi dibuka ulang atau reconnect.
  Future<void> _persistServices() async {
    await store.saveServices(services);
    final p = profile;
    final key = serverKey ?? (p == null ? null : '${p.host}:${p.port}');
    if (key != null) {
      await store.saveDiscovery(key, services, webApps);
    }
  }

  Future<void> addWebApp(WebAppDef app) async {
    webApps = [...webApps, app];
    await store.saveWebApps(webApps);
    notifyListeners();
  }

  Future<void> removeWebApp(int index) async {
    webApps = [...webApps]..removeAt(index);
    await store.saveWebApps(webApps);
    notifyListeners();
  }

  static String _friendlyError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('authentication') ||
        text.contains('password') ||
        text.contains('auth')) {
      return 'Login gagal. Periksa username dan password SSH.';
    }
    if (text.contains('socket') ||
        text.contains('connection') ||
        text.contains('refused') ||
        text.contains('timeout')) {
      return 'Tidak bisa terhubung. Cek IP, port, dan koneksi internet.';
    }
    return 'Gagal terhubung: $error';
  }

  @override
  void dispose() {
    _alertTimer?.cancel();
    _stopWebAppsWatch();
    WidgetsBinding.instance.removeObserver(this);
    ssh.disconnect();
    super.dispose();
  }
}
