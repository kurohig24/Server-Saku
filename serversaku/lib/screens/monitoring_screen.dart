import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../state/app_state.dart';
import '../core/confirm.dart';

class MonitoringScreen extends StatelessWidget {
  const MonitoringScreen({super.key});

  static const _intervals = [1, 2, 5, 10, 15, 30, 60];

  @override
  Widget build(BuildContext context) {
    // Rebuild hanya saat nilai monitoring/alert berubah.
    final prefs = context.select<AppState, _MonitorPrefs>(
      (s) => _MonitorPrefs(
        monitorEnabled: s.monitorEnabled,
        monitorIntervalMinutes: s.monitorIntervalMinutes,
        cpuThreshold: s.cpuThreshold,
        diskThreshold: s.diskThreshold,
        memThreshold: s.memThreshold,
        alertSsl: s.alertSsl,
        alertService: s.alertService,
        quietStart: s.quietStart,
        quietEnd: s.quietEnd,
        mutedServices: s.mutedServices,
        alertSnoozes: s.alertSnoozes,
      ),
    );
    // Metode state (setMonitorPrefs, unmuteService, …) dibaca langsung.
    final state = context.read<AppState>();
    return GlassScaffold(
      appBar: AppBar(title: const Text('Monitoring latar belakang')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                IconBadge(
                  icon: Icons.monitor_heart_rounded,
                  color: prefs.monitorEnabled ? Palette.pine : Palette.inkSoft,
                  size: 48,
                  radius: 16,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prefs.monitorEnabled
                            ? 'Monitoring aktif'
                            : 'Monitoring nonaktif',
                        style: context.theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Alert dicek setiap ${prefs.monitorIntervalMinutes} menit '
                        'selama foreground service berjalan.',
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: prefs.monitorEnabled,
                  onChanged: (value) => state.setMonitorPrefs(enabled: value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: 'Interval pemeriksaan',
            subtitle: 'Semakin pendek, semakin cepat alert tetapi lebih boros.',
          ),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in _intervals)
                  FilterPill(
                    label: '$minutes m',
                    active: prefs.monitorIntervalMinutes == minutes,
                    onTap: () => state.setMonitorPrefs(interval: minutes),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: 'Ambang alert',
            subtitle: 'Notifikasi dikirim saat pemakaian melewati batas ini.',
          ),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                _ThresholdRow(
                  label: 'CPU',
                  value: prefs.cpuThreshold,
                  color: Palette.tangerine,
                  onChanged: (value) => state.setMonitorPrefs(cpu: value),
                ),
                const Divider(height: 20),
                _ThresholdRow(
                  label: 'Disk',
                  value: prefs.diskThreshold,
                  color: Palette.lavender,
                  onChanged: (value) => state.setMonitorPrefs(disk: value),
                ),
                const Divider(height: 20),
                _ThresholdRow(
                  label: 'Memori',
                  value: prefs.memThreshold,
                  color: Palette.pine,
                  onChanged: (value) => state.setMonitorPrefs(memory: value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(
                    Icons.verified_user_rounded,
                    color: Palette.sky,
                  ),
                  title: const Text('Alert sertifikat SSL'),
                  subtitle: const Text(
                    'Cek domain tersimpan dan beri tahu sebelum kedaluwarsa.',
                  ),
                  value: prefs.alertSsl,
                  onChanged: (value) => state.setMonitorPrefs(ssl: value),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(
                    Icons.power_settings_new_rounded,
                    color: Palette.rose,
                  ),
                  title: Text(L10n.t('notifSettings.service')),
                  subtitle: Text(L10n.t('notifSettings.serviceSub')),
                  value: prefs.alertService,
                  onChanged: (value) => state.setAlertPrefs(service: value),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.bedtime_rounded,
                    color: Palette.pine,
                  ),
                  title: Text(L10n.t('notifSettings.quiet')),
                  subtitle: Text(
                    '${prefs.quietStart.toString().padLeft(2, '0')}:00 – '
                    '${prefs.quietEnd.toString().padLeft(2, '0')}:00',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(
                    context,
                  ).pushNamed('/settings/notifications'),
                ),
              ],
            ),
          ),
          if (prefs.mutedServices.isNotEmpty ||
              prefs.alertSnoozes.isNotEmpty) ...[
            const SizedBox(height: 18),
            SectionHeader(
              title: 'Alert dibisukan',
              subtitle: 'Aktifkan lagi kapan saja. Snooze berakhir otomatis.',
            ),
            const SizedBox(height: 8),
            SoftCard(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final unit in prefs.mutedServices)
                    _DismissChip(
                      label: unit,
                      icon: Icons.notifications_off_rounded,
                      color: Palette.rose,
                      onDeleted: () => state.unmuteService(unit),
                    ),
                  for (final entry in prefs.alertSnoozes.entries)
                    _DismissChip(
                      label: '${entry.key} • ${_clock(entry.value)}',
                      icon: Icons.snooze_rounded,
                      color: Palette.tangerineDeep,
                      onDeleted: () => state.clearAlertSnooze(entry.key),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              await state.sendTestNotification();
              if (!context.mounted) return;
              snack(context, 'Notifikasi uji dikirim.');
            },
            icon: const Icon(Icons.notifications_active_rounded),
            label: const Text('Kirim notifikasi uji'),
          ),
          const SizedBox(height: 16),
          SoftCard(
            padding: const EdgeInsets.all(14),
            color: Palette.sky.withValues(alpha: 0.10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: Palette.sky,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Monitoring memakai foreground service Android. Selama '
                    'service hidup, timer SSH tetap berjalan meski aplikasi '
                    'di latar belakang. Kalau sistem menghentikan proses, '
                    'buka aplikasi lagi untuk melanjutkan.',
                    style: context.theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Field yang dibutuhkan monitoring screen dari AppState; memilih field
/// ini memaksa rebuild hanya saat nilai berubah.
class _MonitorPrefs {
  const _MonitorPrefs({
    required this.monitorEnabled,
    required this.monitorIntervalMinutes,
    required this.cpuThreshold,
    required this.diskThreshold,
    required this.memThreshold,
    required this.alertSsl,
    required this.alertService,
    required this.quietStart,
    required this.quietEnd,
    required this.mutedServices,
    required this.alertSnoozes,
  });

  final bool monitorEnabled;
  final int monitorIntervalMinutes;
  final int cpuThreshold;
  final int diskThreshold;
  final int memThreshold;
  final bool alertSsl;
  final bool alertService;
  final int quietStart;
  final int quietEnd;
  final Set<String> mutedServices;
  final Map<String, DateTime> alertSnoozes;
}

String _clock(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

class _DismissChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onDeleted;

  const _DismissChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context) {
    return InputChip(
      avatar: Icon(icon, size: 15, color: color),
      label: Text(label, style: const TextStyle(fontSize: 11)),
      deleteIcon: const Icon(Icons.close_rounded, size: 15),
      onDeleted: onDeleted,
      side: BorderSide(color: color.withValues(alpha: 0.35)),
      backgroundColor: color.withValues(alpha: 0.10),
    );
  }
}

class _ThresholdRow extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final ValueChanged<int> onChanged;

  const _ThresholdRow({
    required this.label,
    required this.value,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: context.theme.textTheme.titleSmall),
            const Spacer(),
            Text(
              '$value%',
              style: context.theme.textTheme.titleSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        Slider(
          value: value.toDouble(),
          min: 30,
          max: 100,
          divisions: 14,
          activeColor: color,
          label: '$value%',
          onChanged: (next) => onChanged(next.round()),
        ),
      ],
    );
  }
}
