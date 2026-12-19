import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ai_ops_models.dart';
import '../services/agent_supervision_service.dart';
import '../services/opencode_api.dart';
import '../state/app_state.dart';

class AgentSupervisionScreen extends StatefulWidget {
  const AgentSupervisionScreen({super.key});

  @override
  State<AgentSupervisionScreen> createState() => _AgentSupervisionScreenState();
}

class _AgentSupervisionScreenState extends State<AgentSupervisionScreen> {
  late final AgentSupervisionService _service;
  List<AgentProcessInfo> _processes = const [];
  List<AiSessionInfo> _sessions = const [];
  String? _procError;
  String? _sessError;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final openCode = OpenCodeApi(state.ssh, reconnect: state.reconnect);
    _service = AgentSupervisionService(state.ssh, openCode);
    _load();
  }

  Future<void> _load() async {
    if (!_loading && mounted) setState(() => _loading = true);
    try {
      final processes = await _service.processes();
      if (!mounted) return;
      setState(() {
        _processes = processes;
        _procError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _procError = errText(e));
    }
    try {
      final sessions = await _service.sessions();
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _sessError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _sessError = errText(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _runAction(Future<void> Function() action, String doneText) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _load();
      if (!mounted) return;
      snack(context, doneText);
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _interrupt(AiSessionInfo session) async {
    final ok = await confirmRisk(
      context,
      title: L10n.t('aiops.agents.interruptTitle'),
      body: session.title,
      confirmLabel: L10n.t('aiops.agents.interrupt'),
      destructive: false,
    );
    if (!ok || !mounted) return;
    await _runAction(
      () => _service.interruptSession(session.id),
      L10n.t('aiops.agents.interruptDone'),
    );
  }

  Future<void> _deleteSession(AiSessionInfo session) async {
    final ok = await confirmRisk(
      context,
      title: L10n.t('aiops.agents.deleteTitle'),
      body: L10n.t('aiops.agents.deleteBody', {'title': session.title}),
      confirmLabel: L10n.t('common.delete'),
    );
    if (!ok || !mounted) return;
    await _runAction(
      () => _service.deleteSession(session.id),
      L10n.t('aiops.agents.deleteDone'),
    );
  }

  Future<void> _killProcess(AgentProcessInfo process) async {
    final ok = await confirmRisk(
      context,
      title: L10n.t('aiops.agents.killTitle', {'pid': '${process.pid}'}),
      body: L10n.t('aiops.agents.killBody'),
      confirmLabel: L10n.t('aiops.agents.kill'),
    );
    if (!ok || !mounted) return;
    await _runAction(
      () => _service.killProcess(process.pid, force: true),
      L10n.t('aiops.agents.killDone'),
    );
  }

  String _ago(DateTime time) {
    if (time.millisecondsSinceEpoch <= 0) return '—';
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 60) {
      return L10n.t('aiops.ago.sec', {'n': '${diff.inSeconds.clamp(0, 59)}'});
    }
    if (diff.inMinutes < 60) {
      return L10n.t('aiops.ago.min', {'n': '${diff.inMinutes}'});
    }
    if (diff.inHours < 24) {
      return L10n.t('aiops.ago.hour', {'n': '${diff.inHours}'});
    }
    return L10n.t('aiops.ago.day', {'n': '${diff.inDays}'});
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('aiops.agents.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            PageHeader(
              title: L10n.t('aiops.agents.title'),
              subtitle: L10n.t('aiops.agents.sub'),
              icon: Icons.visibility_rounded,
              accent: Palette.tangerine,
            ),
            const SizedBox(height: 16),
            if (_loading && _processes.isEmpty && _sessions.isEmpty)
              LoadingState(label: L10n.t('aiops.agents.loading'))
            else ...[
              _sectionTitle(
                context,
                Icons.memory_rounded,
                L10n.t('aiops.agents.processes'),
                _processes.length,
              ),
              const SizedBox(height: 8),
              if (_procError != null)
                _notice(
                  context,
                  L10n.t('aiops.agents.procError', {'error': _procError!}),
                  error: true,
                )
              else if (_processes.isEmpty)
                _notice(context, L10n.t('aiops.agents.noProcesses'))
              else
                for (final process in _processes) ...[
                  _ProcessCard(
                    process: process,
                    busy: _busy,
                    onKill: () => _killProcess(process),
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 14),
              _sectionTitle(
                context,
                Icons.forum_outlined,
                L10n.t('aiops.agents.sessions'),
                _sessions.length,
              ),
              const SizedBox(height: 8),
              if (_sessError != null)
                _notice(
                  context,
                  L10n.t('aiops.agents.sessError', {'error': _sessError!}),
                  error: true,
                )
              else if (_sessions.isEmpty)
                _notice(context, L10n.t('aiops.agents.noSessions'))
              else
                for (final session in _sessions) ...[
                  _SessionCard(
                    session: session,
                    updatedLabel: _ago(session.updated),
                    busy: _busy,
                    onInterrupt: () => _interrupt(session),
                    onDelete: () => _deleteSession(session),
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 10),
              Text(
                L10n.t('aiops.agents.hermesHint'),
                style: context.theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(
    BuildContext context,
    IconData icon,
    String title,
    int count,
  ) {
    return Row(
      children: [
        Icon(icon, size: 18, color: context.theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title, style: context.theme.textTheme.titleMedium),
        ),
        Text('$count', style: context.theme.textTheme.bodySmall),
      ],
    );
  }

  Widget _notice(BuildContext context, String text, {bool error = false}) {
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Text(
        text,
        style: context.theme.textTheme.bodySmall?.copyWith(
          color: error ? Palette.rose : null,
        ),
      ),
    );
  }
}

class _ProcessCard extends StatelessWidget {
  final AgentProcessInfo process;
  final bool busy;
  final VoidCallback onKill;

  const _ProcessCard({
    required this.process,
    required this.busy,
    required this.onKill,
  });

  @override
  Widget build(BuildContext context) {
    final isHermes = process.agent == 'hermes';
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(
                icon: isHermes
                    ? Icons.smart_toy_rounded
                    : Icons.auto_awesome_rounded,
                color: isHermes ? Palette.lavender : Palette.tangerineDeep,
                size: 38,
                radius: 12,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isHermes ? 'Hermes' : 'OpenCode',
                      style: context.theme.textTheme.titleSmall,
                    ),
                    Text(
                      'PID ${process.pid} · ${AgentSupervisionService.formatElapsed(process.elapsedSeconds)}',
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: L10n.t('aiops.agents.kill'),
                onPressed: busy ? null : onKill,
                icon: const Icon(Icons.power_settings_new_rounded),
                color: Palette.rose,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _pill(context, L10n.t('aiops.agents.cpu', {
                'value': process.cpuPercent.toStringAsFixed(1),
              })),
              _pill(context, L10n.t('aiops.agents.mem', {
                'value': process.memPercent.toStringAsFixed(1),
              })),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            process.shortCommand,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(BuildContext context, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: context.theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  final AiSessionInfo session;
  final String updatedLabel;
  final bool busy;
  final VoidCallback onInterrupt;
  final VoidCallback onDelete;

  const _SessionCard({
    required this.session,
    required this.updatedLabel,
    required this.busy,
    required this.onInterrupt,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  session.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.theme.textTheme.titleSmall,
                ),
              ),
              if (session.isChild)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Palette.sky.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    L10n.t('aiops.agents.child'),
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: Palette.sky,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (session.model.isNotEmpty) session.model,
              L10n.t('aiops.agents.updated', {'ago': updatedLabel}),
            ].join(' · '),
            style: context.theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: busy ? null : onInterrupt,
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: Text(L10n.t('aiops.agents.interrupt')),
              ),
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
}
