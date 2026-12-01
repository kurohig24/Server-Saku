import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../state/app_state.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  ServerMetrics? _metrics;
  Map<String, String> _statuses = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool retried = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      final metrics = await state.probe.metrics();
      final statuses = await state.probe.serviceStatuses(state.services);
      await state.recordHealth(metrics);
      await state.refreshWidget(metrics: metrics);
      if (!mounted) return;
      setState(() {
        _metrics = metrics;
        _statuses = statuses;
        _loading = false;
      });
    } catch (e) {
      if (!retried) {
        final reconnected = await state.reconnect();
        if (reconnected && mounted) {
          await _load(retried: true);
          return;
        }
      }
      if (!mounted) return;
      setState(() {
        _error = 'Gagal mengambil data: $e';
        _loading = false;
      });
    }
  }

  Future<void> _backup() async {
    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(L10n.t('dash.backupTitle')),
        content: Text(L10n.t('dash.backupBody')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(L10n.t('common.cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(L10n.t('common.run'))),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final output = await context.read<AppState>().ssh.run(
            'bash /root/scripts/backup-db.sh 2>&1',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            output.isEmpty ? 'Backup selesai.' : output.substring(0, output.length.clamp(0, 200)),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Backup gagal: $e')));
    }
  }

  Future<void> _reboot() async {
    HapticFeedback.heavyImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(L10n.t('dash.restartTitle')),
        content: Text(L10n.t('dash.restartBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.rose),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L10n.t('dash.restartConfirm')),
          ),
        ],
      ),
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final metrics = _metrics ?? const ServerMetrics();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => _load(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Palette.tangerine.withValues(alpha: 0.18),
                  child: const Icon(Icons.dns_rounded, color: Palette.tangerineDeep),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        L10n.t('dash.hello',
                            {'name': state.profile?.username ?? 'admin'}),
                        style: context.theme.textTheme.titleMedium,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: state.isConnected ? Palette.pine : Palette.rose,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${state.profile?.address ?? '—'} '
                            '${state.isConnected ? L10n.t('common.connected') : L10n.t('common.disconnected')}',
                            style: context.theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: state.dark
                      ? L10n.t('dash.lightMode')
                      : L10n.t('dash.darkMode'),
                  onPressed: () => state.setDark(!state.dark),
                  icon: Icon(state.dark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _HeroCard(metrics: metrics, loading: _loading),
            if (_error != null) ...[
              const SizedBox(height: 14),
              SoftCard(
                color: Palette.rose.withValues(alpha: 0.12),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Palette.rose),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!)),
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed: _load,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            SectionHeader(
              title: L10n.t('dash.health'),
              subtitle: L10n.t('dash.healthSub'),
              action: IconButton(
                tooltip: L10n.t('common.refresh'),
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _MetricCard(
                  icon: Icons.memory_rounded,
                  label: L10n.t('dash.cpu'),
                  value: _loading ? '…' : '${metrics.cpuPercent.toStringAsFixed(0)}%',
                  detail: metrics.load,
                  progress: metrics.cpuPercent,
                  color: Palette.tangerine,
                ),
                _MetricCard(
                  icon: Icons.data_usage_rounded,
                  label: L10n.t('dash.memory'),
                  value: _loading ? '…' : metrics.memoryText,
                  detail:
                      '${metrics.memPercent.toStringAsFixed(0)}% ${L10n.t('dash.used')}',
                  progress: metrics.memPercent,
                  color: Palette.pine,
                ),
                _MetricCard(
                  icon: Icons.sd_storage_rounded,
                  label: L10n.t('dash.storage'),
                  value: _loading ? '…' : '${metrics.diskPercent.toStringAsFixed(0)}%',
                  detail: metrics.diskSummary == '—' ? 'Root filesystem' : metrics.diskSummary,
                  progress: metrics.diskPercent,
                  color: const Color(0xFF6C63A8),
                ),
                _MetricCard(
                  icon: Icons.schedule_rounded,
                  label: L10n.t('dash.uptime'),
                  value: _loading ? '…' : metrics.uptime,
                  detail: metrics.os,
                  progress: null,
                  color: Palette.tangerineDeep,
                ),
              ],
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: L10n.t('dash.quickActions'),
              subtitle: L10n.t('dash.quickSub'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.terminal_rounded,
                    label: L10n.t('dash.terminal'),
                    onTap: () => Navigator.of(context).pushNamed('/terminal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.restart_alt_rounded,
                    label: L10n.t('dash.restart'),
                    color: Palette.rose,
                    onTap: _reboot,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SoftCard(
              onTap: _backup,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Palette.pine.withValues(alpha: 0.14),
                    child: const Icon(Icons.backup_rounded, color: Palette.pine),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(L10n.t('dash.backup'),
                            style: context.theme.textTheme.bodyLarge),
                        Text(L10n.t('dash.backupSub'),
                            style: context.theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SoftCard(
              onTap: () => Navigator.of(context).pushNamed('/ops'),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const IconBadge(
                    icon: Icons.monitor_heart_rounded,
                    color: Palette.sky,
                    size: 42,
                    radius: 14,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(L10n.t('ops.title'),
                            style: context.theme.textTheme.bodyLarge),
                        Text(L10n.t('ops.subtitle'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Palette.sky.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'log • docker • ps',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Palette.sky,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SoftCard(
              onTap: () => Navigator.of(context).pushNamed('/servers'),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Palette.tangerine.withValues(alpha: 0.16),
                    child: const Icon(Icons.dns_rounded,
                        color: Palette.tangerineDeep),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(L10n.t('dash.allServers'),
                            style: context.theme.textTheme.bodyLarge),
                        Text(L10n.t('dash.allServersSub'),
                            style: context.theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
                title: L10n.t('dash.services'),
                subtitle: L10n.t('dash.servicesSub')),
            const SizedBox(height: 12),
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  for (final service in state.services.take(4))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: Palette.tangerine.withValues(alpha: 0.14),
                        child: Icon(iconFor(service.iconKey),
                            size: 20, color: Palette.tangerineDeep),
                      ),
                      title: Text(service.name,
                          style: context.theme.textTheme.bodyLarge),
                      trailing: _loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : StatusPill(_statuses[service.unit] ?? 'unknown'),
                    ),
                  if (state.services.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada layanan. Tambahkan di Pengaturan.'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final ServerMetrics metrics;
  final bool loading;

  const _HeroCard({required this.metrics, required this.loading});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
          decoration: BoxDecoration(
            gradient: Palette.brandGradient,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Palette.themePreset.accentDeep.withValues(alpha: 0.30),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.circle, size: 8, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(L10n.t('common.connected'),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12)),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.dns_rounded, color: Colors.white70, size: 28),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                metrics.hostname,
                style: GoogleFonts.baloo2(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${metrics.ip}  •  ${metrics.os}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: -6,
          bottom: -16,
          child: IgnorePointer(
            child: Image.asset(
              'assets/icon/cat.png',
              width: 116,
              height: 116,
              opacity: const AlwaysStoppedAnimation(0.24),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: GridTexture(color: Colors.white.withValues(alpha: 0.13)),
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final double? progress;
  final Color color;

  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 12),
          Text(label, style: context.theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.titleLarge?.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 10),
          if (progress != null) MeterBar(progress!, color),
          const SizedBox(height: 8),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Palette.tangerine;
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
      child: Row(
        children: [
          Icon(icon, color: tint),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, style: context.theme.textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}
