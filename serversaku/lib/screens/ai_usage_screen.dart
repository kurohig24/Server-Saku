import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ai_ops_models.dart';
import '../services/ai_usage_service.dart';
import '../state/app_state.dart';

class AiUsageScreen extends StatefulWidget {
  const AiUsageScreen({super.key});

  @override
  State<AiUsageScreen> createState() => _AiUsageScreenState();
}

class _AiUsageScreenState extends State<AiUsageScreen> {
  List<AiUsageRecord> _records = const [];
  bool _loading = true;
  int _range = 7;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = context.read<AppState>().store;
    try {
      final records = await store.loadAiUsage();
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  DateTime? _since(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    switch (_range) {
      case 0:
        return today;
      case 7:
        return today.subtract(const Duration(days: 6));
      case 30:
        return today.subtract(const Duration(days: 29));
      default:
        return null;
    }
  }

  Future<void> _clear() async {
    final ok = await confirmRisk(
      context,
      title: L10n.t('aiops.usage.clearTitle'),
      body: L10n.t('aiops.usage.clearBody'),
      confirmLabel: L10n.t('aiops.usage.clear'),
    );
    if (!ok || !mounted) return;
    await context.read<AppState>().store.saveAiUsage(const []);
    if (!mounted) return;
    setState(() => _records = const []);
    snack(context, L10n.t('aiops.usage.cleared'));
  }

  String _fmtTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(time.day)}/${two(time.month)} ${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final since = _since(now);
    final summary = AiUsageService.summarize(_records, since: since);
    final byModel = AiUsageService.byModel(_records, since: since);
    final byAgent = AiUsageService.byAgent(_records, since: since);
    final daily = AiUsageService.daily(_records, days: 7, now: now);
    final filtered = since == null
        ? _records
        : _records.where((r) => !r.time.isBefore(since)).toList();
    final modelEntries = byModel.entries.toList()
      ..sort((a, b) => b.value.costUsd.compareTo(a.value.costUsd));
    final recent = filtered.take(30).toList();
    final maxDaily = daily.fold<int>(
      0,
      (max, item) =>
          item.summary.totalTokens > max ? item.summary.totalTokens : max,
    );
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('aiops.usage.title')),
        actions: [
          if (_records.isNotEmpty)
            IconButton(
              tooltip: L10n.t('aiops.usage.clear'),
              onPressed: _clear,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            PageHeader(
              title: L10n.t('aiops.usage.title'),
              subtitle: L10n.t('aiops.usage.sub'),
              icon: Icons.insights_rounded,
              accent: Palette.pine,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in const [
                  (0, 'aiops.usage.today'),
                  (7, 'aiops.usage.week'),
                  (30, 'aiops.usage.month'),
                  (-1, 'aiops.usage.all'),
                ])
                  ChoiceChip(
                    label: Text(L10n.t(option.$2)),
                    selected: _range == option.$1,
                    onSelected: (_) => setState(() => _range = option.$1),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading)
              LoadingState(label: L10n.t('aiops.usage.loading'))
            else if (_records.isEmpty)
              EmptyState(
                icon: Icons.insights_rounded,
                title: L10n.t('aiops.usage.empty'),
                body: L10n.t('aiops.usage.emptyBody'),
                color: Palette.pine,
              )
            else ...[
              SoftCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      L10n.t('aiops.usage.cost'),
                      style: context.theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AiUsageService.formatCost(summary.costUsd),
                      style: context.theme.textTheme.headlineMedium?.copyWith(
                        color: Palette.pine,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _Stat(
                            label: L10n.t('aiops.usage.tokens'),
                            value: AiUsageService.formatTokens(
                              summary.totalTokens,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _Stat(
                            label: L10n.t('aiops.usage.calls'),
                            value: '${summary.calls}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      L10n.t('aiops.usage.inOut', {
                        'input': AiUsageService.formatTokens(
                          summary.inputTokens,
                        ),
                        'output': AiUsageService.formatTokens(
                          summary.outputTokens,
                        ),
                      }),
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SoftCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      L10n.t('aiops.usage.daily'),
                      style: context.theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 96,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final item in daily)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: Tooltip(
                                  message:
                                      '${_fmtTime(item.day)} · '
                                      '${AiUsageService.formatTokens(item.summary.totalTokens)} '
                                      '· ${AiUsageService.formatCost(item.summary.costUsd)}',
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: FractionallySizedBox(
                                            heightFactor: maxDaily == 0
                                                ? 0.04
                                                : (item
                                                              .summary
                                                              .totalTokens /
                                                          maxDaily)
                                                      .clamp(0.04, 1.0),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: Palette.pine
                                                    .withValues(alpha: 0.55),
                                                borderRadius:
                                                    const BorderRadius.vertical(
                                                      top: Radius.circular(5),
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${item.day.day}',
                                        style: context.theme.textTheme.bodySmall
                                            ?.copyWith(fontSize: 10),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                L10n.t('aiops.usage.byModel'),
                style: context.theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (modelEntries.isEmpty)
                SoftCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    L10n.t('aiops.usage.empty'),
                    style: context.theme.textTheme.bodySmall,
                  ),
                )
              else
                for (final entry in modelEntries) ...[
                  SoftCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        IconBadge(
                          icon: Icons.auto_awesome_rounded,
                          color: Palette.lavender,
                          size: 38,
                          radius: 12,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.key == 'unknown'
                                    ? L10n.t('aiops.usage.modelUnknown')
                                    : entry.key,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${L10n.t('aiops.usage.calls')}: ${entry.value.calls} · '
                                '${AiUsageService.formatTokens(entry.value.totalTokens)} token',
                                style: context.theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AiUsageService.formatCost(entry.value.costUsd),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Palette.pine,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              const SizedBox(height: 8),
              Text(
                L10n.t('aiops.usage.byAgent'),
                style: context.theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (final agent in const ['opencode', 'hermes'])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                agent == 'hermes' ? 'Hermes' : 'OpenCode',
                                style: context.theme.textTheme.bodyMedium,
                              ),
                            ),
                            Text(
                              '${byAgent[agent]?.calls ?? 0} · '
                              '${AiUsageService.formatTokens(byAgent[agent]?.totalTokens ?? 0)} · '
                              '${AiUsageService.formatCost(byAgent[agent]?.costUsd ?? 0)}',
                              style: context.theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                L10n.t('aiops.usage.recent'),
                style: context.theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (recent.isEmpty)
                Text(
                  L10n.t('aiops.usage.empty'),
                  style: context.theme.textTheme.bodySmall,
                )
              else
                for (final record in recent) ...[
                  SoftCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: (record.agent == 'hermes'
                                    ? Palette.lavender
                                    : Palette.tangerineDeep)
                                .withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            record.agent == 'hermes' ? 'Hermes' : 'OpenCode',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: record.agent == 'hermes'
                                  ? Palette.lavender
                                  : Palette.tangerineDeep,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.model.isEmpty
                                    ? L10n.t('aiops.usage.modelUnknown')
                                    : record.model,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.theme.textTheme.bodyMedium,
                              ),
                              Text(
                                '${_fmtTime(record.time)} · '
                                '${AiUsageService.formatTokens(record.totalTokens)} token',
                                style: context.theme.textTheme.bodySmall
                                    ?.copyWith(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          AiUsageService.formatCost(record.costUsd),
                          style: context.theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              const SizedBox(height: 12),
              Text(
                L10n.t('aiops.usage.note'),
                style: context.theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.theme.textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: context.theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
