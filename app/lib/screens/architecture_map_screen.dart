import 'dart:io';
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
import '../data/topology_models.dart';
import '../services/topology_service.dart';
import '../state/app_state.dart';
import 'docker_screen.dart';
import 'domain_dns_screen.dart';
import 'nginx_sites_screen.dart';
import 'services_screen.dart';
import 'web_apps_screen.dart';

/// Peta arsitektur server otomatis: Internet → Domain → Nginx → Situs →
/// Upstream/Container → Database. Bisa di-zoom/geser, diketuk per node, dan
/// diekspor sebagai PNG.
class ArchitectureMapScreen extends StatefulWidget {
  const ArchitectureMapScreen({super.key});

  @override
  State<ArchitectureMapScreen> createState() => _ArchitectureMapScreenState();
}

class _ArchitectureMapScreenState extends State<ArchitectureMapScreen> {
  final _exportKey = GlobalKey();
  final _transform = TransformationController();
  TopologyGraph? _graph;
  TopologyLayout? _layout;
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      final graph = await TopologyService(
        state.ssh,
      ).load(profile: state.profile, services: state.services);
      if (!mounted) return;
      setState(() {
        _graph = graph;
        _layout = TopologyLayout.compute(graph);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errText(e);
        _loading = false;
      });
    }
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
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || chosen == null) return;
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
            tooltip: L10n.t('common.refresh'),
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: L10n.t('topo.export'),
            onPressed: _loading || _exporting || graph == null
                ? null
                : _exportPng,
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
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
            const SizedBox(height: 12),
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
                    onPressed: () {
                      _transform.value = Matrix4.identity();
                    },
                    icon: const Icon(Icons.fit_screen_rounded, size: 18),
                    label: Text(L10n.t('topo.resetZoom')),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: SoftCard(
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
                    : _error != null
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
                    : graph == null || layout == null
                    ? EmptyState(
                        icon: Icons.account_tree_outlined,
                        title: L10n.t('topo.emptyTitle'),
                        body: L10n.t('topo.emptyBody'),
                      )
                    : _MapCanvas(
                        exportKey: _exportKey,
                        transform: _transform,
                        graph: graph,
                        layout: layout,
                        onNodeTap: _openNode,
                      ),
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
                        label: _layerLabel(layer),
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
  });

  final GlobalKey exportKey;
  final TransformationController transform;
  final TopologyGraph graph;
  final TopologyLayout layout;
  final ValueChanged<TopologyNode> onNodeTap;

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
                      child: _NodeCard(
                        node: node,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onNodeTap(node);
                        },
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
  const _NodeCard({required this.node, required this.onTap});

  final TopologyNode node;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final color = _nodeColor(node.kind);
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
                gradient: LinearGradient(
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
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: color.withValues(alpha: c.isDark ? 0.48 : 0.38),
                  width: 1.2,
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
  });

  final TopologyGraph graph;
  final TopologyLayout layout;
  final GlassColors colors;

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
      if (edge.label.isNotEmpty) {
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
      old.graph != graph || old.layout != layout || old.colors != colors;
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

String _statusLabel(String status) => switch (status) {
  'active' => L10n.t('topo.status.active'),
  'disabled' => L10n.t('topo.status.disabled'),
  'running' => L10n.t('topo.status.running'),
  'stopped' => L10n.t('topo.status.stopped'),
  _ => status,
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
