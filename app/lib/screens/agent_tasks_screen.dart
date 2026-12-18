import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ai_ops_models.dart';
import '../services/agent_tasks_service.dart';
import '../state/app_state.dart';

class AgentTasksScreen extends StatefulWidget {
  const AgentTasksScreen({super.key});

  @override
  State<AgentTasksScreen> createState() => _AgentTasksScreenState();
}

class _AgentTasksScreenState extends State<AgentTasksScreen> {
  late final AgentTasksService _service;
  List<ScheduledAgentTask> _tasks = const [];
  final Set<String> _running = {};
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _service = AgentTasksService(context.read<AppState>().ssh);
    _load();
  }

  Future<void> _load() async {
    final tasks = await context.read<AppState>().store.loadAgentTasks();
    if (!mounted) return;
    setState(() {
      _tasks = tasks;
      _loading = false;
    });
  }

  List<ScheduledAgentTask> _sorted(List<ScheduledAgentTask> tasks) {
    return [...tasks]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<void> _saveAndSync(
    List<ScheduledAgentTask> tasks, {
    String? savedKey,
  }) async {
    final store = context.read<AppState>().store;
    await store.saveAgentTasks(tasks);
    if (mounted) setState(() => _tasks = _sorted(tasks));
    try {
      final count = await _service.sync(tasks);
      if (!mounted) return;
      snack(
        context,
        L10n.t(savedKey ?? 'aiops.tasks.synced', {'count': '$count'}),
      );
    } catch (e) {
      if (!mounted) return;
      snack(
        context,
        L10n.t('aiops.tasks.syncFail', {'error': errText(e)}),
      );
    }
  }

  Future<void> _openEditor([ScheduledAgentTask? task]) async {
    if (_busy) return;
    final draft = await showModalBottomSheet<_TaskDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TaskEditorSheet(initial: task),
    );
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      ScheduledAgentTask? existing;
      if (task != null) {
        for (final item in _tasks) {
          if (item.id == task.id) {
            existing = item;
            break;
          }
        }
      }
      final updated = ScheduledAgentTask(
        id: existing?.id ?? 't${now.microsecondsSinceEpoch}',
        name: draft.name,
        prompt: draft.prompt,
        agent: draft.agent,
        model: draft.model,
        cron: draft.cron,
        enabled: existing?.enabled ?? true,
        createdAt: existing?.createdAt ?? now,
        lastRun: existing?.lastRun,
      );
      final next = existing == null
          ? [..._tasks, updated]
          : _tasks.map((t) => t.id == existing!.id ? updated : t).toList();
      await _saveAndSync(next, savedKey: 'aiops.tasks.savedSync');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(ScheduledAgentTask task, bool value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final next = _tasks
          .map((t) => t.id == task.id ? t.copyWith(enabled: value) : t)
          .toList();
      await _saveAndSync(next);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(ScheduledAgentTask task) async {
    if (_busy) return;
    final ok = await confirmRisk(
      context,
      title: L10n.t('aiops.tasks.deleteTitle', {'name': task.name}),
      body: L10n.t('aiops.tasks.deleteBody'),
      confirmLabel: L10n.t('common.delete'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final next = _tasks.where((t) => t.id != task.id).toList();
      await _saveAndSync(next, savedKey: 'aiops.tasks.deleted');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runNow(ScheduledAgentTask task) async {
    if (_running.contains(task.id)) return;
    final store = context.read<AppState>().store;
    setState(() => _running.add(task.id));
    try {
      await _service.runNow(task);
      final now = DateTime.now();
      final next = _tasks
          .map((t) => t.id == task.id ? t.copyWith(lastRun: now) : t)
          .toList();
      await store.saveAgentTasks(next);
      if (!mounted) return;
      setState(() => _tasks = _sorted(next));
      snack(context, L10n.t('aiops.tasks.runStarted'));
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _running.remove(task.id));
    }
  }

  Future<void> _manualSync() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final count = await _service.sync(_tasks);
      if (!mounted) return;
      snack(context, L10n.t('aiops.tasks.synced', {'count': '$count'}));
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showLog(ScheduledAgentTask task) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TaskLogSheet(task: task, service: _service),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('aiops.tasks.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('aiops.tasks.sync'),
            onPressed: _busy ? null : _manualSync,
            icon: const Icon(Icons.sync_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : () => _openEditor(),
        icon: const Icon(Icons.add_rounded),
        label: Text(L10n.t('aiops.tasks.add')),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            PageHeader(
              title: L10n.t('aiops.tasks.title'),
              subtitle: L10n.t('aiops.tasks.sub'),
              icon: Icons.schedule_send_rounded,
              accent: Palette.peach,
            ),
            const SizedBox(height: 14),
            if (_loading)
              LoadingState(label: L10n.t('aiops.tasks.loading'))
            else if (_tasks.isEmpty)
              EmptyState(
                icon: Icons.schedule_send_rounded,
                title: L10n.t('aiops.tasks.empty'),
                body: L10n.t('aiops.tasks.emptyBody'),
                action: FilledButton.icon(
                  onPressed: _busy ? null : () => _openEditor(),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(L10n.t('aiops.tasks.add')),
                ),
              )
            else
              for (final task in _tasks) ...[
                _TaskCard(
                  task: task,
                  busy: _busy,
                  running: _running.contains(task.id),
                  onEdit: () => _openEditor(task),
                  onDelete: () => _delete(task),
                  onToggle: (value) => _toggle(task, value),
                  onRun: () => _runNow(task),
                  onLog: () => _showLog(task),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  final ScheduledAgentTask task;
  final bool busy;
  final bool running;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggle;
  final VoidCallback onRun;
  final VoidCallback onLog;

  const _TaskCard({
    required this.task,
    required this.busy,
    required this.running,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
    required this.onRun,
    required this.onLog,
  });

  @override
  Widget build(BuildContext context) {
    final isHermes = task.agent == 'hermes';
    final color = isHermes ? Palette.lavender : Palette.tangerineDeep;
    final lastRun = task.lastRun == null
        ? L10n.t('aiops.tasks.never')
        : '${task.lastRun!.day.toString().padLeft(2, '0')}/'
              '${task.lastRun!.month.toString().padLeft(2, '0')} '
              '${task.lastRun!.hour.toString().padLeft(2, '0')}:'
              '${task.lastRun!.minute.toString().padLeft(2, '0')}';
    return SoftCard(
      padding: const EdgeInsets.all(14),
      onTap: busy ? null : onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(
                icon: Icons.schedule_send_rounded,
                color: color,
                size: 40,
                radius: 13,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _cronLabel(task.cron),
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Switch(
                value: task.enabled,
                onChanged: busy ? null : onToggle,
              ),
            ],
          ),
          if (task.prompt.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              task.prompt.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _chip(
                context,
                isHermes ? 'Hermes' : 'OpenCode',
                color,
              ),
              if (task.model.trim().isNotEmpty)
                _chip(
                  context,
                  task.model.trim(),
                  color,
                  maxWidth: 180,
                ),
              Text(
                L10n.t('aiops.tasks.lastRun', {'time': lastRun}),
                style: context.theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              TextButton.icon(
                onPressed: running ? null : onRun,
                icon: running
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(L10n.t('aiops.tasks.runNow')),
              ),
              TextButton.icon(
                onPressed: onLog,
                icon: const Icon(Icons.article_outlined, size: 18),
                label: Text(L10n.t('aiops.tasks.log')),
              ),
              const Spacer(),
              IconButton(
                tooltip: L10n.t('common.delete'),
                onPressed: busy ? null : onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    String label,
    Color color, {
    double? maxWidth,
  }) {
    return Container(
      constraints: maxWidth == null
          ? null
          : BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

String _cronLabel(String cron) {
  final parts = cron.trim().split(RegExp(r'\s+'));
  if (parts.length != 5) {
    return L10n.t('aiops.tasks.cronCustom', {'cron': cron});
  }
  final minute = int.tryParse(parts[0]);
  final hour = int.tryParse(parts[1]);
  final restMonthDay = parts[2] == '*' && parts[3] == '*';
  if (minute != null &&
      parts[1] == '*' &&
      restMonthDay &&
      parts[4] == '*') {
    return L10n.t('aiops.tasks.cronHourly', {
      'minute': minute.toString().padLeft(2, '0'),
    });
  }
  if (minute != null &&
      hour != null &&
      restMonthDay &&
      parts[4] == '*') {
    return L10n.t('aiops.tasks.cronDaily', {
      'time':
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
    });
  }
  final weekday = int.tryParse(parts[4]);
  if (minute != null &&
      hour != null &&
      restMonthDay &&
      weekday != null &&
      weekday >= 0 &&
      weekday <= 6) {
    return L10n.t('aiops.tasks.cronWeekly', {
      'day': L10n.t('aiops.tasks.cronDay.$weekday'),
      'time':
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
    });
  }
  return L10n.t('aiops.tasks.cronCustom', {'cron': cron});
}

enum _ScheduleMode { daily, hourly, weekly, custom }

class _TaskDraft {
  final String name;
  final String prompt;
  final String agent;
  final String model;
  final String cron;

  const _TaskDraft({
    required this.name,
    required this.prompt,
    required this.agent,
    required this.model,
    required this.cron,
  });
}

class _TaskEditorSheet extends StatefulWidget {
  final ScheduledAgentTask? initial;

  const _TaskEditorSheet({this.initial});

  @override
  State<_TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<_TaskEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _prompt;
  late final TextEditingController _model;
  late final TextEditingController _hourlyMinute;
  late final TextEditingController _customCron;
  late String _agent;
  late _ScheduleMode _mode;
  int _hour = 3;
  int _minute = 0;
  int _weekday = 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.name ?? '');
    _prompt = TextEditingController(text: initial?.prompt ?? '');
    _model = TextEditingController(text: initial?.model ?? '');
    _agent = initial?.agent ?? 'opencode';
    _mode = _ScheduleMode.daily;
    _hourlyMinute = TextEditingController(text: '0');
    _customCron = TextEditingController(text: initial?.cron ?? '0 3 * * *');
    if (initial != null) {
      _parseCron(initial.cron);
    }
  }

  void _parseCron(String raw) {
    try {
      final parts = AgentTasksService.normalizeCron(raw).split(' ');
      final m = int.tryParse(parts[0]);
      final h = int.tryParse(parts[1]);
      final rest = parts[2] == '*' && parts[3] == '*';
      if (m != null && parts[1] == '*' && rest && parts[4] == '*') {
        _mode = _ScheduleMode.hourly;
        _hourlyMinute.text = '$m';
        return;
      }
      if (m != null && h != null && rest && parts[4] == '*') {
        _mode = _ScheduleMode.daily;
        _hour = h;
        _minute = m;
        return;
      }
      final wd = int.tryParse(parts[4]);
      if (m != null &&
          h != null &&
          rest &&
          wd != null &&
          wd >= 0 &&
          wd <= 6) {
        _mode = _ScheduleMode.weekly;
        _weekday = wd;
        _hour = h;
        _minute = m;
        return;
      }
      _mode = _ScheduleMode.custom;
      _customCron.text = raw;
    } catch (_) {
      _mode = _ScheduleMode.custom;
      _customCron.text = raw;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _prompt.dispose();
    _model.dispose();
    _hourlyMinute.dispose();
    _customCron.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _hour = picked.hour;
      _minute = picked.minute;
    });
  }

  String get _timeText =>
      '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = L10n.t('aiops.tasks.requiredName'));
      return;
    }
    final prompt = _prompt.text.trim();
    if (prompt.isEmpty) {
      setState(() => _error = L10n.t('aiops.tasks.requiredPrompt'));
      return;
    }
    String cron;
    switch (_mode) {
      case _ScheduleMode.daily:
        cron = AgentTasksService.dailyCron(_hour, _minute);
        break;
      case _ScheduleMode.hourly:
        final minute = int.tryParse(_hourlyMinute.text.trim());
        if (minute == null || minute < 0 || minute > 59) {
          setState(() {
            _error = L10n.t('aiops.tasks.invalidCron', {
              'error': L10n.t('aiops.tasks.minute'),
            });
          });
          return;
        }
        cron = AgentTasksService.hourlyCron(minute);
        break;
      case _ScheduleMode.weekly:
        cron = AgentTasksService.weeklyCron(_weekday, _hour, _minute);
        break;
      case _ScheduleMode.custom:
        try {
          cron = AgentTasksService.normalizeCron(_customCron.text);
        } on FormatException catch (e) {
          setState(() {
            _error = L10n.t('aiops.tasks.invalidCron', {'error': e.message});
          });
          return;
        }
        break;
    }
    Navigator.of(context).pop(
      _TaskDraft(
        name: name,
        prompt: prompt,
        agent: _agent,
        model: _agent == 'hermes' ? '' : _model.text.trim(),
        cron: cron,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                editing
                    ? L10n.t('aiops.tasks.editTitle')
                    : L10n.t('aiops.tasks.addTitle'),
                style: context.theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: L10n.t('aiops.tasks.name'),
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _prompt,
                minLines: 3,
                maxLines: 7,
                decoration: InputDecoration(
                  labelText: L10n.t('aiops.tasks.prompt'),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                L10n.t('aiops.skills.agent'),
                style: context.theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'opencode', label: Text('OpenCode')),
                  ButtonSegment(value: 'hermes', label: Text('Hermes')),
                ],
                selected: {_agent},
                onSelectionChanged: (value) =>
                    setState(() => _agent = value.first),
              ),
              if (_agent != 'hermes') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _model,
                  decoration: InputDecoration(
                    labelText: L10n.t('aiops.tasks.model'),
                    hintText: L10n.t('aiops.tasks.modelHint'),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                L10n.t('aiops.tasks.schedule'),
                style: context.theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: Text(L10n.t('aiops.tasks.daily')),
                    selected: _mode == _ScheduleMode.daily,
                    onSelected: (_) =>
                        setState(() => _mode = _ScheduleMode.daily),
                  ),
                  ChoiceChip(
                    label: Text(L10n.t('aiops.tasks.hourly')),
                    selected: _mode == _ScheduleMode.hourly,
                    onSelected: (_) =>
                        setState(() => _mode = _ScheduleMode.hourly),
                  ),
                  ChoiceChip(
                    label: Text(L10n.t('aiops.tasks.weekly')),
                    selected: _mode == _ScheduleMode.weekly,
                    onSelected: (_) =>
                        setState(() => _mode = _ScheduleMode.weekly),
                  ),
                  ChoiceChip(
                    label: Text(L10n.t('aiops.tasks.custom')),
                    selected: _mode == _ScheduleMode.custom,
                    onSelected: (_) =>
                        setState(() => _mode = _ScheduleMode.custom),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_mode == _ScheduleMode.daily ||
                  _mode == _ScheduleMode.weekly) ...[
                if (_mode == _ScheduleMode.weekly) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var day = 0; day < 7; day++)
                        ChoiceChip(
                          label: Text(L10n.t('aiops.tasks.cronDay.$day')),
                          selected: _weekday == day,
                          onSelected: (_) => setState(() => _weekday = day),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text(
                    '${L10n.t('aiops.tasks.time')}: $_timeText',
                  ),
                ),
              ],
              if (_mode == _ScheduleMode.hourly)
                TextField(
                  controller: _hourlyMinute,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: L10n.t('aiops.tasks.minute'),
                  ),
                ),
              if (_mode == _ScheduleMode.custom)
                TextField(
                  controller: _customCron,
                  style: const TextStyle(fontFamily: 'monospace'),
                  decoration: InputDecoration(
                    labelText: L10n.t('aiops.tasks.cronField'),
                    hintText: '0 3 * * *',
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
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
      ),
    );
  }
}

class _TaskLogSheet extends StatefulWidget {
  final ScheduledAgentTask task;
  final AgentTasksService service;

  const _TaskLogSheet({required this.task, required this.service});

  @override
  State<_TaskLogSheet> createState() => _TaskLogSheetState();
}

class _TaskLogSheetState extends State<_TaskLogSheet> {
  String? _log;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final log = await widget.service.tailLog(widget.task);
      if (!mounted) return;
      setState(() {
        _log = log;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errText(e));
    }
  }

  Future<void> _clear() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.service.clearLog(widget.task);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        child: SizedBox(
          height: media.size.height * 0.7,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            L10n.t('aiops.tasks.logTitle'),
                            style: context.theme.textTheme.titleLarge,
                          ),
                          Text(
                            widget.task.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: L10n.t('aiops.tasks.clearLog'),
                      onPressed: _busy ? null : _clear,
                      icon: const Icon(Icons.cleaning_services_outlined),
                    ),
                    IconButton(
                      tooltip: L10n.t('common.close'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _error != null
                        ? Text(
                            L10n.t('common.failed', {'error': _error!}),
                            style: TextStyle(color: Palette.rose),
                          )
                        : _log == null
                        ? const Center(child: CircularProgressIndicator())
                        : _log!.isEmpty
                        ? Text(
                            L10n.t('aiops.tasks.logEmpty'),
                            style: context.theme.textTheme.bodySmall,
                          )
                        : SingleChildScrollView(
                            child: SelectableText(
                              _log!,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
