import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services/platform_service.dart';
import '../../state/app_state.dart';
import '../../core/confirm.dart';

class WidgetSettingsScreen extends StatefulWidget {
  const WidgetSettingsScreen({super.key});

  @override
  State<WidgetSettingsScreen> createState() => _WidgetSettingsScreenState();
}

class _WidgetSettingsScreenState extends State<WidgetSettingsScreen> {
  HealthPoint? _lastPoint;
  bool _tileSupported = false;
  bool _tileAdded = false;
  bool _tileBusy = false;

  @override
  void initState() {
    super.initState();
    _loadLast();
    _loadTile();
  }

  Future<void> _loadTile() async {
    final supported = await PlatformService.isTileSupported();
    final added = await PlatformService.isTileAdded();
    if (!mounted) return;
    setState(() {
      _tileSupported = supported;
      _tileAdded = added;
    });
  }

  Future<void> _addTile() async {
    setState(() => _tileBusy = true);
    final result = await PlatformService.requestAddTile();
    if (!mounted) return;
    setState(() => _tileBusy = false);
    switch (result) {
      case 'added':
      case 'already':
        setState(() => _tileAdded = true);
        _toast(L10n.t('widgetSettings.requestTileDone'));
      case 'unsupported':
        _toast(L10n.t('widgetSettings.requestTileUnsupported'));
      case 'not_added':
        _toast(L10n.t('widgetSettings.tileInactive'));
      default:
        _toast(L10n.t('widgetSettings.requestTileUnsupported'));
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    snack(context, message);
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
    return GlassScaffold(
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
            uptime: state.lastMetrics == null
                ? '—'
                : Fmt.uptime(
                    state.lastMetrics!.uptime,
                    english: L10n.current == AppLanguage.en,
                  ),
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
          SectionHeader(
            title: L10n.t('widgetSettings.tile'),
            subtitle: L10n.t('widgetSettings.tileSub'),
          ),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: Palette.brandGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.tune_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            L10n.t('widgetSettings.tileStatus'),
                            style: context.theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: _tileAdded
                                      ? Palette.pine
                                      : context.textSoft,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _tileAdded
                                    ? L10n.t('widgetSettings.tileActive')
                                    : L10n.t('widgetSettings.tileInactive'),
                                style: context.theme.textTheme.bodyLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: _tileAdded
                                          ? Palette.pine
                                          : context.textSoft,
                                    ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  L10n.t('widgetSettings.tileHint'),
                  style: context.theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _tileBusy ? null : _addTile,
                    icon: _tileBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.add_to_home_screen_rounded,
                            size: 19,
                          ),
                    label: Text(L10n.t('widgetSettings.requestTile')),
                  ),
                ),
                if (!_tileSupported) ...[
                  const SizedBox(height: 8),
                  Text(
                    L10n.t('widgetSettings.requestTileUnsupported'),
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: context.textSoft,
                      fontSize: 10.5,
                    ),
                  ),
                ],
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
    required this.uptime,
    required this.nextBackup,
  });

  final String name;
  final String host;
  final bool online;
  final HealthPoint? point;
  final String uptime;
  final String nextBackup;

  @override
  Widget build(BuildContext context) {
    final onlineBg = online ? const Color(0xFFDFF4E7) : const Color(0xFFFFE3E1);
    final onlineFg = online ? const Color(0xFF1E7A36) : const Color(0xFFA32C2C);
    final statusText = online
        ? L10n.t('common.online')
        : L10n.t('common.offline');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFDF8), Color(0xFFFFF0DE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE9D8C1)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x269A6A3D),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFDF8),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEFE1CD)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  'assets/icon/cat.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.pets_rounded,
                    size: 20,
                    color: Palette.tangerineDeep,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF1A1817),
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      host,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8A7A68),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: onlineBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: onlineFg,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusText,
                      style: TextStyle(
                        color: onlineFg,
                        fontWeight: FontWeight.w800,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _PreviewMetric(
                  label: L10n.t('widgetSettings.cpu'),
                  value: point?.cpu ?? 0,
                  background: const Color(0xFFFFE7D2),
                  border: const Color(0xFFF3CFAE),
                  labelColor: const Color(0xFF9A5A2E),
                  bar: const Color(0xFFF08A3C),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _PreviewMetric(
                  label: L10n.t('widgetSettings.mem'),
                  value: point?.mem ?? 0,
                  background: const Color(0xFFDFF4E7),
                  border: const Color(0xFFBFE3CE),
                  labelColor: const Color(0xFF2E6B36),
                  bar: const Color(0xFF2F9D74),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _PreviewMetric(
                  label: L10n.t('widgetSettings.disk'),
                  value: point?.disk ?? 0,
                  background: const Color(0xFFE6EBFF),
                  border: const Color(0xFFCBD6FB),
                  labelColor: const Color(0xFF3B5C91),
                  bar: const Color(0xFF5B7CFF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Flexible(
                child: _PreviewChip(
                  text: '${L10n.t('widgetSettings.uptime')} $uptime',
                  background: const Color(0xFFFFFDF9),
                  border: const Color(0xFFEFE1CD),
                  foreground: const Color(0xFF6A4A2E),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  L10n.t('widgetSettings.updatedNow'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF8E7B66),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: _PreviewChip(
                  text: L10n.t('widgetSettings.backupAt', {'time': nextBackup}),
                  background: const Color(0xFFFFF2CF),
                  border: const Color(0xFFF2DEA6),
                  foreground: const Color(0xFF7A5B10),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewMetric extends StatelessWidget {
  const _PreviewMetric({
    required this.label,
    required this.value,
    required this.background,
    required this.border,
    required this.labelColor,
    required this.bar,
  });

  final String label;
  final double value;
  final Color background;
  final Color border;
  final Color labelColor;
  final Color bar;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 100.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: labelColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 8.5,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '${clamped.round()}%',
                style: const TextStyle(
                  color: Color(0xFF1A1817),
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: clamped / 100,
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.65),
              color: bar,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewChip extends StatelessWidget {
  const _PreviewChip({
    required this.text,
    required this.background,
    required this.border,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color border;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: foreground,
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
