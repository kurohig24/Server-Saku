import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

class WidgetSettingsScreen extends StatefulWidget {
  const WidgetSettingsScreen({super.key});

  @override
  State<WidgetSettingsScreen> createState() => _WidgetSettingsScreenState();
}

class _WidgetSettingsScreenState extends State<WidgetSettingsScreen> {
  HealthPoint? _lastPoint;

  @override
  void initState() {
    super.initState();
    _loadLast();
  }

  Future<void> _loadLast() async {
    final state = context.read<AppState>();
    final key = state.serverKey;
    if (key == null) return;
    final points = await state.store.loadHealth(key);
    if (!mounted) return;
    setState(() => _lastPoint = points.isEmpty ? null : points.last);
  }

  Future<void> _pickServer() async {
    final state = context.read<AppState>();
    final profiles = await state.store.loadProfiles();
    if (!mounted) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: ctx.surface,
        title: Text(L10n.t('widgetSettings.server')),
        children: [
          RadioListTile<String>(
            value: '',
            groupValue: state.widgetHost ?? '',
            title: Text(L10n.t('settings.activeServer')),
            onChanged: (value) => Navigator.pop(ctx, value),
          ),
          for (final profile in profiles)
            RadioListTile<String>(
              value: profile.host,
              groupValue: state.widgetHost ?? '',
              title: Text(profile.name),
              subtitle: Text(profile.address),
              onChanged: (value) => Navigator.pop(ctx, value),
            ),
        ],
      ),
    );
    if (picked != null) {
      await state.setWidgetHost(picked.isEmpty ? null : picked);
    }
  }

  String _serverName(AppState state) {
    if (state.widgetHost == null) return state.profile?.name ?? 'ServerSaku';
    return state.widgetHost!;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(L10n.t('widgetSettings.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          SectionHeader(
            title: L10n.t('widgetSettings.preview'),
            subtitle: L10n.t('widgetSettings.hint'),
          ),
          const SizedBox(height: 8),
          _WidgetPreview(
            name: _serverName(state),
            host: state.profile?.address ?? '-',
            online: state.isConnected,
            point: _lastPoint,
            nextBackup:
                '${state.backupHour.toString().padLeft(2, '0')}:${state.backupMinute.toString().padLeft(2, '0')}',
          ),
          const SizedBox(height: 12),
          SoftCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L10n.t('widgetSettings.variants'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  L10n.t('widgetSettings.variantsSub'),
                  style: context.theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.dns_rounded, color: Palette.pine),
              title: Text(L10n.t('widgetSettings.server')),
              subtitle: Text(
                state.widgetHost ?? L10n.t('settings.activeServer'),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _pickServer,
            ),
          ),
          const SizedBox(height: 16),
          SectionHeader(
            title: L10n.t('widgetSettings.interval'),
            subtitle: L10n.t('widgetSettings.intervalSub'),
          ),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                for (final minutes in const [1, 2, 5, 15])
                  RadioListTile<int>(
                    contentPadding: EdgeInsets.zero,
                    value: minutes,
                    groupValue: state.widgetIntervalMinutes,
                    title: Text(
                      L10n.t('common.minutes', {'value': '$minutes'}),
                    ),
                    onChanged: (value) {
                      if (value != null) state.setWidgetInterval(value);
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({
    required this.name,
    required this.host,
    required this.online,
    required this.point,
    required this.nextBackup,
  });

  final String name;
  final String host;
  final bool online;
  final HealthPoint? point;
  final String nextBackup;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0B4E78),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Palette.neoBorder, width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: Palette.neoBorder,
            offset: Offset(5, 5),
            blurRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Palette.cream,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: online
                      ? Palette.neoGreen
                      : Palette.neoYellow.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  online ? 'Online' : 'Offline',
                  style: const TextStyle(
                    color: Palette.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            host,
            style: const TextStyle(color: Color(0xFFB8D8EA), fontSize: 11),
          ),
          const SizedBox(height: 12),
          _PreviewBar(
            label: L10n.t('widgetSettings.cpu'),
            value: point?.cpu ?? 0,
            color: Palette.neoYellow,
          ),
          const SizedBox(height: 6),
          _PreviewBar(
            label: L10n.t('widgetSettings.mem'),
            value: point?.mem ?? 0,
            color: Palette.neoGreen,
          ),
          const SizedBox(height: 6),
          _PreviewBar(
            label: L10n.t('widgetSettings.disk'),
            value: point?.disk ?? 0,
            color: Palette.neoPink,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.schedule_rounded,
                  size: 13, color: Color(0xFFB8D8EA)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  L10n.t('dash.nextBackup') + ': $nextBackup',
                  style: const TextStyle(
                      color: Color(0xFFB8D8EA), fontSize: 10),
                ),
              ),
              if (point != null)
                Text(
                  '${point!.cpu.toStringAsFixed(0)}% • '
                  '${point!.mem.toStringAsFixed(0)}% • '
                  '${point!.disk.toStringAsFixed(0)}%',
                  style: const TextStyle(
                      color: Color(0xFFB8D8EA), fontSize: 10),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewBar extends StatelessWidget {
  const _PreviewBar({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 52,
          child: Text(
            label,
            style: const TextStyle(color: Palette.cream, fontSize: 10.5),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (value / 100).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: Colors.white24,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 34,
          child: Text(
            '${value.toStringAsFixed(0)}%',
            textAlign: TextAlign.right,
            style: const TextStyle(color: Palette.cream, fontSize: 10),
          ),
        ),
      ],
    );
  }
}
