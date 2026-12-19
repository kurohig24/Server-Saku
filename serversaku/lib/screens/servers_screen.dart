import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_dock.dart';
import '../core/glass.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/responsive.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../state/app_state.dart';

class ServersScreen extends StatefulWidget {
  const ServersScreen({super.key});

  @override
  State<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends State<ServersScreen> {
  List<ServerSnapshot> _snapshots = [];
  List<ServerProfile> _profiles = [];
  bool _loading = true;
  String? _error;
  String? _selectedKey;
  final Map<String, List<HealthPoint>> _history = {};
  final Set<String> _historyLoading = {};

  String _keyOf(ServerProfile profile) => '${profile.host}:${profile.port}';

  ServerSnapshot? get _selectedSnapshot {
    for (final snapshot in _snapshots) {
      if (_keyOf(snapshot.profile) == _selectedKey) return snapshot;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      final saved = await state.store.loadProfiles();
      final current = state.profile;
      final profiles = [...saved];
      if (current != null &&
          !profiles.any(
            (p) => p.host == current.host && p.port == current.port,
          )) {
        profiles.add(current);
      }
      if (mounted) setState(() => _profiles = profiles);
      if (profiles.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final snapshots = await state.multi.scan(
        profiles,
        onEach: (snapshot) {
          if (!mounted) return;
          setState(() {
            _snapshots = [..._snapshots, snapshot];
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _snapshots = snapshots;
        _loading = false;
        if (_selectedKey == null ||
            !snapshots.any((s) => _keyOf(s.profile) == _selectedKey)) {
          _selectedKey = snapshots.isEmpty
              ? null
              : _keyOf(snapshots.first.profile);
        }
      });
      final selected = _selectedSnapshot;
      if (selected != null) unawaited(_loadHistory(selected.profile));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errText(e);
        _loading = false;
      });
    }
  }

  Future<void> _loadHistory(ServerProfile profile) async {
    final key = _keyOf(profile);
    if (_historyLoading.contains(key)) return;
    _historyLoading.add(key);
    try {
      final points = await context.read<AppState>().store.loadHealth(key);
      if (!mounted) return;
      setState(() => _history[key] = points);
    } catch (_) {
      // Riwayat opsional; kegagalan tidak boleh menggagalkan layar.
    } finally {
      _historyLoading.remove(key);
    }
  }

  void _selectSnapshot(ServerSnapshot snapshot) {
    setState(() => _selectedKey = _keyOf(snapshot.profile));
    unawaited(_loadHistory(snapshot.profile));
  }

  double get _avgCpu {
    final online = _snapshots.where((s) => s.online).toList();
    if (online.isEmpty) return 0;
    return online.map((s) => s.metrics!.cpuPercent).reduce((a, b) => a + b) /
        online.length;
  }

  double get _avgDisk {
    final online = _snapshots.where((s) => s.online).toList();
    if (online.isEmpty) return 0;
    return online.map((s) => s.metrics!.diskPercent).reduce((a, b) => a + b) /
        online.length;
  }

  int get _memUsed => _snapshots
      .where((s) => s.online)
      .fold(0, (sum, s) => sum + s.metrics!.memUsedMb);

  int get _memTotal => _snapshots
      .where((s) => s.online)
      .fold(0, (sum, s) => sum + s.metrics!.memTotalMb);

  String _gb(int mb) =>
      mb >= 1024 ? '${(mb / 1024).toStringAsFixed(1)} GB' : '$mb MB';

  Future<void> _showHistory(ServerProfile profile) async {
    final state = context.read<AppState>();
    final key = '${profile.host}:${profile.port}';
    final points = await state.store.loadHealth(key);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(profile.name, style: ctx.theme.textTheme.titleLarge),
            Text(
              '${L10n.t('multi.history')} • ${profile.address}',
              style: ctx.theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (points.length < 2)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  L10n.current == AppLanguage.id
                      ? 'Belum cukup data. Buka dashboard beberapa kali untuk membentuk grafik.'
                      : 'Not enough data yet. Open the dashboard a few times to build the chart.',
                  style: ctx.theme.textTheme.bodyMedium,
                ),
              )
            else
              SizedBox(
                height: 190,
                width: double.infinity,
                child: CustomPaint(painter: HealthChartPainter(points)),
              ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _legend(Palette.tangerine, 'CPU'),
                _legend(Palette.pine, L10n.t('dash.memory')),
                _legend(const Color(0xFF6C63A8), L10n.t('dash.storage')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 11)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<ServerSnapshot>>{};
    for (final snapshot in _snapshots) {
      groups.putIfAbsent(snapshot.profile.group, () => []).add(snapshot);
    }
    final online = _snapshots.where((s) => s.online).length;
    return GlassScaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: _loading ? null : _scan,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final expanded = constraints.maxWidth >= SakuBreakpoints.expanded;
          final list = RefreshIndicator(
            onRefresh: _scan,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                expanded ? 10 : 20,
                40 + (expanded ? 0 : appDockInset(context)),
              ),
              children: [
                PageHeader(
                  eyebrow: 'multi-server',
                  icon: Icons.dns_rounded,
                  title: L10n.t('multi.title'),
                  subtitle: L10n.t('multi.subtitle'),
                ),
                const SizedBox(height: 16),
                GradientCard(
                  gradient: LinearGradient(
                    colors: context.isDark
                        ? [const Color(0xFF202B4A), Glass.navy]
                        : [const Color(0xFF1B2338), Glass.ink],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.dns_rounded,
                        color: Glass.lime,
                        size: 30,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              L10n.current == AppLanguage.id
                                  ? '$online dari ${_snapshots.length} server online'
                                  : '$online of ${_snapshots.length} servers online',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _loading
                                  ? L10n.t('multi.scanning')
                                  : (_profiles.isEmpty
                                        ? L10n.t('multi.noProfiles')
                                        : '${_profiles.length} profil'),
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      if (_loading)
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Glass.lime,
                          ),
                        ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Palette.rose)),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _AggregateCard(
                        label: L10n.t('multi.totalCpu'),
                        value: '${_avgCpu.toStringAsFixed(0)}%',
                        icon: Icons.memory_rounded,
                        color: Palette.tangerine,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _AggregateCard(
                        label: L10n.t('multi.totalMem'),
                        value: _memTotal > 0
                            ? '${_gb(_memUsed)} / ${_gb(_memTotal)}'
                            : '—',
                        icon: Icons.data_usage_rounded,
                        color: Palette.pine,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _AggregateCard(
                        label: L10n.t('multi.totalDisk'),
                        value: '${_avgDisk.toStringAsFixed(0)}%',
                        icon: Icons.sd_storage_rounded,
                        color: const Color(0xFF6C63A8),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (_snapshots.isEmpty && !_loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 30),
                    child: Center(
                      child: Text(
                        L10n.t('multi.noProfiles'),
                        style: context.theme.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                for (final entry in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10, top: 6),
                    child: Text(
                      L10n.t('multi.group', {'name': entry.key}),
                      style: context.theme.textTheme.titleMedium,
                    ),
                  ),
                  for (final snapshot in entry.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ServerCard(
                        snapshot: snapshot,
                        selected:
                            expanded &&
                            _selectedKey == _keyOf(snapshot.profile),
                        onTap: () => expanded
                            ? _selectSnapshot(snapshot)
                            : _showHistory(snapshot.profile),
                      ),
                    ),
                ],
              ],
            ),
          );
          if (!expanded) return list;
          final selected = _selectedSnapshot;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: list),
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 16, 20, 20),
                  child: selected == null
                      ? SoftCard(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              L10n.t('multi.selectHint'),
                              textAlign: TextAlign.center,
                              style: context.theme.textTheme.bodyMedium,
                            ),
                          ),
                        )
                      : _ServerDetail(
                          key: ValueKey(_keyOf(selected.profile)),
                          snapshot: selected,
                          history:
                              _history[_keyOf(selected.profile)] ?? const [],
                          onRefresh: () => _loadHistory(selected.profile),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Panel detail di sisi kanan pada layar tablet/desktop: metrik lengkap,
/// grafik riwayat, dan tombol untuk memuat ulang riwayat.
class _ServerDetail extends StatelessWidget {
  const _ServerDetail({
    super.key,
    required this.snapshot,
    required this.history,
    required this.onRefresh,
  });

  final ServerSnapshot snapshot;
  final List<HealthPoint> history;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final metrics = snapshot.metrics;
    return SingleChildScrollView(
      child: SoftCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(
                  icon: Icons.dns_rounded,
                  color: snapshot.online ? Palette.pine : Palette.rose,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        snapshot.profile.name,
                        style: context.theme.textTheme.titleLarge,
                      ),
                      Text(
                        '${snapshot.profile.username}@${snapshot.profile.address}',
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusPill(snapshot.online ? 'active' : 'down'),
              ],
            ),
            if (snapshot.profile.group.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                L10n.t('multi.group', {'name': snapshot.profile.group}),
                style: context.theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 18),
            if (metrics != null) ...[
              _DetailBar(
                label: L10n.t('dash.cpu'),
                value: metrics.cpuPercent,
                color: Palette.tangerine,
              ),
              const SizedBox(height: 10),
              _DetailBar(
                label: L10n.t('dash.memory'),
                value: metrics.memPercent,
                color: Palette.pine,
              ),
              const SizedBox(height: 10),
              _DetailBar(
                label: L10n.t('dash.storage'),
                value: metrics.diskPercent,
                color: const Color(0xFF6C63A8),
              ),
              const SizedBox(height: 12),
              Text(
                '${metrics.hostname} • ${metrics.uptime}',
                style: context.theme.textTheme.bodySmall,
              ),
            ] else
              Text(
                snapshot.error ?? L10n.t('multi.never'),
                style: context.theme.textTheme.bodySmall?.copyWith(
                  color: Palette.rose,
                ),
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    L10n.t('multi.history'),
                    style: context.theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: L10n.t('common.refresh'),
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (history.length < 2)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  L10n.current == AppLanguage.id
                      ? 'Belum cukup data. Buka dashboard beberapa kali untuk membentuk grafik.'
                      : 'Not enough data yet. Open the dashboard a few times to build the chart.',
                  style: context.theme.textTheme.bodyMedium,
                ),
              )
            else
              SizedBox(
                height: 190,
                width: double.infinity,
                child: CustomPaint(painter: HealthChartPainter(history)),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _legend(Palette.tangerine, 'CPU'),
                _legend(Palette.pine, L10n.t('dash.memory')),
                _legend(const Color(0xFF6C63A8), L10n.t('dash.storage')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 11)),
    ],
  );
}

class _DetailBar extends StatelessWidget {
  const _DetailBar({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: context.theme.textTheme.bodySmall),
            ),
            Text(
              '${value.toStringAsFixed(0)}%',
              style: context.theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        MeterBar(value, color),
      ],
    );
  }
}

class _AggregateCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _AggregateCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 8),
          Text(label, style: context.theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}

class _ServerCard extends StatelessWidget {
  final ServerSnapshot snapshot;
  final VoidCallback onTap;
  final bool selected;

  const _ServerCard({
    required this.snapshot,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final metrics = snapshot.metrics;
    return SoftCard(
      onTap: onTap,
      selected: selected,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: (snapshot.online ? Palette.pine : Palette.rose)
                    .withValues(alpha: 0.16),
                child: Icon(
                  Icons.dns_rounded,
                  size: 20,
                  color: snapshot.online ? Palette.pine : Palette.rose,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      snapshot.profile.name,
                      style: context.theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${snapshot.profile.username}@${snapshot.profile.address}',
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusPill(snapshot.online ? 'active' : 'down'),
            ],
          ),
          const SizedBox(height: 12),
          if (metrics != null) ...[
            _bar(
              context,
              L10n.t('dash.cpu'),
              metrics.cpuPercent,
              Palette.tangerine,
            ),
            const SizedBox(height: 8),
            _bar(
              context,
              L10n.t('dash.memory'),
              metrics.memPercent,
              Palette.pine,
            ),
            const SizedBox(height: 8),
            _bar(
              context,
              L10n.t('dash.storage'),
              metrics.diskPercent,
              const Color(0xFF6C63A8),
            ),
            const SizedBox(height: 10),
            Text(
              '${metrics.hostname} • ${metrics.uptime}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.theme.textTheme.bodySmall,
            ),
          ] else
            Text(
              snapshot.error ?? L10n.t('multi.never'),
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: Palette.rose,
              ),
            ),
        ],
      ),
    );
  }

  Widget _bar(BuildContext context, String label, double value, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 82,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.bodySmall,
          ),
        ),
        Expanded(child: MeterBar(value, color)),
        const SizedBox(width: 8),
        SizedBox(
          width: 34,
          child: Text(
            '${value.toStringAsFixed(0)}%',
            textAlign: TextAlign.right,
            style: context.theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class HealthChartPainter extends CustomPainter {
  final List<HealthPoint> points;

  HealthChartPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0x11000000);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      bg,
    );
    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = const Color(0x22000000)
          ..strokeWidth = 1,
      );
    }
    if (points.length < 2) return;
    final maxPoints = points.length;
    void drawLine(double Function(HealthPoint) value, Color color) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      final path = Path();
      for (var i = 0; i < maxPoints; i++) {
        final x = size.width * i / (maxPoints - 1);
        final y = size.height * (1 - value(points[i]).clamp(0, 100) / 100);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }

    drawLine((p) => p.cpu, Palette.tangerine);
    drawLine((p) => p.mem, Palette.pine);
    drawLine((p) => p.disk, const Color(0xFF6C63A8));
    final last = points.last;
    final x = size.width;
    final y = size.height * (1 - last.cpu.clamp(0, 100) / 100);
    canvas.drawCircle(Offset(x, y), 3.5, Paint()..color = Palette.tangerine);
  }

  @override
  bool shouldRepaint(covariant HealthChartPainter old) =>
      old.points.length != points.length ||
      (points.isNotEmpty &&
          old.points.isNotEmpty &&
          old.points.last != points.last);
}
