import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/confirm.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../services/ai_toolkit.dart';

class AiStepOutcome {
  final bool ok;
  final String output;

  const AiStepOutcome({required this.ok, required this.output});
}

class AiPlanCard extends StatefulWidget {
  final AiPlan plan;
  final bool dark;
  final Future<AiStepOutcome> Function(AiPlanStep step) onRun;

  const AiPlanCard({
    super.key,
    required this.plan,
    required this.dark,
    required this.onRun,
  });

  @override
  State<AiPlanCard> createState() => _AiPlanCardState();
}

class _AiPlanCardState extends State<AiPlanCard> {
  final _outcomes = <int, AiStepOutcome>{};
  final _stopped = <int>{};
  int? _running;
  bool _busy = false;
  bool _cancelled = false;

  Color _riskColor(String risk) => switch (risk) {
    'high' => Palette.rose,
    'medium' => Palette.tangerineDeep,
    _ => Palette.pine,
  };

  String _riskLabel(String risk) => switch (risk) {
    'high' => L10n.t('ai.commandRisk.high'),
    'medium' => L10n.t('ai.commandRisk.medium'),
    _ => L10n.t('ai.commandRisk.low'),
  };

  Future<void> _run() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _cancelled = false;
      _outcomes.clear();
      _stopped.clear();
    });
    var failed = false;
    for (var index = 0; index < widget.plan.steps.length; index++) {
      if (_cancelled) {
        setState(() {
          for (var i = index; i < widget.plan.steps.length; i++) {
            _stopped.add(i);
          }
        });
        break;
      }
      if (!mounted) return;
      setState(() => _running = index);
      try {
        final outcome = await widget.onRun(widget.plan.steps[index]);
        if (!mounted) return;
        setState(() => _outcomes[index] = outcome);
        if (!outcome.ok) {
          failed = true;
          break;
        }
      } catch (error) {
        if (!mounted) return;
        setState(
          () => _outcomes[index] = AiStepOutcome(ok: false, output: '$error'),
        );
        failed = true;
        break;
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _running = null;
    });
    if (!failed && !_cancelled) {
      snack(context, L10n.t('ai.planDone'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final done = _outcomes.length;
    return SoftCard(
      padding: const EdgeInsets.all(13),
      color: widget.dark
          ? Palette.surfaceDark
          : Palette.lavender.withValues(alpha: 0.08),
      borderColor: Palette.lavender.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_tree_rounded,
                size: 17,
                color: Palette.lavender,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  plan.title,
                  style: context.theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '$done/${plan.steps.length}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: context.textSoft,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var index = 0; index < plan.steps.length; index++) ...[
            _stepRow(context, index, plan.steps[index]),
            if (index != plan.steps.length - 1) const SizedBox(height: 6),
          ],
          if (_busy || _outcomes.isNotEmpty) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: plan.steps.isEmpty
                  ? 0
                  : (_outcomes.length / plan.steps.length).clamp(0.0, 1.0),
              minHeight: 4,
              backgroundColor: Palette.creamDeep,
              color: _outcomes.values.any((o) => !o.ok)
                  ? Palette.rose
                  : Palette.pine,
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _run,
                  icon: _busy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                    _busy ? L10n.t('ai.planRunning') : L10n.t('ai.planRun'),
                  ),
                ),
              ),
              if (_busy) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => setState(() => _cancelled = true),
                  child: Text(
                    L10n.t('ai.planStop'),
                    style: const TextStyle(color: Palette.rose),
                  ),
                ),
              ],
            ],
          ),
          if (_outcomes.values.any((o) => !o.ok)) ...[
            const SizedBox(height: 6),
            Text(
              L10n.t('ai.planStopped'),
              style: const TextStyle(
                fontSize: 10.5,
                color: Palette.rose,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stepRow(BuildContext context, int index, AiPlanStep step) {
    final outcome = _outcomes[index];
    final stopped = _stopped.contains(index);
    final running = _running == index;
    final color = outcome == null
        ? (stopped
              ? context.textSoft
              : running
              ? Palette.tangerineDeep
              : _riskColor(step.risk))
        : outcome.ok
        ? Palette.pine
        : Palette.rose;
    final icon = outcome == null
        ? (stopped
              ? Icons.remove_circle_outline_rounded
              : running
              ? Icons.pending_rounded
              : Icons.radio_button_unchecked_rounded)
        : outcome.ok
        ? Icons.check_circle_rounded
        : Icons.error_rounded;
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: widget.dark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.white.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${index + 1}. ${step.label}',
                        style: context.theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _riskColor(step.risk).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _riskLabel(step.risk),
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                          color: _riskColor(step.risk),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  step.note.isEmpty ? step.command : step.note,
                  maxLines: outcome == null ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.theme.textTheme.bodySmall,
                ),
                if (step.command.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    step.command,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      height: 1.35,
                    ),
                  ),
                ],
                if (outcome != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    outcome.output.isEmpty
                        ? (outcome.ok ? 'OK' : '—')
                        : outcome.output,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 9.5,
                      height: 1.4,
                      color: outcome.ok ? Palette.pine : Palette.rose,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AiActionCard extends StatelessWidget {
  final AiStructuredAction action;
  final bool dark;
  final VoidCallback onOpen;

  const AiActionCard({
    super.key,
    required this.action,
    required this.dark,
    required this.onOpen,
  });

  IconData get _icon => switch (action.kind) {
    'playbook' || 'playbooks' => Icons.bolt_rounded,
    'cron' => Icons.schedule_rounded,
    'logs' || 'log' => Icons.receipt_long_rounded,
    'disk' => Icons.cleaning_services_rounded,
    'services' => Icons.settings_suggest_rounded,
    'files' => Icons.folder_open_rounded,
    'terminal' => Icons.terminal_rounded,
    _ => Icons.open_in_new_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(12),
      color: dark ? Palette.surfaceDark : Palette.sky.withValues(alpha: 0.08),
      borderColor: Palette.sky.withValues(alpha: 0.5),
      child: Row(
        children: [
          IconBadge(icon: _icon, color: Palette.sky, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(action.label, style: context.theme.textTheme.titleSmall),
                Text(
                  action.target.isEmpty
                      ? L10n.t('ai.actionHint')
                      : '${L10n.t('ai.actionTarget')}: ${action.target}',
                  style: context.theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          FilledButton.tonal(
            onPressed: onOpen,
            child: Text(L10n.t('ai.actionOpen')),
          ),
        ],
      ),
    );
  }
}

class AiDiffCard extends StatelessWidget {
  final String path;
  final String diff;
  final bool dark;
  final VoidCallback? onOpen;

  const AiDiffCard({
    super.key,
    required this.diff,
    required this.dark,
    this.path = '',
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final lines = diff.split('\n');
    return SoftCard(
      padding: const EdgeInsets.all(11),
      color: const Color(0xFF1F2328),
      borderColor: const Color(0xFF444C56),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.difference_rounded,
                size: 15,
                color: Palette.sky,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  path.isEmpty ? L10n.t('ai.diffTitle') : path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Palette.cream,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: L10n.t('common.copy'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: diff));
                  if (context.mounted) snack(context, L10n.t('common.copied'));
                },
                icon: const Icon(
                  Icons.copy_rounded,
                  size: 15,
                  color: Palette.cream,
                ),
              ),
              if (onOpen != null)
                TextButton(
                  onPressed: onOpen,
                  child: Text(
                    L10n.t('ai.diffOpen'),
                    style: const TextStyle(
                      color: Palette.neoYellow,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          if (path.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              L10n.t('ai.diffPreviewOnly'),
              style: TextStyle(
                color: Palette.cream.withValues(alpha: 0.55),
                fontSize: 9,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Container(
            constraints: const BoxConstraints(maxHeight: 280),
            width: double.infinity,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in lines.take(400)) _diffLine(context, line),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _diffLine(BuildContext context, String line) {
    final added = line.startsWith('+') && !line.startsWith('+++');
    final removed = line.startsWith('-') && !line.startsWith('---');
    final hunk = line.startsWith('@@');
    final color = added
        ? const Color(0xFF7EE787)
        : removed
        ? const Color(0xFFFFA198)
        : hunk
        ? const Color(0xFFA5D6FF)
        : const Color(0xFFC9D1D9);
    return Container(
      width: double.infinity,
      color: added
          ? const Color(0xFF12261E)
          : removed
          ? const Color(0xFF2D1219)
          : Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      child: Text(
        line.isEmpty ? ' ' : line,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 9.5,
          height: 1.35,
          color: color,
        ),
      ),
    );
  }
}

class AiTableCard extends StatefulWidget {
  final AiTableData data;
  final bool dark;

  const AiTableCard({super.key, required this.data, required this.dark});

  @override
  State<AiTableCard> createState() => _AiTableCardState();
}

class _AiTableCardState extends State<AiTableCard> {
  int? _sortColumn;
  bool _ascending = true;

  List<List<String>> get _rows {
    final index = _sortColumn;
    if (index == null) return widget.data.rows;
    final rows = [...widget.data.rows];
    rows.sort((a, b) {
      final av = index < a.length ? a[index] : '';
      final bv = index < b.length ? b[index] : '';
      final an = double.tryParse(av);
      final bn = double.tryParse(bv);
      final cmp = an != null && bn != null
          ? an.compareTo(bn)
          : av.toLowerCase().compareTo(bv.toLowerCase());
      return _ascending ? cmp : -cmp;
    });
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(11),
      color: widget.dark
          ? Palette.surfaceDark
          : Palette.sky.withValues(alpha: 0.06),
      borderColor: Palette.sky.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.table_chart_rounded,
                size: 15,
                color: Palette.sky,
              ),
              const SizedBox(width: 6),
              Text(
                L10n.t('ai.tableTitle'),
                style: context.theme.textTheme.titleSmall,
              ),
              const Spacer(),
              Text(
                '${widget.data.rows.length} ${L10n.t('ai.tableRows')}',
                style: TextStyle(fontSize: 9.5, color: context.textSoft),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 18,
              headingRowHeight: 34,
              dataRowMinHeight: 28,
              dataRowMaxHeight: 44,
              sortColumnIndex: _sortColumn,
              sortAscending: _ascending,
              columns: [
                for (var i = 0; i < widget.data.columns.length; i++)
                  DataColumn(
                    label: Text(
                      widget.data.columns[i],
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onSort: (index, _) {
                      setState(() {
                        if (_sortColumn == index) {
                          _ascending = !_ascending;
                        } else {
                          _sortColumn = index;
                          _ascending = true;
                        }
                      });
                    },
                  ),
              ],
              rows: [
                for (final row in _rows.take(60))
                  DataRow(
                    cells: [
                      for (var i = 0; i < widget.data.columns.length; i++)
                        DataCell(
                          Text(
                            i < row.length ? row[i] : '',
                            style: const TextStyle(fontSize: 10.5),
                          ),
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
