import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/topology_models.dart';
import '../services/topology_blueprint.dart';
import '../state/app_state.dart';

/// Editor blueprint arsitektur: daftar node yang diharapkan, aturan
/// pencocokan, dan relasi antar node. Disimpan lokal per server.
class ArchitectureBlueprintScreen extends StatefulWidget {
  const ArchitectureBlueprintScreen({
    super.key,
    required this.serverKey,
    this.initial,
    this.currentGraph,
  });

  final String serverKey;
  final ArchitectureBlueprint? initial;
  final TopologyGraph? currentGraph;

  @override
  State<ArchitectureBlueprintScreen> createState() =>
      _ArchitectureBlueprintScreenState();
}

class _ArchitectureBlueprintScreenState
    extends State<ArchitectureBlueprintScreen> {
  ArchitectureBlueprint? _blueprint;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.initial != null) {
      setState(() {
        _blueprint = widget.initial;
        _loading = false;
      });
      return;
    }
    final store = context.read<AppState>().store;
    final raw = await store.loadBlueprint(widget.serverKey);
    if (!mounted) return;
    ArchitectureBlueprint? blueprint;
    if (raw != null && raw.isNotEmpty) {
      try {
        blueprint = ArchitectureBlueprint.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } catch (_) {
        blueprint = null;
      }
    }
    setState(() {
      _blueprint = blueprint;
      _loading = false;
    });
  }

  ArchitectureBlueprint get _draft =>
      _blueprint ??
      ArchitectureBlueprint(
        serverKey: widget.serverKey,
        name: L10n.t('bp.title'),
        updatedAt: DateTime.now(),
      );

  void _update(ArchitectureBlueprint next) {
    setState(() => _blueprint = next);
  }

  Future<void> _save() async {
    final blueprint = _draft.copyWith(updatedAt: DateTime.now());
    await context.read<AppState>().store.saveBlueprint(
      widget.serverKey,
      jsonEncode(blueprint.toJson()),
    );
    if (!mounted) return;
    snack(context, L10n.t('bp.saved'));
    Navigator.of(context).pop(blueprint);
  }

  Future<void> _delete() async {
    final ok = await confirmRisk(
      context,
      title: L10n.t('bp.deleteTitle'),
      body: L10n.t('bp.deleteBody'),
      confirmLabel: L10n.t('common.delete'),
    );
    if (!ok || !mounted) return;
    await context.read<AppState>().store.removeBlueprint(widget.serverKey);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _applyTemplate(BlueprintTemplate template) {
    final current = _draft;
    if (current.nodes.isNotEmpty) {
      _confirmReplace(() {
        _update(template.materialize(widget.serverKey));
      });
      return;
    }
    _update(template.materialize(widget.serverKey));
  }

  void _confirmReplace(VoidCallback action) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L10n.t('bp.replaceTitle')),
        content: Text(L10n.t('bp.replaceBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              action();
            },
            child: Text(L10n.t('bp.replace')),
          ),
        ],
      ),
    );
  }

  Future<void> _editNode([BlueprintNodeSpec? initial]) async {
    final result = await showDialog<BlueprintNodeSpec>(
      context: context,
      builder: (_) => _NodeDialog(initial: initial),
    );
    if (result == null || !mounted) return;
    final draft = _draft;
    final nodes = List<BlueprintNodeSpec>.of(draft.nodes);
    final index = nodes.indexWhere((node) => node.key == result.key);
    if (index >= 0) {
      nodes[index] = result;
    } else {
      nodes.add(result);
    }
    _update(draft.copyWith(nodes: nodes, updatedAt: DateTime.now()));
  }

  void _removeNode(BlueprintNodeSpec spec) {
    final draft = _draft;
    _update(
      draft.copyWith(
        nodes: draft.nodes.where((node) => node.key != spec.key).toList(),
        edges: draft.edges
            .where((edge) => edge.fromKey != spec.key && edge.toKey != spec.key)
            .toList(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> _addEdge() async {
    final draft = _draft;
    if (draft.nodes.length < 2) return;
    final result = await showDialog<BlueprintEdgeSpec>(
      context: context,
      builder: (_) => _EdgeDialog(nodes: draft.nodes),
    );
    if (result == null || !mounted) return;
    if (draft.edges.any(
      (edge) =>
          edge.fromKey == result.fromKey && edge.toKey == result.toKey,
    )) {
      return;
    }
    _update(draft.copyWith(edges: [...draft.edges, result]));
  }

  void _removeEdge(BlueprintEdgeSpec edge) {
    final draft = _draft;
    _update(
      draft.copyWith(
        edges: draft.edges
            .where(
              (item) =>
                  item.fromKey != edge.fromKey || item.toKey != edge.toKey,
            )
            .toList(),
      ),
    );
  }

  String _nodeLabel(String key) {
    for (final node in _draft.nodes) {
      if (node.key == key) return node.label;
    }
    return key;
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('bp.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('common.save'),
            onPressed: _loading ? null : _save,
            icon: const Icon(Icons.save_rounded),
          ),
          IconButton(
            tooltip: L10n.t('common.delete'),
            onPressed: _loading || _blueprint == null ? null : _delete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                PageHeader(
                  eyebrow: 'blueprint',
                  icon: Icons.architecture_rounded,
                  title: L10n.t('bp.title'),
                  subtitle: L10n.t('bp.subtitle'),
                ),
                const SizedBox(height: 14),
                if (widget.currentGraph != null) ...[
                  OutlinedButton.icon(
                    onPressed: () {
                      _confirmReplace(() {
                        _update(
                          TopologyBlueprint.fromGraph(
                            widget.currentGraph!,
                            name: L10n.t('bp.fromMapName'),
                          ),
                        );
                      });
                    },
                    icon: const Icon(Icons.auto_awesome_motion_rounded),
                    label: Text(L10n.t('bp.fromMap')),
                  ),
                  const SizedBox(height: 14),
                ],
                Text(
                  L10n.t('bp.templates'),
                  style: context.theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final template in BlueprintTemplates.all)
                      ActionChip(
                        label: Text(_templateName(template)),
                        avatar: const Icon(Icons.auto_fix_high_rounded, size: 16),
                        onPressed: () => _applyTemplate(template),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        L10n.t('bp.nodes', {'count': '${draft.nodes.length}'}),
                        style: context.theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: L10n.t('bp.addNode'),
                      onPressed: _editNode,
                      icon: const Icon(Icons.add_circle_outline_rounded),
                    ),
                  ],
                ),
                if (draft.nodes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      L10n.t('bp.emptyNodes'),
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                for (final node in draft.nodes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SoftCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          IconBadge(
                            icon: _kindIcon(node.kind),
                            color: _layerColor(node.layer),
                            size: 38,
                            radius: 12,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  node.label,
                                  style: context.theme.textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _ruleSummary(node),
                                  style: context.theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: (node.required
                                      ? Palette.tangerine
                                      : context.theme.textTheme.bodySmall?.color ??
                                            Palette.inkSoft)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              node.required
                                  ? L10n.t('bp.required')
                                  : L10n.t('bp.optional'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: node.required
                                    ? Palette.tangerineDeep
                                    : context.theme
                                          .textTheme
                                          .bodySmall
                                          ?.color,
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') _editNode(node);
                              if (value == 'delete') _removeNode(node);
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(L10n.t('bp.edit')),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(L10n.t('common.delete')),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        L10n.t('bp.edges', {'count': '${draft.edges.length}'}),
                        style: context.theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: L10n.t('bp.addEdge'),
                      onPressed: _addEdge,
                      icon: const Icon(Icons.add_link_rounded),
                    ),
                  ],
                ),
                if (draft.edges.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      L10n.t('bp.emptyEdges'),
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                for (final edge in draft.edges)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SoftCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_nodeLabel(edge.fromKey)}  →  '
                              '${_nodeLabel(edge.toKey)}',
                              style: context.theme.textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton(
                            onPressed: () => _removeEdge(edge),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  String _templateName(BlueprintTemplate template) {
    final key = 'bp.tpl.${template.id}';
    final value = L10n.t(key);
    return value == key ? template.name : value;
  }

  String _ruleSummary(BlueprintNodeSpec spec) {
    final parts = <String>[
      if (spec.domain.isNotEmpty)
        '${L10n.t('bp.ruleDomain')} = ${spec.domain}',
      if (spec.kind != null)
        '${L10n.t('bp.ruleKind')} = ${_kindLabel(spec.kind!)}',
      if (spec.labelContains.isNotEmpty)
        '${L10n.t('bp.ruleContains')} "${spec.labelContains}"',
      if (spec.domain.isEmpty &&
          spec.kind == null &&
          spec.labelContains.isEmpty)
        '${L10n.t('bp.ruleLayer')} ${_layerLabel(spec.layer)}',
    ];
    return parts.join(' • ');
  }
}

String _layerLabel(TopologyLayer layer) => L10n.t('topo.layer.${layer.name}');

String _kindLabel(TopologyNodeKind kind) {
  final key = 'bp.kind.${kind.name}';
  final value = L10n.t(key);
  return value == key ? kind.name : value;
}

TopologyLayer _kindLayer(TopologyNodeKind kind) => switch (kind) {
  TopologyNodeKind.internet => TopologyLayer.internet,
  TopologyNodeKind.domain || TopologyNodeKind.host => TopologyLayer.domain,
  TopologyNodeKind.nginx => TopologyLayer.proxy,
  TopologyNodeKind.site => TopologyLayer.site,
  TopologyNodeKind.service => TopologyLayer.upstream,
  TopologyNodeKind.upstream || TopologyNodeKind.container =>
    TopologyLayer.upstream,
  TopologyNodeKind.database => TopologyLayer.database,
};

Color _layerColor(TopologyLayer layer) => switch (layer) {
  TopologyLayer.internet => Palette.sky,
  TopologyLayer.domain => Palette.tangerine,
  TopologyLayer.proxy => Palette.pine,
  TopologyLayer.site => Palette.lavender,
  TopologyLayer.upstream => const Color(0xFF3E8E7E),
  TopologyLayer.database => Palette.rose,
};

IconData _kindIcon(TopologyNodeKind? kind) => switch (kind) {
  TopologyNodeKind.internet => Icons.public_rounded,
  TopologyNodeKind.domain || TopologyNodeKind.host => Icons.language_rounded,
  TopologyNodeKind.nginx => Icons.router_rounded,
  TopologyNodeKind.site => Icons.web_rounded,
  TopologyNodeKind.upstream => Icons.north_east_rounded,
  TopologyNodeKind.service => Icons.settings_suggest_rounded,
  TopologyNodeKind.container => Icons.widgets_rounded,
  TopologyNodeKind.database => Icons.storage_rounded,
  null => Icons.help_outline_rounded,
};

class _NodeDialog extends StatefulWidget {
  const _NodeDialog({this.initial});

  final BlueprintNodeSpec? initial;

  @override
  State<_NodeDialog> createState() => _NodeDialogState();
}

class _NodeDialogState extends State<_NodeDialog> {
  late final TextEditingController _label;
  late final TextEditingController _domain;
  late final TextEditingController _contains;
  late TopologyLayer _layer;
  TopologyNodeKind? _kind;
  bool _required = true;

  @override
  void initState() {
    super.initState();
    _label = TextEditingController(text: widget.initial?.label ?? '');
    _domain = TextEditingController(text: widget.initial?.domain ?? '');
    _contains = TextEditingController(
      text: widget.initial?.labelContains ?? '',
    );
    _layer = widget.initial?.layer ?? TopologyLayer.site;
    _kind = widget.initial?.kind;
    _required = widget.initial?.required ?? true;
  }

  @override
  void dispose() {
    _label.dispose();
    _domain.dispose();
    _contains.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initial == null ? L10n.t('bp.addNode') : L10n.t('bp.editNode'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _label,
              decoration: InputDecoration(labelText: L10n.t('bp.nodeLabel')),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<TopologyLayer>(
              initialValue: _layer,
              decoration: InputDecoration(labelText: L10n.t('bp.layer')),
              items: [
                for (final layer in TopologyLayer.values)
                  DropdownMenuItem(
                    value: layer,
                    child: Text(_layerLabel(layer)),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _layer = value);
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<TopologyNodeKind?>(
              initialValue: _kind,
              decoration: InputDecoration(labelText: L10n.t('bp.kind')),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(L10n.t('bp.kindAny')),
                ),
                for (final kind in TopologyNodeKind.values)
                  DropdownMenuItem(
                    value: kind,
                    child: Text(_kindLabel(kind)),
                  ),
              ],
              onChanged: (value) => setState(() => _kind = value),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _domain,
              decoration: InputDecoration(
                labelText: L10n.t('bp.domain'),
                hintText: 'app.example.com',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _contains,
              decoration: InputDecoration(
                labelText: L10n.t('bp.contains'),
                hintText: 'PHP-FPM',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _required,
              onChanged: (value) => setState(() => _required = value),
              title: Text(L10n.t('bp.required')),
              subtitle: Text(L10n.t('bp.requiredHint')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(L10n.t('common.cancel')),
        ),
        FilledButton(
          onPressed: () {
            final label = _label.text.trim();
            if (label.isEmpty) return;
            final key = widget.initial?.key ?? 'n${DateTime.now().microsecondsSinceEpoch}';
            Navigator.pop(
              context,
              BlueprintNodeSpec(
                key: key,
                label: label,
                layer: _kind == null ? _layer : _kindLayer(_kind!),
                kind: _kind,
                domain: _domain.text.trim(),
                labelContains: _contains.text.trim(),
                required: _required,
              ),
            );
          },
          child: Text(L10n.t('common.save')),
        ),
      ],
    );
  }
}

class _EdgeDialog extends StatefulWidget {
  const _EdgeDialog({required this.nodes});

  final List<BlueprintNodeSpec> nodes;

  @override
  State<_EdgeDialog> createState() => _EdgeDialogState();
}

class _EdgeDialogState extends State<_EdgeDialog> {
  late String _from;
  late String _to;

  @override
  void initState() {
    super.initState();
    _from = widget.nodes.first.key;
    _to = widget.nodes.length > 1 ? widget.nodes[1].key : widget.nodes.first.key;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(L10n.t('bp.addEdge')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _from,
            decoration: InputDecoration(labelText: L10n.t('bp.edgeFrom')),
            items: [
              for (final node in widget.nodes)
                DropdownMenuItem(value: node.key, child: Text(node.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _from = value);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _to,
            decoration: InputDecoration(labelText: L10n.t('bp.edgeTo')),
            items: [
              for (final node in widget.nodes)
                DropdownMenuItem(value: node.key, child: Text(node.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _to = value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(L10n.t('common.cancel')),
        ),
        FilledButton(
          onPressed: _from == _to
              ? null
              : () => Navigator.pop(
                  context,
                  BlueprintEdgeSpec(fromKey: _from, toKey: _to),
                ),
          child: Text(L10n.t('common.save')),
        ),
      ],
    );
  }
}
