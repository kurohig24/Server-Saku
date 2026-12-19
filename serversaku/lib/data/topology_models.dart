import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Lapisan dari kiri ke kanan pada peta arsitektur.
enum TopologyLayer { internet, domain, proxy, site, upstream, database }

/// Mode tampilan peta: stack web saja atau semua socket yang listen.
enum TopologyViewMode { web, all }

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

/// Seberapa terbuka satu socket listener.
enum PortExposure {
  /// Hanya `127.0.0.1` / `::1` — tidak bisa dijangkau dari jaringan.
  loopback,

  /// `0.0.0.0`, `::`, atau `*` — mendengar di semua interface.
  public,

  /// IP tertentu pada satu interface.
  interface,
}

/// Satu socket yang mendengarkan port di VPS (baris `ss -tulpn`).
@immutable
class PortListener {
  final String protocol;
  final String address;
  final int port;
  final String process;
  final int? pid;

  const PortListener({
    required this.protocol,
    required this.address,
    required this.port,
    this.process = '',
    this.pid,
  });

  PortExposure get exposure {
    final host = address.replaceAll('[', '').replaceAll(']', '');
    if (host.isEmpty || host == '*' || host == '0.0.0.0' || host == '::') {
      return PortExposure.public;
    }
    if (host == '::1' || host.startsWith('127.')) {
      return PortExposure.loopback;
    }
    return PortExposure.interface;
  }

  bool get isPublic => exposure != PortExposure.loopback;

  String get bind => '$address:$port';

  @override
  bool operator ==(Object other) =>
      other is PortListener &&
      other.protocol == protocol &&
      other.address == address &&
      other.port == port;

  @override
  int get hashCode => Object.hash(protocol, address, port);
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

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'subtitle': subtitle,
    'layer': layer.name,
    'kind': kind.name,
    'facts': facts,
    if (status != null) 'status': status,
    'actions': [for (final action in actions) action.name],
  };

  factory TopologyNode.fromJson(Map<String, dynamic> json) => TopologyNode(
    id: json['id'] as String? ?? '',
    label: json['label'] as String? ?? '?',
    subtitle: json['subtitle'] as String? ?? '',
    layer: _layerByName(json['layer'] as String?),
    kind: _kindByName(json['kind'] as String?),
    facts: (json['facts'] as Map<String, dynamic>? ?? const {}).map(
      (key, value) => MapEntry(key, '$value'),
    ),
    status: json['status'] as String?,
    actions: [
      for (final raw in json['actions'] as List<dynamic>? ?? const [])
        if (_actionByName(raw as String?) case final action?) action,
    ],
  );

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

  Map<String, dynamic> toJson() => {'from': from, 'to': to, 'label': label};

  factory TopologyEdge.fromJson(Map<String, dynamic> json) => TopologyEdge(
    from: json['from'] as String? ?? '',
    to: json['to'] as String? ?? '',
    label: json['label'] as String? ?? '',
  );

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

  /// `host:port` server asal graf; dipakai cache & blueprint per server.
  final String serverKey;
  final String serverLabel;
  final TopologyViewMode viewMode;

  /// Sumber data yang gagal dimuat saat pemindaian (mis. Docker tidak aktif).
  final List<String> warnings;

  const TopologyGraph({
    required this.nodes,
    required this.edges,
    required this.generatedAt,
    this.serverKey = '',
    this.serverLabel = '',
    this.viewMode = TopologyViewMode.web,
    this.warnings = const [],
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

  List<TopologyEdge> edgesOf(String id) =>
      edges.where((e) => e.from == id || e.to == id).toList();

  /// Semua node yang bisa terdampak bila [id] mati: menelusuri panah
  /// ketergantungan ke hilir (mis. Nginx → situs → upstream → database).
  Set<String> downstreamOf(String id) {
    final seen = <String>{id};
    final queue = <String>[id];
    while (queue.isNotEmpty) {
      final current = queue.removeAt(0);
      for (final edge in edges) {
        if (edge.from == current && seen.add(edge.to)) {
          queue.add(edge.to);
        }
      }
    }
    return seen;
  }

  /// Jalur terpendek antar dua node (BFS), kosong bila tidak terhubung.
  List<String> pathBetween(String from, String to) {
    if (from == to) return [from];
    final previous = <String, String>{from: from};
    final queue = <String>[from];
    while (queue.isNotEmpty) {
      final current = queue.removeAt(0);
      for (final edge in edges) {
        if (edge.from != current || previous.containsKey(edge.to)) continue;
        previous[edge.to] = current;
        if (edge.to == to) {
          final path = <String>[to];
          var cursor = to;
          while (cursor != from && previous[cursor] != cursor) {
            cursor = previous[cursor]!;
            path.insert(0, cursor);
          }
          return path;
        }
        queue.add(edge.to);
      }
    }
    return const [];
  }

  Map<String, dynamic> toJson() => {
    'nodes': [for (final node in nodes) node.toJson()],
    'edges': [for (final edge in edges) edge.toJson()],
    'generatedAt': generatedAt.toIso8601String(),
    'serverKey': serverKey,
    'serverLabel': serverLabel,
    'viewMode': viewMode.name,
    'warnings': warnings,
  };

  factory TopologyGraph.fromJson(Map<String, dynamic> json) => TopologyGraph(
    nodes: [
      for (final raw in json['nodes'] as List<dynamic>? ?? const [])
        if (raw is Map<String, dynamic>) TopologyNode.fromJson(raw),
    ],
    edges: [
      for (final raw in json['edges'] as List<dynamic>? ?? const [])
        if (raw is Map<String, dynamic>) TopologyEdge.fromJson(raw),
    ],
    generatedAt:
        DateTime.tryParse(json['generatedAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    serverKey: json['serverKey'] as String? ?? '',
    serverLabel: json['serverLabel'] as String? ?? '',
    viewMode: json['viewMode'] == TopologyViewMode.all.name
        ? TopologyViewMode.all
        : TopologyViewMode.web,
    warnings: [
      for (final raw in json['warnings'] as List<dynamic>? ?? const [])
        '$raw',
    ],
  );
}

TopologyLayer _layerByName(String? name) => TopologyLayer.values.firstWhere(
  (value) => value.name == name,
  orElse: () => TopologyLayer.site,
);

TopologyNodeKind _kindByName(String? name) => TopologyNodeKind.values.firstWhere(
  (value) => value.name == name,
  orElse: () => TopologyNodeKind.service,
);

TopologyAction? _actionByName(String? name) {
  for (final value in TopologyAction.values) {
    if (value.name == name) return value;
  }
  return null;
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
