import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Lapisan dari kiri ke kanan pada peta arsitektur.
enum TopologyLayer { internet, domain, proxy, site, upstream, database }

/// Jenis node untuk ikon dan warna di peta.
enum TopologyNodeKind {
  internet,
  domain,
  host,
  nginx,
  site,
  upstream,
  service,
  container,
  database,
}

/// Aksi yang bisa dijalankan dari detail node.
enum TopologyAction {
  openNginx,
  openDocker,
  openWebApps,
  openDomainCheck,
  openServices,
}

@immutable
class TopologyNode {
  final String id;
  final String label;
  final String subtitle;
  final TopologyLayer layer;
  final TopologyNodeKind kind;
  final Map<String, String> facts;
  final String? status;
  final List<TopologyAction> actions;

  const TopologyNode({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.layer,
    required this.kind,
    this.facts = const {},
    this.status,
    this.actions = const [],
  });

  @override
  bool operator ==(Object other) => other is TopologyNode && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

@immutable
class TopologyEdge {
  final String from;
  final String to;
  final String label;

  const TopologyEdge({required this.from, required this.to, this.label = ''});

  @override
  bool operator ==(Object other) =>
      other is TopologyEdge &&
      other.from == from &&
      other.to == to &&
      other.label == label;

  @override
  int get hashCode => Object.hash(from, to, label);
}

@immutable
class TopologyGraph {
  final List<TopologyNode> nodes;
  final List<TopologyEdge> edges;
  final DateTime generatedAt;

  const TopologyGraph({
    required this.nodes,
    required this.edges,
    required this.generatedAt,
  });

  bool get isEmpty => nodes.isEmpty;

  List<TopologyNode> nodesOf(TopologyLayer layer) =>
      nodes.where((n) => n.layer == layer).toList();

  TopologyNode? nodeById(String id) {
    for (final node in nodes) {
      if (node.id == id) return node;
    }
    return null;
  }
}

/// Posisi node pada kanvas peta (koordinat logis sebelum zoom/pan).
@immutable
class TopologyLayout {
  final Size canvasSize;
  final Map<String, Rect> rects;

  const TopologyLayout({required this.canvasSize, required this.rects});

  static const double nodeWidth = 184;
  static const double nodeHeight = 78;
  static const double gapX = 56;
  static const double gapY = 18;
  static const double padding = 32;

  /// Hitung posisi tiap node: satu kolom per lapisan, rata tengah vertikal.
  static TopologyLayout compute(TopologyGraph graph) {
    final layerCount = TopologyLayer.values.length;
    final columns = <TopologyLayer, List<TopologyNode>>{};
    var maxRows = 1;
    for (final layer in TopologyLayer.values) {
      final items = graph.nodesOf(layer);
      columns[layer] = items;
      if (items.length > maxRows) maxRows = items.length;
    }
    final contentHeight = maxRows * nodeHeight + (maxRows - 1) * gapY;
    final canvasHeight = contentHeight + padding * 2;
    final canvasWidth =
        padding * 2 + layerCount * nodeWidth + (layerCount - 1) * gapX;
    final rects = <String, Rect>{};
    for (var l = 0; l < layerCount; l++) {
      final layer = TopologyLayer.values[l];
      final items = columns[layer]!;
      if (items.isEmpty) continue;
      final columnHeight =
          items.length * nodeHeight + (items.length - 1) * gapY;
      final startY = padding + (contentHeight - columnHeight) / 2;
      final x = padding + l * (nodeWidth + gapX);
      for (var i = 0; i < items.length; i++) {
        final y = startY + i * (nodeHeight + gapY);
        rects[items[i].id] = Rect.fromLTWH(x, y, nodeWidth, nodeHeight);
      }
    }
    return TopologyLayout(
      canvasSize: Size(canvasWidth, canvasHeight),
      rects: rects,
    );
  }
}
