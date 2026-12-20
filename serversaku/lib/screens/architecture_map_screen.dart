import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/glass.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ops_models.dart';
import '../data/topology_models.dart';
import '../services/topology_ai_context.dart';
import '../services/topology_audit.dart';
import '../services/topology_blueprint.dart';
import '../services/topology_demo.dart';
import '../services/topology_html_exporter.dart';
import '../services/topology_service.dart';
import '../state/app_state.dart';
import 'ai_chat_screen.dart';
import 'architecture_blueprint_screen.dart';
import 'architecture_parity_screen.dart';
import 'docker_screen.dart';
import 'domain_dns_screen.dart';
import 'nginx_sites_screen.dart';
import 'services_screen.dart';
import 'web_apps_screen.dart';

/// Peta arsitektur server otomatis: Internet → Domain → Nginx → Situs →
/// Upstream/Container → Database. Bisa di-zoom/geser, diketuk per node, dan
/// diekspor sebagai PNG.
class ArchitectureMapScreen extends StatefulWidget {
  const ArchitectureMapScreen({super.key, this.demo = false});

  /// Mode contoh: memakai graf fiktif tanpa SSH supaya pengguna baru bisa
  /// mencoba peta sebelum punya server. Aksi yang butuh koneksi dinonaktifkan.
  final bool demo;

  @override
  State<ArchitectureMapScreen> createState() => _ArchitectureMapScreenState();
}

class _ArchitectureMapScreenState extends State<ArchitectureMapScreen> {
  final _exportKey = GlobalKey();
  final _transform = TransformationController();
  TopologyGraph? _graph;
  TopologyLayout? _layout;
  TopologySources? _sources;
  bool _loading = true;
  bool _exporting = false;
  bool _fromCache = false;
  String? _error;
  String _serverKey = '';
  TopologyViewMode _viewMode = TopologyViewMode.web;
  Set<String>? _highlighted;
  Size? _viewport;
  ArchitectureBlueprint? _blueprint;
  BlueprintCompareResult? _compare;
  bool _compareActive = false;
  ReliabilityReport? _audit;

  @override
  void initState() {
    super.initState();
    if (widget.demo) {
      _viewMode = TopologyViewMode.all;
      _serverKey = 'demo';
      _sources = const TopologySources(listeners: TopologyDemo.listeners);
      _loadDemo();
    } else {
      _loadBlueprint();
      _load();
    }
  }

  /// Isi peta dari graf contoh; tidak menyentuh SSH maupun cache server.
  void _loadDemo() {
    final graph = TopologyDemo.graph(_viewMode);
    _applyGraph(graph);
    _loading = false;
    _error = null;
    _fromCache = false;
    // Setelah frame pertama, pusatkan seluruh graf supaya pengguna baru
    // langsung melihat alurnya utuh, bukan hanya node paling kiri.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fitToScreen();
    });
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  Future<void> _loadBlueprint() async {
    final state = context.read<AppState>();
    final key =
        state.serverKey ?? '${state.profile?.host}:${state.profile?.port}';
    final raw = await state.store.loadBlueprint(key);
    if (raw == null || raw.isEmpty || !mounted) return;
    try {
      final blueprint = ArchitectureBlueprint.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      setState(() => _blueprint = blueprint);
    } catch (_) {
      // Blueprint rusak diabaikan; pengguna bisa membuat yang baru.
    }
  }

  Future<void> _load() async {
    if (widget.demo) {
      setState(_loadDemo);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = context.read<AppState>();
    final key =
        state.serverKey ?? '${state.profile?.host}:${state.profile?.port}';
    _serverKey = key;
    final store = state.store;

    // Tampilkan cache dulu supaya peta tetap terbaca saat SSH lambat/gagal.
    if (_graph == null) {
      final cached = await store.loadTopologyCache(key);
      if (cached != null && cached.isNotEmpty && mounted) {
        try {
          final graph = TopologyGraph.fromJson(
            jsonDecode(cached) as Map<String, dynamic>,
          );
          setState(() {
            _fromCache = true;
            _applyGraph(graph);
          });
        } catch (_) {
          // Cache rusak: abaikan.
        }
      }
    }

    try {
      final service = TopologyService(state.ssh);
      final sources = await service.fetchSources();
      final graph = TopologyService.buildGraph(
        profile: state.profile,
        services: state.services,
        sites: sources.sites,
        webApps: sources.webApps,
        docker: sources.docker,
        listeners: sources.listeners,
        warnings: sources.warnings,
        viewMode: _viewMode,
      );
      await store.saveTopologyCache(key, jsonEncode(graph.toJson()));
      if (!mounted) return;
      setState(() {
        _sources = sources;
        _fromCache = false;
        _loading = false;
        _error = null;
        _applyGraph(graph);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errText(e);
        _loading = false;
      });
    }
  }

  /// Pasang graf baru + hitung ulang layout (termasuk ghost node blueprint).
  void _applyGraph(TopologyGraph graph) {
    _graph = graph;
    _compareActive = _compareActive && _blueprint != null;
    _compare = _compareActive && _blueprint != null
        ? TopologyBlueprint.compare(_blueprint!, graph)
        : null;
    _highlighted = null;
    _layout = TopologyLayout.compute(_displayGraph);
  }

  /// Graf yang digambar: node blueprint yang hilang ditambah sebagai ghost.
  TopologyGraph get _displayGraph {
    final graph = _graph!;
    final compare = _compare;
    if (compare == null || compare.missing.isEmpty) return graph;
    final ghosts = <TopologyNode>[
      for (final missing in compare.missing)
        TopologyNode(
          id: 'ghost:${missing.spec.key}',
          label: missing.spec.label,
          subtitle: L10n.t('bp.expected'),
          layer: missing.spec.layer,
          kind: TopologyNodeKind.service,
          status: 'ghost',
        ),
    ];
    return TopologyGraph(
      nodes: [...graph.nodes, ...ghosts],
      edges: graph.edges,
      generatedAt: graph.generatedAt,
      serverKey: graph.serverKey,
      serverLabel: graph.serverLabel,
      viewMode: graph.viewMode,
      warnings: graph.warnings,
    );
  }

  Map<String, String> get _badges {
    final compare = _compare;
    if (compare == null) return const {};
    final badges = <String, String>{};
    for (final result in compare.nodes) {
      final actual = result.actual;
      if (actual == null) continue;
      badges[actual.id] = switch (result.status) {
        BlueprintMatchStatus.matched => '✓',
        BlueprintMatchStatus.mismatch => '!',
        BlueprintMatchStatus.missing => '+',
      };
    }
    for (final node in compare.unexpected) {
      badges[node.id] = '!';
    }
    return badges;
  }

  Future<void> _setViewMode(TopologyViewMode mode) async {
    if (_viewMode == mode) return;
    setState(() => _viewMode = mode);
    await _load();
  }

  void _highlightNode(TopologyNode node) {
    final graph = _graph;
    if (graph == null) return;
    setState(() => _highlighted = graph.downstreamOf(node.id));
  }

  void _fitToScreen() {
    final layout = _layout;
    final viewport = _viewport;
    if (layout == null || viewport == null) return;
    final scale = math
        .min(
          viewport.width / layout.canvasSize.width,
          viewport.height / layout.canvasSize.height,
        )
        .clamp(0.45, 2.6);
    final tx = (viewport.width - layout.canvasSize.width * scale) / 2;
    final ty = (viewport.height - layout.canvasSize.height * scale) / 2;
    _transform.value = Matrix4.identity()
      ..translate(tx, ty)
      ..scale(scale);
  }

  String _timeLabel(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    final now = DateTime.now();
    final sameDay =
        now.year == time.year && now.month == time.month && now.day == time.day;
    final clock = '${two(time.hour)}:${two(time.minute)}';
    return sameDay ? clock : '${two(time.day)}/${two(time.month)} $clock';
  }

  Future<void> _exportHtml() async {
    final graph = _graph;
    if (graph == null) return;
    var technical = false;
    var address = false;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ctx.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  L10n.t('topo.html.title'),
                  style: ctx.theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  L10n.t('topo.html.subtitle'),
                  style: ctx.theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: technical,
                  onChanged: (value) => setSheet(() => technical = value),
                  title: Text(L10n.t('topo.html.includeTech')),
                  subtitle: Text(L10n.t('topo.html.includeTechSub')),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: address,
                  onChanged: (value) => setSheet(() => address = value),
                  title: Text(L10n.t('topo.html.includeAddress')),
                  subtitle: Text(L10n.t('topo.html.includeAddressSub')),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(ctx, true),
                    icon: const Icon(Icons.html_rounded),
                    label: Text(L10n.t('topo.html.export')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final html = TopologyHtmlExporter.build(
        graph,
        options: TopologyHtmlOptions(
          includeTechnicalDetails: technical,
          includeAddress: address,
          auditSummary: _auditSummary(),
          blueprintSummary: _blueprintSummary(),
        ),
      );
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/arsitektur');
      if (!await folder.exists()) await folder.create(recursive: true);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${folder.path}/arsitektur-$stamp.html');
      await file.writeAsString(html, flush: true);
      if (!mounted) return;
      snack(context, L10n.t('topo.html.exported', {'path': file.path}));
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('topo.exportFailed', {'error': errText(e)}));
    }
  }

  String _auditSummary() {
    final audit = _audit;
    if (audit == null) return '';
    return L10n.t('topo.auditSummary', {
      'critical': '${audit.criticalCount}',
      'warning': '${audit.warningCount}',
    });
  }

  String _blueprintSummary() {
    final compare = _compare;
    if (compare == null) return '';
    return L10n.t('topo.blueprintSummary', {
      'matched': '${compare.matchedCount}',
      'missing': '${compare.missingCount}',
      'mismatch': '${compare.mismatchCount}',
      'unexpected': '${compare.unexpected.length}',
    });
  }

  Future<void> _openAudit() async {
    final graph = _graph;
    if (graph == null) return;
    final state = context.read<AppState>();
    final report = TopologyAudit.analyze(
      graph,
      services: state.services,
      docker: _sources?.docker ?? const DockerOverview(available: false),
      listeners: _sources?.listeners ?? const [],
    );
    setState(() => _audit = report);
    if (!mounted) return;
    final result = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _AuditSheet(report: report),
    );
    if (!mounted || result == null) return;
    if (result == 'ai') {
      await _askAi(question: L10n.t('topo.aiPrompt.spof'), audit: report);
    } else if (result is List<String>) {
      setState(() => _highlighted = result.toSet());
    }
  }

  Future<void> _openBlueprintMenu() async {
    final graph = _graph;
    if (graph == null || !mounted) return;
    if (_blueprint == null) {
      await _openBlueprintEditor();
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.compare_arrows_rounded),
              title: Text(
                _compareActive
                    ? L10n.t('bp.hideCompare')
                    : L10n.t('bp.showCompare'),
              ),
              onTap: () => Navigator.pop(ctx, 'compare'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: Text(L10n.t('bp.edit')),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.auto_awesome_motion_rounded),
              title: Text(L10n.t('bp.fromMap')),
              onTap: () => Navigator.pop(ctx, 'fromMap'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: Text(L10n.t('bp.delete')),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    final store = context.read<AppState>().store;
    switch (choice) {
      case 'compare':
        setState(() {
          _compareActive = !_compareActive;
          _compare = _compareActive
              ? TopologyBlueprint.compare(_blueprint!, graph)
              : null;
          _layout = TopologyLayout.compute(_displayGraph);
        });
      case 'edit':
        await _openBlueprintEditor();
      case 'fromMap':
        final blueprint = TopologyBlueprint.fromGraph(
          graph,
          name: L10n.t('bp.fromMapName'),
        );
        await store.saveBlueprint(_serverKey, jsonEncode(blueprint.toJson()));
        if (!mounted) return;
        setState(() {
          _blueprint = blueprint;
          _compareActive = true;
          _compare = TopologyBlueprint.compare(blueprint, graph);
          _layout = TopologyLayout.compute(_displayGraph);
        });
      case 'delete':
        await store.removeBlueprint(_serverKey);
        if (!mounted) return;
        setState(() {
          _blueprint = null;
          _compare = null;
          _compareActive = false;
          _layout = TopologyLayout.compute(_displayGraph);
        });
    }
  }

  Future<void> _openBlueprintEditor() async {
    final graph = _graph;
    if (graph == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ArchitectureBlueprintScreen(
          serverKey: _serverKey,
          initial: _blueprint,
          currentGraph: graph,
        ),
      ),
    );
    if (!mounted) return;
    final store = context.read<AppState>().store;
    final raw = await store.loadBlueprint(_serverKey);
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
    if (!mounted) return;
    setState(() {
      _blueprint = blueprint;
      _compareActive = blueprint != null && _compareActive;
      _compare = _compareActive
          ? TopologyBlueprint.compare(blueprint!, _graph!)
          : null;
      _layout = TopologyLayout.compute(_displayGraph);
    });
  }

  Future<void> _openParity() async {
    final graph = _graph;
    final profile = context.read<AppState>().profile;
    if (graph == null || profile == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            ArchitectureParityScreen(leftGraph: graph, leftProfile: profile),
      ),
    );
  }

  Future<void> _openAiMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final key in const ['explain', 'spof', 'improve'])
              ListTile(
                leading: Icon(switch (key) {
                  'explain' => Icons.school_rounded,
                  'spof' => Icons.health_and_safety_rounded,
                  _ => Icons.build_circle_rounded,
                }),
                title: Text(L10n.t('topo.aiPrompt.$key')),
                onTap: () => Navigator.pop(ctx, key),
              ),
            ListTile(
              leading: const Icon(Icons.edit_note_rounded),
              title: Text(L10n.t('topo.aiPrompt.custom')),
              onTap: () => Navigator.pop(ctx, 'custom'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'custom') {
      final controller = TextEditingController();
      final text = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(L10n.t('topo.aiPrompt.custom')),
          content: TextField(
            controller: controller,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: L10n.t('topo.aiPrompt.customHint'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(L10n.t('common.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: Text(L10n.t('topo.aiOpen')),
            ),
          ],
        ),
      );
      controller.dispose();
      if (text == null || text.isEmpty) return;
      await _askAi(question: text);
      return;
    }
    await _askAi(question: L10n.t('topo.aiPrompt.$choice'));
  }

  Future<void> _askAi({
    String? question,
    ReliabilityReport? audit,
    String? focusNodeId,
  }) async {
    final graph = _graph;
    if (graph == null) return;
    final contextText = TopologyAiContext.build(
      graph,
      focusNodeId: focusNodeId,
      audit: audit ?? _audit,
      blueprint: _compare,
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AiChatScreen(
          initialContext: contextText,
          initialPrompt: question ?? L10n.t('topo.aiPrompt.explain'),
        ),
      ),
    );
  }

  Future<void> _exportPng() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final boundary =
          _exportKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('Map is not ready');
      final image = await boundary.toImage(pixelRatio: 2.4);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('PNG encode failed');
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/arsitektur');
      if (!await folder.exists()) await folder.create(recursive: true);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${folder.path}/arsitektur-$stamp.png');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      if (!mounted) return;
      snack(context, L10n.t('topo.exported', {'path': file.path}));
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('topo.exportFailed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _openNode(TopologyNode node) async {
    final c = GlassColors.of(context);
    TopologyAction? chosen;
    var highlight = false;
    var askAi = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ctx.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    IconBadge(
                      icon: _nodeIcon(node.kind),
                      color: _nodeColor(node.kind),
                      size: 46,
                      radius: 15,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            node.label,
                            style: ctx.theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            node.subtitle,
                            style: ctx.theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pill(ctx, _layerLabel(node.layer), c.accentAlt),
                    if (node.status != null)
                      _pill(
                        ctx,
                        _statusLabel(node.status!),
                        node.status == 'active' || node.status == 'running'
                            ? Palette.pine
                            : Palette.rose,
                      ),
                  ],
                ),
                if (node.facts.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    L10n.t('topo.facts'),
                    style: ctx.theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  SoftCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        for (final entry in node.facts.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 104,
                                  child: Text(
                                    entry.key,
                                    style: ctx.theme.textTheme.bodySmall,
                                  ),
                                ),
                                Expanded(
                                  child: SelectableText(
                                    entry.value,
                                    style: ctx.theme.textTheme.bodyMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (node.actions.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    L10n.t('topo.actions'),
                    style: ctx.theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final action in node.actions)
                        FilledButton.tonalIcon(
                          onPressed: () {
                            chosen = action;
                            Navigator.pop(ctx);
                          },
                          icon: Icon(_actionIcon(action), size: 18),
                          label: Text(_actionLabel(action)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        highlight = true;
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.blur_circular_rounded, size: 18),
                      label: Text(L10n.t('topo.highlight')),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () {
                        askAi = true;
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: Text(L10n.t('topo.aiNode')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    if (highlight) {
      _highlightNode(node);
      return;
    }
    if (askAi) {
      await _askAi(
        focusNodeId: node.id,
        question: L10n.t('topo.aiPrompt.node', {'node': node.label}),
      );
      return;
    }
    if (chosen == null) return;
    _runAction(chosen!);
  }

  void _runAction(TopologyAction action) {
    final target = switch (action) {
      TopologyAction.openNginx => const NginxSitesScreen(),
      TopologyAction.openDocker => const DockerScreen(),
      TopologyAction.openWebApps => const WebAppsScreen(),
      TopologyAction.openDomainCheck => const DomainDnsScreen(),
      TopologyAction.openServices => const ServicesScreen(),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => target));
  }

  Widget _pill(BuildContext context, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.20 : 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final graph = _graph;
    final layout = _layout;
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('topo.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('topo.aiMap'),
            onPressed: graph == null || widget.demo ? null : _openAiMenu,
            icon: const Icon(Icons.auto_awesome_rounded),
          ),
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: widget.demo || _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          PopupMenuButton<String>(
            tooltip: L10n.t('topo.export'),
            enabled: !_loading && graph != null,
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
            onSelected: (value) {
              if (value == 'png') _exportPng();
              if (value == 'html') _exportHtml();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'png',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.image_rounded),
                  title: Text(L10n.t('topo.exportPng')),
                ),
              ),
              PopupMenuItem(
                value: 'html',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.html_rounded),
                  title: Text(L10n.t('topo.exportHtml')),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              eyebrow: 'architecture',
              icon: Icons.account_tree_rounded,
              title: L10n.t('topo.title'),
              subtitle: L10n.t('topo.subtitle'),
            ),
            if (widget.demo) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                decoration: BoxDecoration(
                  color: Palette.tangerine.withValues(
                    alpha: context.isDark ? 0.16 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Palette.tangerine.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.science_rounded,
                      size: 18,
                      color: Palette.tangerineDeep,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        L10n.t('demo.banner'),
                        style: context.theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: () => Navigator.of(
                        context,
                      ).pushReplacementNamed('/connect'),
                      child: Text(L10n.t('demo.connect')),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.dns_rounded, size: 16),
                  label: Text(L10n.t('topo.mode.web')),
                  selected: _viewMode == TopologyViewMode.web,
                  onSelected: (_) => _setViewMode(TopologyViewMode.web),
                ),
                ChoiceChip(
                  avatar: const Icon(Icons.lan_rounded, size: 16),
                  label: Text(L10n.t('topo.mode.all')),
                  selected: _viewMode == TopologyViewMode.all,
                  onSelected: (_) => _setViewMode(TopologyViewMode.all),
                ),
                ActionChip(
                  avatar: const Icon(Icons.health_and_safety_rounded, size: 16),
                  label: Text(L10n.t('topo.audit')),
                  onPressed: graph == null ? null : _openAudit,
                ),
                ActionChip(
                  avatar: const Icon(Icons.architecture_rounded, size: 16),
                  label: Text(L10n.t('topo.blueprint')),
                  onPressed: graph == null || widget.demo
                      ? null
                      : _openBlueprintMenu,
                ),
                ActionChip(
                  avatar: const Icon(Icons.compare_arrows_rounded, size: 16),
                  label: Text(L10n.t('topo.parity')),
                  onPressed: graph == null || widget.demo ? null : _openParity,
                ),
              ],
            ),
            if (graph != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: context.theme.textTheme.bodySmall?.color,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${_fromCache ? '${L10n.t('topo.cached')} • ' : ''}'
                      '${L10n.t('topo.lastScan', {'time': _timeLabel(graph.generatedAt)})}',
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            if (graph != null && graph.warnings.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Palette.tangerine.withValues(
                    alpha: context.isDark ? 0.16 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Palette.tangerine.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: Palette.tangerineDeep,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            L10n.t('topo.partialData'),
                            style: context.theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            graph.warnings.join('\n'),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: context.theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (graph != null && _error != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Palette.rose.withValues(
                    alpha: context.isDark ? 0.16 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Palette.rose.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  '${L10n.t('topo.liveFailed')}: $_error',
                  style: context.theme.textTheme.bodySmall,
                ),
              ),
            ],
            if (_highlighted != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.blur_circular_rounded,
                    size: 16,
                    color: Palette.lavender,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      L10n.t('topo.highlightCount', {
                        'count': '${_highlighted!.length}',
                      }),
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _highlighted = null),
                    child: Text(L10n.t('topo.clearHighlight')),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    L10n.t('topo.hint'),
                    style: context.theme.textTheme.bodySmall,
                  ),
                ),
                if (graph != null && !_loading)
                  TextButton.icon(
                    onPressed: _fitToScreen,
                    icon: const Icon(Icons.fit_screen_rounded, size: 18),
                    label: Text(L10n.t('topo.fit')),
                  ),
                if (graph != null && !_loading)
                  IconButton(
                    tooltip: L10n.t('topo.resetZoom'),
                    onPressed: () {
                      _transform.value = Matrix4.identity();
                    },
                    icon: const Icon(
                      Icons.center_focus_strong_rounded,
                      size: 18,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _viewport = constraints.biggest;
                  return SoftCard(
                    padding: const EdgeInsets.all(8),
                    radius: 24,
                    child: _loading
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(),
                                const SizedBox(height: 12),
                                Text(L10n.t('topo.loading')),
                              ],
                            ),
                          )
                        : graph == null || layout == null
                        ? (_error != null
                              ? EmptyState(
                                  icon: Icons.account_tree_outlined,
                                  title: L10n.t('topo.errorTitle'),
                                  body: _error,
                                  action: FilledButton.icon(
                                    onPressed: _load,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: Text(L10n.t('common.refresh')),
                                  ),
                                )
                              : EmptyState(
                                  icon: Icons.account_tree_outlined,
                                  title: L10n.t('topo.emptyTitle'),
                                  body: L10n.t('topo.emptyBody'),
                                ))
                        : _MapCanvas(
                            exportKey: _exportKey,
                            transform: _transform,
                            graph: graph,
                            layout: layout,
                            onNodeTap: _openNode,
                            highlighted: _highlighted,
                            badges: _badges,
                          ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final layer in TopologyLayer.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _LegendChip(
                        label: _layerLabelFor(layer, _viewMode),
                        color: _layerColor(layer),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapCanvas extends StatelessWidget {
  const _MapCanvas({
    required this.exportKey,
    required this.transform,
    required this.graph,
    required this.layout,
    required this.onNodeTap,
    this.highlighted,
    this.badges = const {},
  });

  final GlobalKey exportKey;
  final TransformationController transform;
  final TopologyGraph graph;
  final TopologyLayout layout;
  final ValueChanged<TopologyNode> onNodeTap;
  final Set<String>? highlighted;
  final Map<String, String> badges;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return RepaintBoundary(
      key: exportKey,
      child: ColoredBox(
        color: c.bg,
        child: InteractiveViewer(
          transformationController: transform,
          constrained: false,
          minScale: 0.45,
          maxScale: 2.6,
          boundaryMargin: const EdgeInsets.all(260),
          child: SizedBox(
            width: layout.canvasSize.width,
            height: layout.canvasSize.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _EdgePainter(
                      graph: graph,
                      layout: layout,
                      colors: c,
                      highlighted: highlighted,
                    ),
                  ),
                ),
                for (final node in graph.nodes)
                  if (layout.rects[node.id] != null)
                    Positioned(
                      left: layout.rects[node.id]!.left,
                      top: layout.rects[node.id]!.top,
                      width: layout.rects[node.id]!.width,
                      height: layout.rects[node.id]!.height,
                      child: Opacity(
                        opacity:
                            highlighted == null ||
                                highlighted!.contains(node.id)
                            ? 1
                            : 0.22,
                        child: _NodeCard(
                          node: node,
                          badge: badges[node.id],
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onNodeTap(node);
                          },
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

class _NodeCard extends StatelessWidget {
  const _NodeCard({required this.node, required this.onTap, this.badge});

  final TopologyNode node;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final ghost = node.status == 'ghost';
    final color = ghost ? c.fg3 : _nodeColor(node.kind);
    return Semantics(
      button: true,
      label: '${_layerLabel(node.layer)}: ${node.label}, ${node.subtitle}',
      child: Tooltip(
        message: L10n.t('topo.nodeHint'),
        waitDuration: const Duration(milliseconds: 600),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Ink(
              decoration: BoxDecoration(
                gradient: ghost
                    ? null
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.alphaBlend(
                            color.withValues(alpha: c.isDark ? 0.22 : 0.12),
                            c.glassTop,
                          ),
                          Color.alphaBlend(
                            color.withValues(alpha: c.isDark ? 0.10 : 0.04),
                            c.glassBottom,
                          ),
                        ],
                      ),
                color: ghost ? c.glassTop.withValues(alpha: 0.4) : null,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: color.withValues(
                    alpha: ghost ? 0.5 : (c.isDark ? 0.48 : 0.38),
                  ),
                  width: ghost ? 1.6 : 1.2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: c.isDark ? 0.25 : 0.16),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(_nodeIcon(node.kind), size: 18, color: color),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  node.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.theme.textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              if (node.status != null) ...[
                                const SizedBox(width: 4),
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color:
                                        node.status == 'active' ||
                                            node.status == 'running'
                                        ? Palette.pine
                                        : Palette.rose,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                              if (badge != null) ...[
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (badge == '✓'
                                                ? Palette.pine
                                                : badge == '!'
                                                ? Palette.rose
                                                : Palette.lavender)
                                            .withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    badge!,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      color: badge == '✓'
                                          ? Palette.pine
                                          : badge == '!'
                                          ? Palette.rose
                                          : Palette.lavender,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            node.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.theme.textTheme.bodySmall?.copyWith(
                              height: 1.2,
                              color: c.fg2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: context.theme.textTheme.bodySmall),
      ],
    );
  }
}

class _EdgePainter extends CustomPainter {
  _EdgePainter({
    required this.graph,
    required this.layout,
    required this.colors,
    this.highlighted,
  });

  final TopologyGraph graph;
  final TopologyLayout layout;
  final GlassColors colors;
  final Set<String>? highlighted;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = colors.fg3.withValues(alpha: colors.isDark ? 0.58 : 0.42);
    final fill = Paint()..color = colors.fg3.withValues(alpha: 0.68);
    for (final edge in graph.edges) {
      final from = layout.rects[edge.from];
      final to = layout.rects[edge.to];
      if (from == null || to == null) continue;
      final active =
          highlighted == null ||
          (highlighted!.contains(edge.from) && highlighted!.contains(edge.to));
      final base = colors.isDark ? 0.58 : 0.42;
      line.color = colors.fg3.withValues(alpha: base * (active ? 1 : 0.16));
      fill.color = colors.fg3.withValues(alpha: 0.68 * (active ? 1 : 0.16));
      Offset start;
      Offset end;
      Offset c1;
      Offset c2;
      if (to.left > from.right - 2) {
        start = Offset(from.right, from.center.dy);
        end = Offset(to.left, to.center.dy);
        final dx = (end.dx - start.dx).clamp(28.0, 220.0) * 0.45;
        c1 = Offset(start.dx + dx, start.dy);
        c2 = Offset(end.dx - dx, end.dy);
      } else {
        // Node satu kolom / arah balik: lewat bawah lalu masuk dari atas.
        start = Offset(from.center.dx, from.bottom);
        end = Offset(to.center.dx, to.top);
        final dy = (end.dy - start.dy).abs().clamp(18.0, 120.0) * 0.5;
        c1 = Offset(start.dx, start.dy + dy);
        c2 = Offset(end.dx, end.dy - dy);
      }
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
      canvas.drawPath(path, line);
      _arrow(canvas, end, c2, fill);
      if (edge.label.isNotEmpty && active) {
        final mid = Offset((c1.dx + c2.dx) / 2, (c1.dy + c2.dy) / 2);
        final tp = TextPainter(
          text: TextSpan(
            text: edge.label,
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              color: colors.fg2,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: 110);
        final box = Rect.fromLTWH(
          mid.dx - tp.width / 2 - 3,
          mid.dy - tp.height / 2 - 1,
          tp.width + 6,
          tp.height + 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(4)),
          Paint()
            ..color = Color.alphaBlend(
              colors.bg.withValues(alpha: 0.82),
              colors.bg,
            ),
        );
        tp.paint(canvas, Offset(mid.dx - tp.width / 2, mid.dy - tp.height / 2));
      }
    }
  }

  void _arrow(Canvas canvas, Offset tip, Offset control, Paint paint) {
    final angle = (tip - control).direction;
    const size = 6.0;
    final p1 = tip - Offset.fromDirection(angle - 0.45, size);
    final p2 = tip - Offset.fromDirection(angle + 0.45, size);
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EdgePainter old) =>
      old.graph != graph ||
      old.layout != layout ||
      old.colors != colors ||
      old.highlighted != highlighted;
}

String _layerLabel(TopologyLayer layer) => switch (layer) {
  TopologyLayer.internet => L10n.t('topo.layer.internet'),
  TopologyLayer.domain => L10n.t('topo.layer.domain'),
  TopologyLayer.proxy => L10n.t('topo.layer.proxy'),
  TopologyLayer.site => L10n.t('topo.layer.site'),
  TopologyLayer.upstream => L10n.t('topo.layer.upstream'),
  TopologyLayer.database => L10n.t('topo.layer.database'),
};

Color _layerColor(TopologyLayer layer) => switch (layer) {
  TopologyLayer.internet => Palette.sky,
  TopologyLayer.domain => Palette.tangerine,
  TopologyLayer.proxy => Palette.pine,
  TopologyLayer.site => Palette.lavender,
  TopologyLayer.upstream => const Color(0xFF3E8E7E),
  TopologyLayer.database => Palette.rose,
};

Color _nodeColor(TopologyNodeKind kind) => switch (kind) {
  TopologyNodeKind.internet => Palette.sky,
  TopologyNodeKind.domain || TopologyNodeKind.host => Palette.tangerine,
  TopologyNodeKind.nginx => Palette.pine,
  TopologyNodeKind.site => Palette.lavender,
  TopologyNodeKind.upstream => const Color(0xFF2E8B7A),
  TopologyNodeKind.service => Palette.neoBlue,
  TopologyNodeKind.container => Palette.pine,
  TopologyNodeKind.database => Palette.rose,
};

IconData _nodeIcon(TopologyNodeKind kind) => switch (kind) {
  TopologyNodeKind.internet => Icons.public_rounded,
  TopologyNodeKind.domain || TopologyNodeKind.host => Icons.language_rounded,
  TopologyNodeKind.nginx => Icons.router_rounded,
  TopologyNodeKind.site => Icons.web_rounded,
  TopologyNodeKind.upstream => Icons.north_east_rounded,
  TopologyNodeKind.service => Icons.settings_suggest_rounded,
  TopologyNodeKind.container => Icons.widgets_rounded,
  TopologyNodeKind.database => Icons.storage_rounded,
};

String _layerLabelFor(TopologyLayer layer, TopologyViewMode mode) {
  if (mode == TopologyViewMode.web) return _layerLabel(layer);
  return L10n.t('topo.all.layer.${layer.name}');
}

String _statusLabel(String status) => switch (status) {
  'active' => L10n.t('topo.status.active'),
  'disabled' => L10n.t('topo.status.disabled'),
  'running' => L10n.t('topo.status.running'),
  'stopped' => L10n.t('topo.status.stopped'),
  'exposed' => L10n.t('topo.status.exposed'),
  'ghost' => L10n.t('bp.expected'),
  _ => status,
};

class _AuditSheet extends StatelessWidget {
  const _AuditSheet({required this.report});

  final ReliabilityReport report;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: context.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const IconBadge(
                  icon: Icons.health_and_safety_rounded,
                  color: Palette.tangerine,
                  size: 44,
                  radius: 14,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        L10n.t('audit.title'),
                        style: context.theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        L10n.t('audit.subtitle'),
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _severityPill(
                  context,
                  ReliabilitySeverity.critical,
                  report.criticalCount,
                ),
                const SizedBox(width: 8),
                _severityPill(
                  context,
                  ReliabilitySeverity.warning,
                  report.warningCount,
                ),
                const SizedBox(width: 8),
                _severityPill(
                  context,
                  ReliabilitySeverity.info,
                  report.infoCount,
                ),
                const Spacer(),
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.pop(context, 'ai'),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(L10n.t('topo.aiOpen')),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (report.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  L10n.t('audit.empty'),
                  style: context.theme.textTheme.bodyMedium,
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 380),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: report.issues.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final issue = report.issues[index];
                    final color = _severityColor(issue.severity);
                    return SoftCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: IconBadge(
                          icon: _severityIcon(issue.severity),
                          color: color,
                          size: 34,
                          radius: 11,
                        ),
                        title: Text(
                          L10n.t('audit.${issue.code}', issue.params),
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          L10n.t('audit.severity.${issue.severity.name}'),
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        trailing: issue.nodeIds.isEmpty
                            ? null
                            : const Icon(
                                Icons.center_focus_strong_rounded,
                                size: 18,
                              ),
                        onTap: issue.nodeIds.isEmpty
                            ? null
                            : () => Navigator.pop(context, issue.nodeIds),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _severityPill(
    BuildContext context,
    ReliabilitySeverity severity,
    int count,
  ) {
    final color = _severityColor(severity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$count ${L10n.t('audit.severity.${severity.name}')}',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

Color _severityColor(ReliabilitySeverity severity) => switch (severity) {
  ReliabilitySeverity.critical => Palette.rose,
  ReliabilitySeverity.warning => Palette.tangerine,
  ReliabilitySeverity.info => Palette.sky,
};

IconData _severityIcon(ReliabilitySeverity severity) => switch (severity) {
  ReliabilitySeverity.critical => Icons.dangerous_rounded,
  ReliabilitySeverity.warning => Icons.warning_amber_rounded,
  ReliabilitySeverity.info => Icons.info_outline_rounded,
};

String _actionLabel(TopologyAction action) => switch (action) {
  TopologyAction.openNginx => L10n.t('topo.action.nginx'),
  TopologyAction.openDocker => L10n.t('topo.action.docker'),
  TopologyAction.openWebApps => L10n.t('topo.action.webApps'),
  TopologyAction.openDomainCheck => L10n.t('topo.action.domain'),
  TopologyAction.openServices => L10n.t('topo.action.services'),
};

IconData _actionIcon(TopologyAction action) => switch (action) {
  TopologyAction.openNginx => Icons.dns_rounded,
  TopologyAction.openDocker => Icons.widgets_rounded,
  TopologyAction.openWebApps => Icons.language_rounded,
  TopologyAction.openDomainCheck => Icons.travel_explore_rounded,
  TopologyAction.openServices => Icons.tune_rounded,
};
