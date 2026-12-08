import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../services/audit_service.dart';
import '../services/runbook_service.dart';
import '../state/app_state.dart';

Color _riskColor(RunbookRisk risk) => switch (risk) {
      RunbookRisk.safe => Palette.pine,
      RunbookRisk.warn => Palette.tangerine,
      RunbookRisk.danger => Palette.rose,
    };

String _riskLabel(RunbookRisk risk) => switch (risk) {
      RunbookRisk.safe => 'aman',
      RunbookRisk.warn => 'hati-hati',
      RunbookRisk.danger => 'berbahaya',
    };

class RunbookScreen extends StatefulWidget {
  const RunbookScreen({super.key});

  @override
  State<RunbookScreen> createState() => _RunbookScreenState();
}

class _RunbookScreenState extends State<RunbookScreen> {
  List<Runbook> _custom = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await RunbookService.loadCustom();
    if (!mounted) return;
    setState(() {
      _custom = list;
      _loading = false;
    });
  }

  Future<void> _edit([Runbook? initial]) async {
    final result = await showModalBottomSheet<Runbook>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditSheet(initial: initial),
    );
    if (result == null || !mounted) return;
    final next = [..._custom];
    final at = next.indexWhere((r) => r.id == result.id);
    if (at >= 0) {
      next[at] = result;
    } else {
      next.add(result);
    }
    await RunbookService.saveCustom(next);
    if (!mounted) return;
    setState(() => _custom = next);
    snack(context, 'Runbook disimpan.');
  }

  Future<void> _duplicate(Runbook source) => _edit(
        Runbook(
          id: RunbookService.newId(),
          name: '${source.name} (salinan)',
          description: source.description,
          steps: source.steps,
          stopOnError: source.stopOnError,
        ),
      );

  Future<void> _delete(Runbook runbook) async {
    final ok = await confirmRisk(
      context,
      title: 'Hapus runbook?',
      body: '"${runbook.name}" akan dihapus dari perangkat ini.',
      confirmLabel: L10n.t('common.delete'),
    );
    if (!ok || !mounted) return;
    final next = _custom.where((r) => r.id != runbook.id).toList();
    await RunbookService.saveCustom(next);
    if (!mounted) return;
    setState(() => _custom = next);
  }

  void _open(Runbook runbook) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RunbookRunScreen(runbook: runbook)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Runbook')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Runbook baru'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          const PageHeader(
            eyebrow: 'otomasi',
            title: 'Runbook',
            subtitle:
                'Simpan urutan perintah untuk deploy, update, atau perawatan, lalu jalankan dengan satu ketukan.',
            icon: Icons.playlist_play_rounded,
            accent: Palette.tangerine,
          ),
          const SizedBox(height: 18),
          if (_loading)
            const SkeletonCard(lines: 3)
          else ...[
            Text('Bawaan', style: context.theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            for (final rb in RunbookService.builtIns) ...[
              _RunbookCard(
                runbook: rb,
                onTap: () => _open(rb),
                onDuplicate: () => _duplicate(rb),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            Text('Milikmu', style: context.theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            if (_custom.isEmpty)
              SoftCard(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Belum ada runbook sendiri. Ketuk "Runbook baru", atau salin salah satu runbook bawaan lalu ubah.',
                  style: context.theme.textTheme.bodyMedium,
                ),
              )
            else
              for (final rb in _custom) ...[
                _RunbookCard(
                  runbook: rb,
                  onTap: () => _open(rb),
                  onEdit: () => _edit(rb),
                  onDelete: () => _delete(rb),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ],
      ),
    );
  }
}

class _RunbookCard extends StatelessWidget {
  const _RunbookCard({
    required this.runbook,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
  });

  final Runbook runbook;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onDuplicate;

  @override
  Widget build(BuildContext context) {
    final risk = runbook.risk;
    final color = _riskColor(risk);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(
            icon: Icons.playlist_play_rounded,
            color: color,
            size: 46,
            radius: 15,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(runbook.name, style: context.theme.textTheme.titleMedium),
                if (runbook.description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(runbook.description,
                      style: context.theme.textTheme.bodySmall),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _Pill('${runbook.steps.length} langkah', context.textSoft),
                    _Pill(_riskLabel(risk), color),
                  ],
                ),
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              tooltip: 'Ubah',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
          if (onDuplicate != null)
            IconButton(
              tooltip: 'Salin',
              onPressed: onDuplicate,
              icon: const Icon(Icons.copy_rounded, size: 20),
            ),
          if (onDelete != null)
            IconButton(
              tooltip: L10n.t('common.delete'),
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded,
                  color: Palette.rose, size: 20),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _EditSheet extends StatefulWidget {
  const _EditSheet({this.initial});

  final Runbook? initial;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initial?.name ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.initial?.description ?? '');
  late final TextEditingController _commands = TextEditingController(
    text: RunbookService.stepsToText(widget.initial?.steps ?? const []),
  );
  late bool _stopOnError = widget.initial?.stopOnError ?? true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _commands.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final steps = RunbookService.parseSteps(_commands.text);
    if (name.isEmpty || steps.isEmpty) {
      setState(() => _error = 'Isi nama dan minimal satu perintah.');
      return;
    }
    Navigator.of(context).pop(
      Runbook(
        id: widget.initial?.id ?? RunbookService.newId(),
        name: name,
        description: _description.text.trim(),
        steps: steps,
        stopOnError: _stopOnError,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.initial == null ? 'Runbook baru' : 'Ubah runbook',
              style: context.theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nama'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              decoration:
                  const InputDecoration(labelText: 'Deskripsi (opsional)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commands,
              minLines: 5,
              maxLines: 10,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: const InputDecoration(
                labelText: 'Perintah (satu per baris)',
                hintText:
                    'cd /var/www/app && git pull --ff-only\nsudo systemctl restart app',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Awali dengan "sudo " untuk menjalankan sebagai root. Baris yang diawali # diabaikan.',
              style: context.theme.textTheme.bodySmall,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _stopOnError,
              onChanged: (v) => setState(() => _stopOnError = v),
              title: const Text('Berhenti saat ada langkah gagal'),
            ),
            if (_error != null) ...[
              Text(_error!,
                  style: const TextStyle(color: Palette.rose, fontSize: 12)),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(L10n.t('common.cancel')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
                    child: Text(L10n.t('common.save')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class RunbookRunScreen extends StatefulWidget {
  const RunbookRunScreen({super.key, required this.runbook});

  final Runbook runbook;

  @override
  State<RunbookRunScreen> createState() => _RunbookRunScreenState();
}

class _RunbookRunScreenState extends State<RunbookRunScreen> {
  late final List<StepResult?> _results =
      List<StepResult?>.filled(widget.runbook.steps.length, null);
  int? _running;
  bool _active = false;
  bool _cancel = false;

  Widget _confirmBody(Runbook rb) {
    return SizedBox(
      width: double.maxFinite,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Perintah berikut akan dijalankan di server, berurutan'
              '${rb.stopOnError ? ', berhenti jika ada yang gagal' : ''}:',
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < rb.steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${i + 1}. ${rb.steps[i].sudo ? 'sudo ' : ''}${rb.steps[i].command}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: _riskColor(RunbookService.assess(rb.steps[i].command)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _run() async {
    final state = context.read<AppState>();
    final rb = widget.runbook;
    final risk = rb.risk;
    final ok = await confirmRisk(
      context,
      title: 'Jalankan "${rb.name}"?',
      bodyWidget: _confirmBody(rb),
      confirmLabel: 'Jalankan',
      destructive: risk != RunbookRisk.safe,
    );
    if (!ok || !mounted) return;

    final service = RunbookService(state.ssh);
    setState(() {
      _active = true;
      _cancel = false;
      for (var i = 0; i < _results.length; i++) {
        _results[i] = null;
      }
    });

    var succeeded = 0;
    var ran = 0;
    for (var i = 0; i < rb.steps.length; i++) {
      if (_cancel) break;
      if (mounted) setState(() => _running = i);
      final result = await service.runStep(i, rb.steps[i]);
      ran++;
      if (result.ok) succeeded++;
      if (mounted) setState(() => _results[i] = result);
      if (!result.ok && rb.stopOnError) break;
    }

    AuditService.record(
      'Runbook',
      '${rb.name}: $succeeded/${rb.steps.length} langkah sukses'
      '${ran < rb.steps.length ? ' (berhenti di langkah $ran)' : ''}',
      server: state.profile?.address,
      risk: risk.name,
    );

    if (!mounted) return;
    setState(() {
      _running = null;
      _active = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rb = widget.runbook;
    return Scaffold(
      appBar: AppBar(title: Text(rb.name)),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: _active
            ? OutlinedButton.icon(
                onPressed: () => setState(() => _cancel = true),
                icon: const Icon(Icons.stop_rounded),
                label: Text(_cancel
                    ? 'Berhenti setelah langkah ini…'
                    : 'Hentikan setelah langkah ini'),
              )
            : FilledButton.icon(
                onPressed: _run,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Jalankan'),
              ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (rb.description.isNotEmpty) ...[
            Text(rb.description, style: context.theme.textTheme.bodyMedium),
            const SizedBox(height: 14),
          ],
          for (var i = 0; i < rb.steps.length; i++) ...[
            _StepTile(
              index: i,
              step: rb.steps[i],
              result: _results[i],
              running: _running == i,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.index,
    required this.step,
    required this.result,
    required this.running,
  });

  final int index;
  final RunbookStep step;
  final StepResult? result;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final Widget leading;
    if (running) {
      leading = const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else if (r == null) {
      leading = Icon(Icons.radio_button_unchecked_rounded,
          color: context.textSoft);
    } else if (r.ok) {
      leading = const Icon(Icons.check_circle_rounded, color: Palette.pine);
    } else {
      leading = const Icon(Icons.error_rounded, color: Palette.rose);
    }

    final title = Text(
      '${step.sudo ? 'sudo ' : ''}${step.command}',
      style: const TextStyle(
        fontFamily: 'monospace',
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );

    final subtitle = r == null
        ? null
        : Text(
            r.exitCode == null
                ? 'Tidak ada exit code • ${r.took.inSeconds}s'
                : 'Exit ${r.exitCode} • ${r.took.inSeconds}s',
            style: context.theme.textTheme.bodySmall,
          );

    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: r == null
          ? ListTile(
              leading: leading,
              title: title,
              subtitle: subtitle,
            )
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
