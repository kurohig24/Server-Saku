import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/audit_service.dart';
import '../services/fleet_command_service.dart';
import '../services/runbook_service.dart';
import '../state/app_state.dart';

String _key(ServerProfile p) => '${p.host}:${p.port}:${p.username}';

Color _riskColor(RunbookRisk risk) => switch (risk) {
      RunbookRisk.safe => Palette.pine,
      RunbookRisk.warn => Palette.tangerine,
      RunbookRisk.danger => Palette.rose,
    };

/// Jalankan satu perintah di beberapa server sekaligus.
class FleetScreen extends StatefulWidget {
  const FleetScreen({super.key});

  @override
  State<FleetScreen> createState() => _FleetScreenState();
}

class _FleetScreenState extends State<FleetScreen> {
  static const _presets = <String>[
    'uptime',
    'df -h /',
    'free -h',
    'systemctl --failed --no-pager | head -n 20',
    'apt list --upgradable 2>/dev/null | tail -n +2 | wc -l',
  ];

  final _command = TextEditingController();
  List<ServerProfile> _profiles = const [];
  final Set<String> _selected = {};
  bool _loading = true;
  bool _sudo = false;

  List<ServerProfile> _targets = const [];
  List<FleetResult?> _results = const [];
  final Set<int> _running = {};
  bool _active = false;
  bool _cancel = false;
  String _ranCommand = '';

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  @override
  void dispose() {
    _command.dispose();
    super.dispose();
  }

  Future<void> _loadProfiles() async {
    final state = context.read<AppState>();
    try {
      final saved = await state.store.loadProfiles();
      final current = state.profile;
      final profiles = [...saved];
      if (current != null &&
          !profiles.any(
              (p) => p.host == current.host && p.port == current.port)) {
        profiles.add(current);
      }
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  List<String> get _groups {
    final names = <String>[];
    for (final p in _profiles) {
      if (!names.contains(p.group)) names.add(p.group);
    }
    return names;
  }

  bool _groupSelected(String group) {
    final members = _profiles.where((p) => p.group == group);
    return members.isNotEmpty && members.every((p) => _selected.contains(_key(p)));
  }

  void _toggleGroup(String group) {
    final members = _profiles.where((p) => p.group == group).toList();
    final all = _groupSelected(group);
    setState(() {
      for (final p in members) {
        if (all) {
          _selected.remove(_key(p));
        } else {
          _selected.add(_key(p));
        }
      }
    });
  }

  Widget _confirmBody(
    List<ServerProfile> targets,
    String command,
    RunbookRisk risk,
  ) {
    return SizedBox(
      width: double.maxFinite,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Perintah ini akan dijalankan di ${targets.length} server:'),
            const SizedBox(height: 8),
            Text(
              targets.map((p) => '• ${p.name} (${p.address})').join('\n'),
              style: const TextStyle(fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 12),
            Text(
              '${_sudo ? 'sudo ' : ''}$command',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                color: _riskColor(risk),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _run() async {
    final command = _command.text.trim();
    final targets =
        _profiles.where((p) => _selected.contains(_key(p))).toList();
    if (targets.isEmpty) {
      snack(context, 'Pilih minimal satu server.');
      return;
    }
    if (command.isEmpty) {
      snack(context, 'Isi perintahnya dulu.');
      return;
    }
    final risk = RunbookService.assess(command);
    var ok = await confirmRisk(
      context,
      title: 'Jalankan di ${targets.length} server?',
      bodyWidget: _confirmBody(targets, command, risk),
      confirmLabel: 'Jalankan',
      destructive: risk != RunbookRisk.safe,
    );
    if (!ok || !mounted) return;
    if (risk == RunbookRisk.danger) {
      ok = await confirmRisk(
        context,
        title: 'Perintah berbahaya',
        body:
            'Perintah ini ditandai berbahaya dan akan berjalan di ${targets.length} server sekaligus. Yakin lanjut?',
        confirmLabel: 'Ya, jalankan',
      );
      if (!ok || !mounted) return;
    }

    final sudo = _sudo;
    setState(() {
      _targets = targets;
      _results = List<FleetResult?>.filled(targets.length, null);
      _running.clear();
      _active = true;
      _cancel = false;
      _ranCommand = command;
    });

    await const FleetCommandService().runAll(
      targets,
      command,
      sudo: sudo,
      isCancelled: () => _cancel,
      onStart: (index) {
        if (mounted) setState(() => _running.add(index));
      },
      onDone: (index, result) {
        if (!mounted) return;
        setState(() {
          _running.remove(index);
          _results[index] = result;
        });
      },
    );

    final done = _results.whereType<FleetResult>().toList();
    final succeeded = done.where((r) => r.ok).length;
    final shown = command.length > 80 ? '${command.substring(0, 80)}…' : command;
    AuditService.record(
      'Perintah multi-server',
      '"${sudo ? 'sudo ' : ''}$shown" di ${targets.length} server: '
      '$succeeded sukses, ${done.length - succeeded} gagal'
      '${done.length < targets.length ? ', ${targets.length - done.length} dilewati' : ''}',
      risk: risk.name,
    );

    if (!mounted) return;
    setState(() {
      _running.clear();
      _active = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final finished = _results.whereType<FleetResult>().length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Perintah multi-server'),
        actions: [
          if (_results.isNotEmpty && !_active)
            IconButton(
              tooltip: 'Salin laporan',
              onPressed: () {
                Clipboard.setData(ClipboardData(
                  text: FleetCommandService.report(_ranCommand, _results),
                ));
                snack(context, L10n.t('common.copied'));
              },
              icon: const Icon(Icons.copy_all_rounded),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: _active
            ? OutlinedButton.icon(
                onPressed: () => setState(() => _cancel = true),
                icon: const Icon(Icons.stop_rounded),
                label: Text(_cancel
                    ? 'Menunggu server yang berjalan…'
                    : 'Hentikan ($finished/${_targets.length} selesai)'),
              )
            : FilledButton.icon(
                onPressed: _loading ? null : _run,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Jalankan di ${_selected.length} server'),
              ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const PageHeader(
            eyebrow: 'armada',
            title: 'Multi-server',
            subtitle:
                'Jalankan satu perintah di beberapa VPS sekaligus dan lihat hasil tiap server.',
            icon: Icons.hub_rounded,
            accent: Palette.sky,
          ),
          const SizedBox(height: 18),
          if (_loading)
            const SkeletonCard(lines: 3)
          else if (_profiles.isEmpty)
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Belum ada profil server tersimpan. Login ke server lewat layar masuk dulu.',
                style: context.theme.textTheme.bodyMedium,
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text('Server (${_selected.length}/${_profiles.length})',
                      style: context.theme.textTheme.titleMedium),
                ),
                TextButton(
                  onPressed: _active
                      ? null
                      : () => setState(() {
                            if (_selected.length == _profiles.length) {
                              _selected.clear();
                            } else {
                              _selected.addAll(_profiles.map(_key));
                            }
                          }),
                  child: Text(_selected.length == _profiles.length
                      ? 'Kosongkan'
                      : 'Pilih semua'),
                ),
              ],
            ),
            if (_groups.length > 1) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final group in _groups)
                    FilterPill(
                      label: group,
                      active: _groupSelected(group),
                      onTap: _active ? () {} : () => _toggleGroup(group),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final p in _profiles)
                    CheckboxListTile(
                      value: _selected.contains(_key(p)),
                      onChanged: _active
                          ? null
                          : (value) => setState(() {
                                if (value == true) {
                                  _selected.add(_key(p));
                                } else {
                                  _selected.remove(_key(p));
                                }
                              }),
                      title: Text(p.name),
                      subtitle: Text('${p.username}@${p.address}'),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('Perintah', style: context.theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _command,
              enabled: !_active,
              minLines: 2,
              maxLines: 5,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'uptime',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final preset in _presets)
                  ActionChip(
                    label: Text(
                      preset.length > 24 ? '${preset.substring(0, 24)}…' : preset,
                      style: const TextStyle(
                          fontFamily: 'monospace', fontSize: 11),
                    ),
                    onPressed: _active
                        ? null
                        : () => setState(() => _command.text = preset),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _sudo,
              onChanged: _active ? null : (v) => setState(() => _sudo = v),
              title: const Text('Jalankan dengan sudo'),
              subtitle: const Text(
                  'Memakai password profil masing-masing server (root tidak perlu).'),
            ),
            if (_command.text.trim().isNotEmpty) ...[
              Builder(builder: (context) {
                final risk = RunbookService.assess(_command.text);
                if (risk == RunbookRisk.safe) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    risk == RunbookRisk.danger
                        ? 'Perintah ini ditandai berbahaya.'
                        : 'Perintah ini mengubah sistem, periksa dulu.',
                    style: TextStyle(
                      color: _riskColor(risk),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }),
            ],
          ],
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('Hasil', style: context.theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            for (var i = 0; i < _targets.length; i++) ...[
              _ResultTile(
                profile: _targets[i],
                result: _results[i],
                running: _running.contains(i),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.profile,
    required this.result,
    required this.running,
  });

  final ServerProfile profile;
  final FleetResult? result;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final Widget leading;
    String status;
    if (running) {
      leading = const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
      status = 'Berjalan…';
    } else if (r == null) {
      leading =
          Icon(Icons.radio_button_unchecked_rounded, color: context.textSoft);
      status = 'Menunggu';
    } else if (!r.connected) {
      leading = const Icon(Icons.cloud_off_rounded, color: Palette.rose);
      status = r.error ?? 'Gagal terhubung';
    } else if (r.ok) {
      leading = const Icon(Icons.check_circle_rounded, color: Palette.pine);
      status = 'Exit 0 • ${r.step!.took.inSeconds}s';
    } else {
      leading = const Icon(Icons.error_rounded, color: Palette.rose);
      status = r.exitCode == null
          ? 'Tanpa exit code • ${r.step!.took.inSeconds}s'
          : 'Exit ${r.exitCode} • ${r.step!.took.inSeconds}s';
    }

    final title = Text(profile.name, style: context.theme.textTheme.titleSmall);
    final subtitle = Text(status, style: context.theme.textTheme.bodySmall);

    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: (r == null || !r.connected)
          ? ListTile(leading: leading, title: title, subtitle: subtitle)
          : ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              leading: leading,
              title: title,
              subtitle: subtitle,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SelectableText(
                    r.output.isEmpty ? '(tanpa output)' : r.output,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: r.output));
                      snack(context, L10n.t('common.copied'));
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: Text(L10n.t('common.copy')),
                  ),
                ),
              ],
            ),
    );
  }
}
