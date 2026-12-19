import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_dock.dart';
import '../core/confirm.dart';
import '../core/format.dart';
import '../core/glass.dart';
import '../core/tab_scope.dart';
import '../core/l10n.dart';
import '../data/models.dart';
import '../state/app_state.dart';

/// Field yang dibutuhkan dashboard dari AppState; memilih field ini
/// memaksa rebuild hanya saat nilai berubah.
class _DashboardDataInfo {
  const _DashboardDataInfo({
    required this.profile,
    required this.connected,
    required this.services,
    required this.dark,
  });

  final ServerProfile? profile;
  final bool connected;
  final List<ServiceDef> services;
  final bool dark;
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  ServerMetrics? _metrics;
  Map<String, String> _statuses = {};
  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  int? _probeMs;
  DateTime? _metricsAt;
  int? _uptimeSeconds;
  Timer? _ticker;
  int _ticks = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    // Uptime dihitung lokal tiap 15 detik (tetap berjalan di antara probe)
    // dan metrik VPS di-probe ulang tiap 60 detik supaya sinkron dengan server.
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || !isCurrentTab(context)) return;
      _ticks++;
      if (_ticks % 4 == 0 && !_busy) {
        final state = context.read<AppState>();
        if (state.isConnected) {
          _load(silent: true);
          return;
        }
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_busy) {
      final app = context.read<AppState>();
      if (app.isConnected) _load(silent: true);
    }
  }

  bool get _busy => _refreshing;

  Future<void> _load({bool retried = false, bool silent = false}) async {
    if (_refreshing) return;
    _refreshing = true;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final state = context.read<AppState>();
    final watch = Stopwatch()..start();
    try {
      final metrics = await state.probe.metrics();
      final statuses = await state.probe.serviceStatuses(state.services);
      watch.stop();
      await state.recordHealth(metrics);
      await state.refreshWidget(metrics: metrics);
      if (!mounted) return;
      setState(() {
        _metrics = metrics;
        _statuses = statuses;
        _probeMs = watch.elapsedMilliseconds;
        _metricsAt = DateTime.now();
        _uptimeSeconds = Fmt.uptimeSeconds(metrics.uptime);
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!retried) {
        final reconnected = await state.reconnect();
        if (reconnected && mounted) {
          _refreshing = false;
          await _load(retried: true, silent: silent);
          return;
        }
      }
      if (!mounted) return;
      if (silent) return;
      setState(() {
        _error = 'Gagal mengambil data: ${errText(e)}';
        _loading = false;
      });
    } finally {
      _refreshing = false;
    }
  }

  int? _liveUptimeSeconds() {
    final base = _uptimeSeconds;
    if (base == null) return null;
    final at = _metricsAt ?? DateTime.now();
    final elapsed = DateTime.now().difference(at).inSeconds;
    return base + (elapsed > 0 ? elapsed : 0);
  }

  Future<void> _backup() async {
    HapticFeedback.mediumImpact();
    final confirmed = await confirmRisk(
      context,
      title: L10n.t('dash.backupTitle'),
      body: L10n.t('dash.backupBody'),
      confirmLabel: L10n.t('common.run'),
      destructive: false,
    );
    if (confirmed != true || !mounted) return;
    try {
      final output = await context.read<AppState>().ssh.run(
        'bash /root/scripts/backup-db.sh 2>&1',
      );
      if (!mounted) return;
      snack(
        context,
        output.isEmpty
            ? L10n.t('dash.backupDone')
            : output.substring(0, output.length.clamp(0, 200)),
      );
    } catch (e) {
      if (!mounted) return;
      snack(context, 'Backup gagal: ${errText(e)}');
    }
  }

  Future<void> _reboot() async {
    HapticFeedback.heavyImpact();
    final confirmed = await confirmRisk(
      context,
      title: L10n.t('dash.restartTitle'),
      body: L10n.t('dash.restartBody'),
      confirmLabel: L10n.t('dash.restartConfirm'),
    );
    if (confirmed != true || !mounted) return;
    final state = context.read<AppState>();
    try {
      await state.ssh.run('reboot');
    } catch (_) {
      // Server bisa memutus koneksi lebih cepat sebelum perintah selesai.
    }
    if (!mounted) return;
    state.disconnect();
    Navigator.of(context).pushReplacementNamed('/connect');
  }

  Future<void> _restartService(ServiceDef service) async {
    HapticFeedback.mediumImpact();
    final confirmed = await confirmRisk(
      context,
      title: L10n.t('svc.restartTitle', {'name': service.name}),
      body: L10n.t('svc.restartBody', {'unit': service.unit}),
      confirmLabel: L10n.t('dash.restart'),
    );
    if (confirmed != true || !mounted) return;
    try {
      final output = await context.read<AppState>().restartService(
        service.unit,
      );
      if (!mounted) return;
      snack(context, output.isEmpty ? L10n.t('svc.restartDone') : output);
      await _load();
    } catch (e) {
      if (!mounted) return;
      snack(context, '${L10n.t('svc.restartFailed')}: ${errText(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dataInfo = context.select<AppState, _DashboardDataInfo>(
      (s) => _DashboardDataInfo(
        profile: s.profile,
        connected: s.isConnected,
        services: s.services,
        dark: s.dark,
      ),
    );
    // Metode state (setDark) dibaca langsung tanpa memicu rebuild layar.
    final state = context.read<AppState>();
    final now = DateTime.now();

    return RefreshIndicator(
      onRefresh: () => _load(),
      color: Glass.ink,
      backgroundColor: Glass.lime,
      child: DashboardView(
        data: DashboardData(
          name: dataInfo.profile?.username ?? 'admin',
          now: now,
          host: _metrics != null && _metrics!.hostname != '—'
              ? _metrics!.hostname
              : (dataInfo.profile?.name ?? dataInfo.profile?.address ?? '—'),
          ip: _metrics?.ip ?? '—',
          connected: dataInfo.connected,
          loading: _loading,
          error: _error,
          metrics: _metrics ?? const ServerMetrics(),
          uptimeText: _liveUptimeSeconds() == null
              ? null
              : Fmt.formatUptime(
                  _liveUptimeSeconds()!,
                  english: L10n.current == AppLanguage.en,
                ),
          probeMs: _probeMs,
          statuses: _statuses,
          services: dataInfo.services,
          english: L10n.current == AppLanguage.en,
        ),
        onRefresh: () => _load(),
        onTerminal: () => Navigator.of(context).pushNamed('/terminal'),
        onReboot: _reboot,
        onBackup: _backup,
        onLogs: () => Navigator.of(context).pushNamed('/ops'),
        onServices: () => Navigator.of(context).pushNamed('/services'),
        onServers: () => Navigator.of(context).pushNamed('/servers'),
        onRestartService: _restartService,
        onToggleTheme: () => state.setDark(!dataInfo.dark),
      ),
    );
  }
}

/// Semua data yang dibutuhkan dashboard, dipisah dari state supaya layar bisa
/// dirender tanpa SSH (mis. untuk pratinjau/golden test).
class DashboardData {
  const DashboardData({
    required this.name,
    required this.now,
    required this.host,
    required this.ip,
    required this.connected,
    required this.loading,
    required this.metrics,
    required this.statuses,
    required this.services,
    required this.english,
    this.uptimeText,
    this.error,
    this.probeMs,
  });

  final String name;
  final DateTime now;
  final String host;
  final String ip;
  final bool connected;
  final bool loading;
  final String? error;
  final ServerMetrics metrics;
  final String? uptimeText;
  final int? probeMs;
  final Map<String, String> statuses;
  final List<ServiceDef> services;
  final bool english;

  int get total => services.length;
  int get active => services.where((s) => statuses[s.unit] == 'active').length;
  ServiceDef? get firstDown {
    for (final service in services) {
      final status = statuses[service.unit];
      if (status != null && status != 'active' && status != 'unknown') {
        return service;
      }
    }
    return null;
  }
}

class DashboardView extends StatelessWidget {
  const DashboardView({
    super.key,
    required this.data,
    required this.onRefresh,
    required this.onTerminal,
    required this.onReboot,
    required this.onBackup,
    required this.onLogs,
    required this.onServices,
    required this.onServers,
    required this.onRestartService,
    required this.onToggleTheme,
  });

  final DashboardData data;
  final Future<void> Function() onRefresh;
  final VoidCallback onTerminal;
  final VoidCallback onReboot;
  final VoidCallback onBackup;
  final VoidCallback onLogs;
  final VoidCallback onServices;
  final VoidCallback onServers;
  final ValueChanged<ServiceDef> onRestartService;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final m = data.metrics;
    final down = data.services
        .where(
          (s) =>
              data.statuses[s.unit] != null &&
              data.statuses[s.unit] != 'active' &&
              data.statuses[s.unit] != 'unknown',
        )
        .length;
    final score = Fmt.health(m, data.active, data.total);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + appDockInset(context)),
      children: [
        _Header(data: data, colors: c, onToggleTheme: onToggleTheme),
        const SizedBox(height: 10),
        _ServerPill(data: data, colors: c, onTap: onServers),
        const SizedBox(height: 14),
        _Hero(data: data, colors: c, score: score, down: down),
        if (data.error != null) ...[
          const SizedBox(height: 10),
          _ErrorCard(message: data.error!, onRetry: onRefresh),
        ],
        const SizedBox(height: 11),
        _MetricRow(data: data, colors: c),
        if (down > 0) ...[
          const SizedBox(height: 10),
          _AlertCard(
            data: data,
            colors: c,
            down: down,
            service: data.firstDown,
            onRestart: () {
              final target = data.firstDown;
              if (target != null) onRestartService(target);
            },
          ),
        ],
        const SizedBox(height: 13),
        _SectionHead(
          title: L10n.t('dash.quickActions'),
          action: L10n.t('dash.all'),
          colors: c,
          onAction: onServices,
        ),
        const SizedBox(height: 7),
        _QuickGrid(
          colors: c,
          onTerminal: onTerminal,
          onReboot: onReboot,
          onBackup: onBackup,
          onLogs: onLogs,
        ),
        const SizedBox(height: 11),
        _ServiceList(data: data, colors: c, onMore: onServices),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.data,
    required this.colors,
    required this.onToggleTheme,
  });

  final DashboardData data;
  final GlassColors colors;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                Fmt.headerDate(data.now, english: data.english),
                style: GlassText.eyebrow(colors.fg2, size: 9.5, spacing: 1.6),
              ),
              const SizedBox(height: 3),
              Text(
                L10n.t('dash.hello', {'name': data.name}),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GlassText.display(
                  27,
                  color: colors.fg,
                  height: 1.08,
                  letterSpacing: -0.7,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onToggleTheme,
          behavior: HitTestBehavior.opaque,
          child: Tooltip(
            message: colors.isDark
                ? L10n.t('dash.lightMode')
                : L10n.t('dash.darkMode'),
            child: GlassPanel(
              blur: 14,
              radius: 14,
              shadow: false,
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                width: 28,
                height: 28,
                child: Image.asset(
                  'assets/icon/cat_foreground.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ServerPill extends StatelessWidget {
  const _ServerPill({
    required this.data,
    required this.colors,
    required this.onTap,
  });

  final DashboardData data;
  final GlassColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final online = data.connected;
    final dotColor = online ? Glass.green : Glass.pink;
    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: GlassPanel(
          blur: 12,
          radius: 999,
          shadow: false,
          padding: const EdgeInsets.fromLTRB(8, 5, 9, 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dotColor,
                  boxShadow: [
                    BoxShadow(
                      color: dotColor.withValues(alpha: 0.18),
                      spreadRadius: 3,
                      blurRadius: 0,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  data.host,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassText.body(
                    11.5,
                    weight: FontWeight.w700,
                    color: colors.fg,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text('·', style: GlassText.body(11, color: colors.fg3)),
              const SizedBox(width: 5),
              Text(
                online
                    ? L10n.t('common.connectedLabel')
                    : L10n.t('common.disconnectedLabel'),
                style: GlassText.body(
                  11.5,
                  weight: FontWeight.w600,
                  color: colors.fg2,
                ),
              ),
              const SizedBox(width: 1),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 15,
                color: colors.fg3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.data,
    required this.colors,
    required this.score,
    required this.down,
  });

  final DashboardData data;
  final GlassColors colors;
  final int score;
  final int down;

  @override
  Widget build(BuildContext context) {
    final m = data.metrics;
    final total = data.total == 0 ? 0 : data.total;
    final active = data.active;
    final ratio = total == 0 ? 0.0 : active / total;
    final healthy = down == 0;

    return GlassPanel(
      blur: 18,
      radius: 24,
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned(
            right: -55,
            top: -75,
            child: IgnorePointer(
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Glass.lime.withValues(alpha: colors.isDark ? 0.20 : 0.42),
                      Glass.lime.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 15, 17, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            L10n.t('dash.healthLabel').toUpperCase(),
                            style: GlassText.eyebrow(
                              colors.fg2,
                              size: 9,
                              spacing: 1.7,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MarkedScore(
                                text: '${data.loading ? '—' : score}',
                                mark: colors.isDark
                                    ? Glass.lime.withValues(alpha: 0.22)
                                    : Glass.lime,
                                style: GlassText.display(
                                  44,
                                  color: colors.fg,
                                  height: 1,
                                  letterSpacing: -2,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 7, left: 1),
                                child: Text(
                                  '/100',
                                  style: GlassText.body(
                                    13.5,
                                    weight: FontWeight.w700,
                                    color: colors.fg2,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            healthy
                                ? L10n.t('dash.normal')
                                : L10n.t('dash.attention', {'n': '$down'}),
                            style: GlassText.body(
                              11.5,
                              weight: FontWeight.w600,
                              color: colors.fg2,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GaugeRing(
                      value: ratio,
                      color: colors.isDark ? Glass.lime : Glass.ink,
                      track: colors.track,
                      size: 72,
                      stroke: 7,
                      center: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            data.loading ? '—' : '$active/$total',
                            style: GlassText.display(
                              14,
                              color: colors.fg,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            L10n.t('dash.services').toUpperCase(),
                            style: GlassText.body(
                              7.5,
                              weight: FontWeight.w700,
                              color: colors.fg2,
                              letterSpacing: 0.9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(height: 1, color: colors.track),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _Stat(
                      value: data.loading
                          ? '…'
                          : data.uptimeText ??
                                Fmt.uptime(m.uptime, english: data.english),
                      label: L10n.t('dash.uptime'),
                      colors: colors,
                    ),
                    _Divider(colors: colors),
                    _Stat(
                      value: data.loading ? '…' : Fmt.load(m.load),
                      label: 'LOAD 1M',
                      colors: colors,
                    ),
                    _Divider(colors: colors),
                    _Stat(
                      value: data.probeMs == null || data.loading
                          ? '…'
                          : '${data.probeMs} ms',
                      label: L10n.t('dash.probe'),
                      colors: colors,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.colors});

  final GlassColors colors;

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 28, color: colors.track);
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.colors});

  final String value;
  final String label;
  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GlassText.display(
              13.5,
              color: colors.fg,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            maxLines: 1,
            style: GlassText.body(
              9,
              weight: FontWeight.w700,
              color: colors.fg3,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.data, required this.colors});

  final DashboardData data;
  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    final m = data.metrics;
    final disk = Fmt.disk(m.diskSummary);
    return Row(
      children: [
        Expanded(
          child: _MetricCard(
            label: L10n.t('dash.cpu'),
            value: data.loading ? '—' : m.cpuPercent.toStringAsFixed(0),
            unit: '%',
            detail: 'load ${Fmt.load(m.load)}',
            progress: m.cpuPercent,
            colors: colors,
            bar: const [Glass.yellow, Color(0xFFFF9F1C)],
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _MetricCard(
            label: L10n.t('dash.memory'),
            value: data.loading ? '—' : m.memPercent.toStringAsFixed(0),
            unit: '%',
            detail: m.memoryText,
            progress: m.memPercent,
            colors: colors,
            bar: const [Glass.mint, Glass.green],
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _MetricCard(
            label: L10n.t('dash.storage'),
            value: data.loading ? '—' : m.diskPercent.toStringAsFixed(0),
            unit: '%',
            detail: disk == null ? m.diskSummary : '${disk.$2} / ${disk.$1}',
            progress: m.diskPercent,
            colors: colors,
            bar: const [Glass.pink, Color(0xFFE0447F)],
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.detail,
    required this.progress,
    required this.colors,
    required this.bar,
  });

  final String label;
  final String value;
  final String unit;
  final String detail;
  final double progress;
  final GlassColors colors;
  final List<Color> bar;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 18,
      shadow: false,
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GlassText.body(
              8.5,
              weight: FontWeight.w700,
              color: colors.fg2,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 1),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: GlassText.display(
                      22,
                      color: colors.fg,
                      height: 1.15,
                      letterSpacing: -0.8,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 1),
                child: Text(
                  unit,
                  style: GlassText.body(
                    10,
                    weight: FontWeight.w700,
                    color: colors.fg3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          GlassBar(value: progress, colors: bar, height: 5),
          const SizedBox(height: 5),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GlassText.body(
              8.5,
              weight: FontWeight.w600,
              color: colors.fg3,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.data,
    required this.colors,
    required this.down,
    required this.service,
    required this.onRestart,
  });

  final DashboardData data;
  final GlassColors colors;
  final int down;
  final ServiceDef? service;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final name = service?.name ?? '—';
    return GlassPanel(
      radius: 17,
      shadow: false,
      tint: Glass.pink,
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
      child: Row(
        children: [
          Container(
            width: 29,
            height: 29,
            decoration: BoxDecoration(
              color: Glass.pink,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: colors.isDark ? Colors.transparent : Glass.ink,
                width: 1.5,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              '!',
              style: GlassText.body(
                14,
                weight: FontWeight.w800,
                color: Glass.ink,
                height: 1,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L10n.t('dash.attention', {'n': '$down'}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassText.body(
                    12,
                    weight: FontWeight.w700,
                    color: colors.fg,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  L10n.t('dash.serviceDown', {'name': name}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassText.body(
                    10,
                    weight: FontWeight.w500,
                    color: colors.isDark ? Glass.fgDark2 : colors.fg2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StickerButton(
            label: L10n.t('dash.restart'),
            color: Glass.lime,
            onTap: onRestart,
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return GlassPanel(
      radius: 16,
      shadow: false,
      tint: Glass.pink,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, size: 18, color: Glass.ink),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: GlassText.body(10.5, color: c.fg, height: 1.4),
            ),
          ),
          IconButton(
            onPressed: onRetry,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.refresh_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _SectionHead extends StatelessWidget {
  const _SectionHead({
    required this.title,
    required this.action,
    required this.colors,
    required this.onAction,
  });

  final String title;
  final String action;
  final GlassColors colors;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
            style: GlassText.display(15, color: colors.fg, letterSpacing: -0.3),
          ),
        ),
        GestureDetector(
          onTap: onAction,
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: Glass.yellow,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: colors.isDark ? Colors.transparent : Glass.ink,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  action,
                  style: GlassText.body(
                    10,
                    weight: FontWeight.w700,
                    color: Glass.ink,
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 11,
                  color: Glass.ink,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickGrid extends StatelessWidget {
  const _QuickGrid({
    required this.colors,
    required this.onTerminal,
    required this.onReboot,
    required this.onBackup,
    required this.onLogs,
  });

  final GlassColors colors;
  final VoidCallback onTerminal;
  final VoidCallback onReboot;
  final VoidCallback onBackup;
  final VoidCallback onLogs;

  @override
  Widget build(BuildContext context) {
    final items = [
      _Quick(
        icon: Icons.terminal_rounded,
        label: L10n.t('dash.terminal'),
        tint: Glass.blue,
        onTap: onTerminal,
      ),
      _Quick(
        icon: Icons.refresh_rounded,
        label: L10n.t('dash.restart'),
        tint: Glass.mint,
        onTap: onReboot,
      ),
      _Quick(
        icon: Icons.storage_rounded,
        label: L10n.t('dash.backupShort'),
        tint: Glass.yellow,
        onTap: onBackup,
      ),
      _Quick(
        icon: Icons.handyman_rounded,
        label: L10n.t('dash.tools'),
        tint: Glass.pink,
        onTap: onLogs,
      ),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _QuickTile(colors: colors, item: items[i]),
          ),
        ],
      ],
    );
  }
}

class _Quick {
  const _Quick({
    required this.icon,
    required this.label,
    required this.tint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color tint;
  final VoidCallback onTap;
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.colors, required this.item});

  final GlassColors colors;
  final _Quick item;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: item.onTap,
      behavior: HitTestBehavior.opaque,
      child: GlassPanel(
        radius: 15,
        shadow: false,
        padding: const EdgeInsets.fromLTRB(5, 8, 5, 7),
        // Stack di GlassPanel melonggarkan lebar anak; paksa penuh supaya
        // ikon dan label benar-benar berada di tengah kartu.
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 27,
                height: 27,
                decoration: BoxDecoration(
                  color: item.tint,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: colors.isDark ? Colors.transparent : Glass.ink,
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  item.icon,
                  size: 14,
                  color: item.tint == Glass.blue ? Colors.white : Glass.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GlassText.body(
                  9.5,
                  weight: FontWeight.w700,
                  color: colors.fg2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceList extends StatelessWidget {
  const _ServiceList({
    required this.data,
    required this.colors,
    required this.onMore,
  });

  final DashboardData data;
  final GlassColors colors;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final services = data.services.take(3).toList();
    return GlassPanel(
      blur: 18,
      radius: 20,
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 9, 13, 7),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    L10n.t('dash.services'),
                    style: GlassText.display(
                      14,
                      color: colors.fg,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                Text(
                  L10n.t('dash.activeCount', {
                    'a': '${data.active}',
                    'b': '${data.total}',
                  }),
                  style: GlassText.body(
                    9.5,
                    weight: FontWeight.w700,
                    color: colors.fg3,
                  ),
                ),
              ],
            ),
          ),
          if (services.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 2, 13, 12),
              child: Text(
                L10n.t('dash.noServices'),
                style: GlassText.body(11, color: colors.fg3),
              ),
            ),
          for (final service in services)
            _ServiceRow(
              service: service,
              status: data.statuses[service.unit] ?? 'unknown',
              colors: colors,
            ),
        ],
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({
    required this.service,
    required this.status,
    required this.colors,
  });

  final ServiceDef service;
  final String status;
  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    final active = status == 'active';
    final known = status != 'unknown' && status.isNotEmpty;
    final tint = !known
        ? colors.fg3
        : active
        ? Glass.mint
        : Glass.pink;
    final label = !known
        ? '—'
        : active
        ? L10n.t('dash.on')
        : L10n.t('dash.off');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.track)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tint,
              border: colors.isDark
                  ? null
                  : Border.all(color: Glass.ink, width: 1.5),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassText.body(
                    11.5,
                    weight: FontWeight.w700,
                    color: colors.fg,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  service.description.isEmpty
                      ? service.unit
                      : service.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassText.body(
                    9,
                    weight: FontWeight.w500,
                    color: colors.fg3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: known ? 0.95 : 0.35),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: colors.isDark ? Colors.transparent : Glass.ink,
                width: 1.5,
              ),
            ),
            child: Text(
              label,
              style: GlassText.body(
                8.5,
                weight: FontWeight.w700,
                color: known ? Glass.ink : colors.fg2,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
