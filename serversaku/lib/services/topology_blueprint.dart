import 'package:flutter/foundation.dart';

import '../data/topology_models.dart';

/// Satu node yang diharapkan ada pada arsitektur.
@immutable
class BlueprintNodeSpec {
  final String key;
  final String label;
  final TopologyLayer layer;

  /// Jenis node yang dicari; null = cocokkan lewat [domain]/[labelContains].
  final TopologyNodeKind? kind;

  /// Domain spesifik (hanya untuk lapisan domain), mis. `app.example.com`.
  final String domain;

  /// Teks yang harus muncul di label/subtitle/fakta node.
  final String labelContains;
  final bool required;

  const BlueprintNodeSpec({
    required this.key,
    required this.label,
    required this.layer,
    this.kind,
    this.domain = '',
    this.labelContains = '',
    this.required = true,
  });

  bool matches(TopologyNode node) {
    if (domain.isNotEmpty) {
      return node.layer == TopologyLayer.domain &&
          node.label.toLowerCase() == domain.toLowerCase();
    }
    if (kind != null && node.kind != kind) return false;
    if (labelContains.isNotEmpty && !_haystack(node).contains(_needle)) {
      return false;
    }
    if (kind == null && labelContains.isEmpty && node.layer != layer) {
      return false;
    }
    return true;
  }

  /// Pencocokan longgar untuk mendeteksi "ada, tapi jenisnya beda".
  bool looselyMatches(TopologyNode node) {
    if (domain.isNotEmpty) {
      return node.layer == TopologyLayer.domain &&
          node.label.toLowerCase() == domain.toLowerCase();
    }
    if (labelContains.isNotEmpty) {
      return _haystack(node).contains(_needle);
    }
    return false;
  }

  String get _needle => labelContains.toLowerCase();

  static String _haystack(TopologyNode node) =>
      '${node.label} ${node.subtitle} ${node.facts.values.join(' ')}'
          .toLowerCase();

  Map<String, dynamic> toJson() => {
    'key': key,
    'label': label,
    'layer': layer.name,
    if (kind != null) 'kind': kind!.name,
    'domain': domain,
    'labelContains': labelContains,
    'required': required,
  };

  factory BlueprintNodeSpec.fromJson(Map<String, dynamic> json) =>
      BlueprintNodeSpec(
        key: json['key'] as String? ?? '',
        label: json['label'] as String? ?? '?',
        layer: TopologyLayer.values.firstWhere(
          (value) => value.name == json['layer'],
          orElse: () => TopologyLayer.site,
        ),
        kind: _kindByName(json['kind'] as String?),
        domain: json['domain'] as String? ?? '',
        labelContains: json['labelContains'] as String? ?? '',
        required: json['required'] as bool? ?? true,
      );
}

@immutable
class BlueprintEdgeSpec {
  final String fromKey;
  final String toKey;

  const BlueprintEdgeSpec({required this.fromKey, required this.toKey});

  Map<String, dynamic> toJson() => {'from': fromKey, 'to': toKey};

  factory BlueprintEdgeSpec.fromJson(Map<String, dynamic> json) =>
      BlueprintEdgeSpec(
        fromKey: json['from'] as String? ?? '',
        toKey: json['to'] as String? ?? '',
      );
}

/// Arsitektur yang diinginkan pengguna, disimpan per server.
@immutable
class ArchitectureBlueprint {
  final String serverKey;
  final String name;
  final DateTime updatedAt;
  final List<BlueprintNodeSpec> nodes;
  final List<BlueprintEdgeSpec> edges;

  const ArchitectureBlueprint({
    required this.serverKey,
    required this.name,
    required this.updatedAt,
    this.nodes = const [],
    this.edges = const [],
  });

  bool get isEmpty => nodes.isEmpty;

  Set<TopologyLayer> get coveredLayers => {
    for (final node in nodes) node.layer,
  };

  ArchitectureBlueprint copyWith({
    String? name,
    DateTime? updatedAt,
    List<BlueprintNodeSpec>? nodes,
    List<BlueprintEdgeSpec>? edges,
  }) => ArchitectureBlueprint(
    serverKey: serverKey,
    name: name ?? this.name,
    updatedAt: updatedAt ?? this.updatedAt,
    nodes: nodes ?? this.nodes,
    edges: edges ?? this.edges,
  );

  Map<String, dynamic> toJson() => {
    'serverKey': serverKey,
    'name': name,
    'updatedAt': updatedAt.toIso8601String(),
    'nodes': [for (final node in nodes) node.toJson()],
    'edges': [for (final edge in edges) edge.toJson()],
  };

  factory ArchitectureBlueprint.fromJson(Map<String, dynamic> json) =>
      ArchitectureBlueprint(
        serverKey: json['serverKey'] as String? ?? '',
        name: json['name'] as String? ?? 'Blueprint',
        updatedAt:
            DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
        nodes: [
          for (final raw in json['nodes'] as List<dynamic>? ?? const [])
            if (raw is Map<String, dynamic>) BlueprintNodeSpec.fromJson(raw),
        ],
        edges: [
          for (final raw in json['edges'] as List<dynamic>? ?? const [])
            if (raw is Map<String, dynamic>) BlueprintEdgeSpec.fromJson(raw),
        ],
      );
}

@immutable
class BlueprintTemplate {
  final String id;
  final String name;
  final List<BlueprintNodeSpec> nodes;
  final List<BlueprintEdgeSpec> edges;

  const BlueprintTemplate({
    required this.id,
    required this.name,
    this.nodes = const [],
    this.edges = const [],
  });

  ArchitectureBlueprint materialize(String serverKey) => ArchitectureBlueprint(
    serverKey: serverKey,
    name: name,
    updatedAt: DateTime.now(),
    nodes: nodes,
    edges: edges,
  );
}

abstract final class BlueprintTemplates {
  static const all = <BlueprintTemplate>[
    BlueprintTemplate(
      id: 'proxyAppDb',
      name: 'Reverse proxy + App + Database',
      nodes: [
        BlueprintNodeSpec(
          key: 'domain',
          label: 'Domain',
          layer: TopologyLayer.domain,
          kind: TopologyNodeKind.domain,
        ),
        BlueprintNodeSpec(
          key: 'nginx',
          label: 'Nginx',
          layer: TopologyLayer.proxy,
          kind: TopologyNodeKind.nginx,
        ),
        BlueprintNodeSpec(
          key: 'site',
          label: 'Situs',
          layer: TopologyLayer.site,
          kind: TopologyNodeKind.site,
        ),
        BlueprintNodeSpec(
          key: 'app',
          label: 'Aplikasi upstream',
          layer: TopologyLayer.upstream,
          kind: TopologyNodeKind.upstream,
        ),
        BlueprintNodeSpec(
          key: 'db',
          label: 'Database',
          layer: TopologyLayer.database,
          required: false,
        ),
      ],
      edges: [
        BlueprintEdgeSpec(fromKey: 'domain', toKey: 'nginx'),
        BlueprintEdgeSpec(fromKey: 'nginx', toKey: 'site'),
        BlueprintEdgeSpec(fromKey: 'site', toKey: 'app'),
      ],
    ),
    BlueprintTemplate(
      id: 'phpSite',
      name: 'Situs PHP + Database',
      nodes: [
        BlueprintNodeSpec(
          key: 'domain',
          label: 'Domain',
          layer: TopologyLayer.domain,
          kind: TopologyNodeKind.domain,
        ),
        BlueprintNodeSpec(
          key: 'nginx',
          label: 'Nginx',
          layer: TopologyLayer.proxy,
          kind: TopologyNodeKind.nginx,
        ),
        BlueprintNodeSpec(
          key: 'php',
          label: 'PHP-FPM',
          layer: TopologyLayer.upstream,
          labelContains: 'PHP',
        ),
        BlueprintNodeSpec(
          key: 'db',
          label: 'Database',
          layer: TopologyLayer.database,
          required: false,
        ),
      ],
      edges: [BlueprintEdgeSpec(fromKey: 'domain', toKey: 'nginx')],
    ),
    BlueprintTemplate(
      id: 'dockerStack',
      name: 'Docker stack + Database',
      nodes: [
        BlueprintNodeSpec(
          key: 'domain',
          label: 'Domain',
          layer: TopologyLayer.domain,
          kind: TopologyNodeKind.domain,
        ),
        BlueprintNodeSpec(
          key: 'app',
          label: 'Container aplikasi',
          layer: TopologyLayer.upstream,
          kind: TopologyNodeKind.container,
        ),
        BlueprintNodeSpec(
          key: 'db',
          label: 'Database',
          layer: TopologyLayer.database,
          required: false,
        ),
      ],
      edges: [BlueprintEdgeSpec(fromKey: 'app', toKey: 'db')],
    ),
    BlueprintTemplate(
      id: 'staticSite',
      name: 'Situs statis',
      nodes: [
        BlueprintNodeSpec(
          key: 'domain',
          label: 'Domain',
          layer: TopologyLayer.domain,
          kind: TopologyNodeKind.domain,
        ),
        BlueprintNodeSpec(
          key: 'nginx',
          label: 'Nginx',
          layer: TopologyLayer.proxy,
          kind: TopologyNodeKind.nginx,
        ),
        BlueprintNodeSpec(
          key: 'site',
          label: 'Situs',
          layer: TopologyLayer.site,
          kind: TopologyNodeKind.site,
        ),
      ],
      edges: [
        BlueprintEdgeSpec(fromKey: 'domain', toKey: 'nginx'),
        BlueprintEdgeSpec(fromKey: 'nginx', toKey: 'site'),
      ],
    ),
  ];
}

enum BlueprintMatchStatus { matched, missing, mismatch }

enum BlueprintEdgeStatus { satisfied, missing, blocked }

@immutable
class BlueprintNodeResult {
  final BlueprintNodeSpec spec;
  final TopologyNode? actual;
  final BlueprintMatchStatus status;

  const BlueprintNodeResult(this.spec, this.actual, this.status);
}

@immutable
class BlueprintEdgeResult {
  final BlueprintEdgeSpec spec;
  final BlueprintEdgeStatus status;
  final List<String> path;

  const BlueprintEdgeResult(this.spec, this.status, [this.path = const []]);
}

@immutable
class BlueprintCompareResult {
  final ArchitectureBlueprint blueprint;
  final List<BlueprintNodeResult> nodes;
  final List<BlueprintEdgeResult> edges;
  final List<TopologyNode> unexpected;

  const BlueprintCompareResult({
    required this.blueprint,
    this.nodes = const [],
    this.edges = const [],
    this.unexpected = const [],
  });

  List<BlueprintNodeResult> get missing => nodes
      .where((node) => node.status == BlueprintMatchStatus.missing)
      .toList();

  List<BlueprintNodeResult> get missingRequired => missing
      .where((node) => node.spec.required)
      .toList();

  List<BlueprintNodeResult> get mismatched => nodes
      .where((node) => node.status == BlueprintMatchStatus.mismatch)
      .toList();

  List<BlueprintNodeResult> get matched => nodes
      .where((node) => node.status == BlueprintMatchStatus.matched)
      .toList();

  int get missingCount => missing.length;
  int get requiredMissingCount => missingRequired.length;
  int get mismatchCount => mismatched.length;
  int get matchedCount => matched.length;

  int get unsatisfiedEdges => edges
      .where((edge) => edge.status != BlueprintEdgeStatus.satisfied)
      .length;

  bool get isAligned =>
      blueprint.isEmpty ||
      (requiredMissingCount == 0 &&
          mismatchCount == 0 &&
          unsatisfiedEdges == 0 &&
          unexpected.isEmpty);
}

/// Penyusun template, matcher, dan konversi graf ↔ blueprint.
abstract final class TopologyBlueprint {
  static BlueprintCompareResult compare(
    ArchitectureBlueprint blueprint,
    TopologyGraph graph,
  ) {
    final used = <String>{};
    final results = <BlueprintNodeResult>[];
    for (final spec in blueprint.nodes) {
      TopologyNode? match;
      for (final node in graph.nodes) {
        if (used.contains(node.id)) continue;
        if (spec.matches(node)) {
          match = node;
          break;
        }
      }
      if (match != null) {
        used.add(match.id);
        results.add(
          BlueprintNodeResult(spec, match, BlueprintMatchStatus.matched),
        );
        continue;
      }
      TopologyNode? loose;
      for (final node in graph.nodes) {
        if (used.contains(node.id)) continue;
        if (spec.looselyMatches(node)) {
          loose = node;
          break;
        }
      }
      if (loose != null) {
        used.add(loose.id);
        results.add(
          BlueprintNodeResult(spec, loose, BlueprintMatchStatus.mismatch),
        );
      } else {
        results.add(
          BlueprintNodeResult(spec, null, BlueprintMatchStatus.missing),
        );
      }
    }

    final matchedByKey = {
      for (final result in results) result.spec.key: result.actual,
    };
    final edgeResults = <BlueprintEdgeResult>[];
    for (final edge in blueprint.edges) {
      final from = matchedByKey[edge.fromKey];
      final to = matchedByKey[edge.toKey];
      if (from == null || to == null) {
        edgeResults.add(
          BlueprintEdgeResult(edge, BlueprintEdgeStatus.blocked),
        );
        continue;
      }
      final path = graph.pathBetween(from.id, to.id);
      edgeResults.add(
        BlueprintEdgeResult(
          edge,
          path.isEmpty ? BlueprintEdgeStatus.missing : BlueprintEdgeStatus.satisfied,
          path,
        ),
      );
    }

    final covered = blueprint.coveredLayers;
    final unexpected = graph.nodes
        .where(
          (node) =>
              !used.contains(node.id) &&
              covered.contains(node.layer) &&
              node.kind != TopologyNodeKind.internet &&
              node.kind != TopologyNodeKind.host,
        )
        .toList();

    return BlueprintCompareResult(
      blueprint: blueprint,
      nodes: results,
      edges: edgeResults,
      unexpected: unexpected,
    );
  }

  /// Buat blueprint dari kondisi peta saat ini (titik awal yang bisa diedit).
  static ArchitectureBlueprint fromGraph(
    TopologyGraph graph, {
    String name = 'Blueprint saat ini',
  }) {
    final specs = <BlueprintNodeSpec>[];
    final keyById = <String, String>{};
    for (final node in graph.nodes) {
      if (node.kind == TopologyNodeKind.internet) continue;
      if (node.kind == TopologyNodeKind.host) continue;
      final key = 'n${specs.length}';
      keyById[node.id] = key;
      final isDomain =
          node.layer == TopologyLayer.domain &&
          node.kind == TopologyNodeKind.domain;
      specs.add(
        BlueprintNodeSpec(
          key: key,
          label: node.label,
          layer: node.layer,
          kind: node.kind,
          domain: isDomain ? node.label : '',
          labelContains: isDomain ? '' : node.label,
          required: node.layer != TopologyLayer.upstream,
        ),
      );
    }
    final edges = <BlueprintEdgeSpec>[];
    final seen = <String>{};
    for (final edge in graph.edges) {
      final from = keyById[edge.from];
      final to = keyById[edge.to];
      if (from == null || to == null || from == to) continue;
      if (!seen.add('$from→$to')) continue;
      edges.add(BlueprintEdgeSpec(fromKey: from, toKey: to));
    }
    return ArchitectureBlueprint(
      serverKey: graph.serverKey,
      name: name,
      updatedAt: DateTime.now(),
      nodes: specs,
      edges: edges,
    );
  }
}

TopologyNodeKind? _kindByName(String? name) {
  if (name == null) return null;
  for (final kind in TopologyNodeKind.values) {
    if (kind.name == name) return kind;
  }
  return null;
}
