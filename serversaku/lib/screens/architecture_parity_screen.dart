import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/topology_models.dart';
import '../services/ssh_service.dart';
import '../services/topology_parity.dart';
import '../services/topology_service.dart';
import '../state/app_state.dart';

/// Bandingkan peta arsitektur dua server (mis. produksi vs staging) dan
/// sorot perbedaan node, status, port, image, dan relasinya.
class ArchitectureParityScreen extends StatefulWidget {
  const ArchitectureParityScreen({
    super.key,
    required this.leftGraph,
    required this.leftProfile,
  });

  final TopologyGraph leftGraph;
  final ServerProfile leftProfile;

  @override
  State<ArchitectureParityScreen> createState() =>
      _ArchitectureParityScreenState();
}

class _ArchitectureParityScreenState extends State<ArchitectureParityScreen> {
  List<ServerProfile> _profiles = const [];
  ServerProfile? _selected;
  bool _loadingProfiles = true;
  bool _comparing = false;
  String? _error;
  TopologyGraph? _rightGraph;
  bool _rightFromCache = false;
  bool _swapped = false;
  ParityStatus? _filter;

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    final profiles = await context.read<AppState>().store.loadProfiles();
    if (!mounted) return;
    final others =
        profiles
            .where(
              (profile) =>
                  profile.host != widget.leftProfile.host ||
                  profile.port != widget.leftProfile.port,
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    setState(() {
      _profiles = others;
      _selected = others.isEmpty ? null : others.first;
      _loadingProfiles = false;
    });
  }

  Future<void> _compare() async {
    final profile = _selected;
    if (profile == null || _comparing) return;
    setState(() {
      _comparing = true;
      _error = null;
    });
    final state = context.read<AppState>();
    final key = '${profile.host}:${profile.port}';
    final ssh = SshService();
    setState(() {
      _rightGraph = null;
      _rightFromCache = false;
    });
    try {
      await ssh
          .connect(profile, verifyHost: (_, __) async => false)
          .timeout(const Duration(seconds: 25));
      final services =
          await state.store.loadServicesFor(key) ?? state.services;
      final graph = await TopologyService(ssh)
          .load(profile: profile, services: services)
          .timeout(const Duration(seconds: 60));
      await state.store.saveTopologyCache(key, jsonEncode(graph.toJson()));
      if (!mounted) return;
      setState(() {
        _rightGraph = graph;
        _rightFromCache = false;
      });
    } catch (error) {
      final cached = await state.store.loadTopologyCache(key);
      TopologyGraph? graph;
      if (cached != null) {
        try {
          graph = TopologyGraph.fromJson(
            jsonDecode(cached) as Map<String, dynamic>,
          );
        } catch (_) {
          graph = null;
        }
      }
      if (!mounted) return;
      setState(() {
        _error = errText(error);
        if (graph != null) {
          _rightGraph = graph;
          _rightFromCache = true;
        }
      });
    } finally {
      ssh.disconnect();
      if (mounted) setState(() => _comparing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final right = _rightGraph;
    final result = right == null
        ? null
        : TopologyParity.compare(
            _swapped ? right : widget.leftGraph,
            _swapped ? widget.leftGraph : right,
          );
    final leftLabel = _swapped
        ? (right?.serverLabel ?? '')
        : widget.leftProfile.name;
    final rightLabel = _swapped
        ? widget.leftProfile.name
        : (_selected?.name ?? right?.serverLabel ?? '');
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('parity.title')),
        actions: [
          if (result != null)
            IconButton(
              tooltip: L10n.t('parity.swap'),
              onPressed: () => setState(() => _swapped = !_swapped),
              icon: const Icon(Icons.swap_horiz_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          PageHeader(
            eyebrow: 'parity',
            icon: Icons.compare_arrows_rounded,
            title: L10n.t('parity.title'),
            subtitle: L10n.t('parity.subtitle'),
          ),
          const SizedBox(height: 14),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${L10n.t('parity.left')}: ${widget.leftProfile.name}',
                  style: context.theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${widget.leftProfile.host}:${widget.leftProfile.port}',
                  style: context.theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                if (_loadingProfiles)
                  const LinearProgressIndicator()
                else if (_profiles.isEmpty)
                  Text(
                    L10n.t('parity.noServers'),
                    style: context.theme.textTheme.bodySmall,
                  )
                else ...[
                  DropdownButtonFormField<ServerProfile>(
                    initialValue: _selected,
                    decoration: InputDecoration(
                      labelText: L10n.t('parity.chooseServer'),
                    ),
                    items: [
                      for (final profile in _profiles)
                        DropdownMenuItem(
                          value: profile,
                          child: Text(
                            '${profile.name} • ${profile.host}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() => _selected = value),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _comparing ? null : _compare,
                    icon: _comparing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.compare_arrows_rounded),
                    label: Text(
                      _comparing
                          ? L10n.t('parity.loading')
                          : L10n.t('parity.compare'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            SoftCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: Palette.rose,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _rightFromCache
                              ? L10n.t('parity.cacheNote')
                              : L10n.t('parity.error'),
                          style: context.theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _error!,
                          style: context.theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _ServerPill(
                    label: leftLabel,
                    sub: _swapped
                        ? (right?.serverKey ?? '')
                        : '${widget.leftProfile.host}:${widget.leftProfile.port}',
                    color: Palette.sky,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    Icons.compare_arrows_rounded,
                    color: context.theme.textTheme.bodySmall?.color,
                  ),
                ),
                Expanded(
                  child: _ServerPill(
                    label: rightLabel,
                    sub: _swapped
                        ? '${widget.leftProfile.host}:${widget.leftProfile.port}'
                        : (_selected == null
                              ? ''
                              : '${_selected!.host}:${_selected!.port}'),
                    color: Palette.lavender,
                    footer: _rightFromCache ? L10n.t('parity.cached') : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _CountChip(
                  label: L10n.t('parity.all'),
                  count: result.entries.length,
                  color: Palette.inkSoft,
                  selected: _filter == null,
                  onTap: () => setState(() => _filter = null),
                ),
                for (final status in [
                  ParityStatus.changed,
                  ParityStatus.onlyLeft,
                  ParityStatus.onlyRight,
                  ParityStatus.same,
                ])
                  _CountChip(
                    label: L10n.t('parity.status.${status.name}'),
                    count: result.count(status),
                    color: _statusColor(status),
                    selected: _filter == status,
                    onTap: () => setState(
                      () => _filter = _filter == status ? null : status,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (result.entries.isEmpty)
              EmptyState(
                icon: Icons.check_circle_outline_rounded,
                title: L10n.t('parity.noDiff'),
                body: L10n.t('parity.noDiffBody'),
              )
            else
              for (final entry in result.entries)
                if (_filter == null || entry.status == _filter)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _EntryCard(entry: entry),
                  ),
          ],
        ],
      ),
    );
  }
}

class _ServerPill extends StatelessWidget {
  const _ServerPill({
    required this.label,
    required this.sub,
    required this.color,
    this.footer,
  });

  final String label;
  final String sub;
  final Color color;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.bodySmall,
          ),
          if (footer != null)
            Text(
              footer!,
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: Palette.tangerineDeep,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: context.isDark ? 0.30 : 0.18)
              : context.surface.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.7)
                : context.border.withValues(alpha: 0.6),
          ),
        ),
        child: Text(
          '$label $count',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: selected ? color : context.theme.textTheme.bodySmall?.color,
          ),
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry});

  final ParityEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(entry.status);
    final node = entry.left ?? entry.right;
    return SoftCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(
                icon: _layerIcon(entry.layer),
                color: color,
                size: 34,
                radius: 11,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.label,
                      style: context.theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${L10n.t('topo.layer.${entry.layer.name}')} • '
                      '${L10n.t('parity.status.${entry.status.name}')}',
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (entry.fields.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${entry.fields.length}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
            ],
          ),
          if (entry.status != ParityStatus.changed && node != null) ...[
            const SizedBox(height: 8),
            Text(
              node.subtitle,
              style: context.theme.textTheme.bodySmall,
            ),
          ],
          for (final field in entry.fields)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _fieldName(field.name),
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _ValueBox(
                          value: field.left,
                          color: Palette.sky,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: context.theme.textTheme.bodySmall?.color,
                        ),
                      ),
                      Expanded(
                        child: _ValueBox(
                          value: field.right,
                          color: Palette.lavender,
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

class _ValueBox extends StatelessWidget {
  const _ValueBox({required this.value, required this.color});

  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        value.isEmpty ? '—' : value,
        style: context.theme.textTheme.bodySmall?.copyWith(
          fontFamily: 'monospace',
          fontSize: 11,
        ),
      ),
    );
  }
}

Color _statusColor(ParityStatus status) => switch (status) {
  ParityStatus.same => Palette.pine,
  ParityStatus.changed => Palette.tangerine,
  ParityStatus.onlyLeft => Palette.sky,
  ParityStatus.onlyRight => Palette.lavender,
};

IconData _layerIcon(TopologyLayer layer) => switch (layer) {
  TopologyLayer.internet => Icons.public_rounded,
  TopologyLayer.domain => Icons.language_rounded,
  TopologyLayer.proxy => Icons.router_rounded,
  TopologyLayer.site => Icons.web_rounded,
  TopologyLayer.upstream => Icons.north_east_rounded,
  TopologyLayer.database => Icons.storage_rounded,
};

String _fieldName(String name) {
  final key = 'parity.field.$name';
  final value = L10n.t(key);
  return value == key ? name : value;
}
