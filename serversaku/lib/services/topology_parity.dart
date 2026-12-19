import 'package:flutter/foundation.dart';

import '../data/topology_models.dart';

enum ParityStatus { same, changed, onlyLeft, onlyRight }

@immutable
class ParityField {
  final String name;
  final String left;
  final String right;

  const ParityField(this.name, this.left, this.right);
}

@immutable
class ParityEntry {
  final String key;
  final String label;
  final TopologyLayer layer;
  final ParityStatus status;
  final TopologyNode? left;
  final TopologyNode? right;
  final List<ParityField> fields;

  const ParityEntry({
    required this.key,
    required this.label,
    required this.layer,
    required this.status,
    this.left,
    this.right,
    this.fields = const [],
  });
}

@immutable
class ParityResult {
  final String leftLabel;
  final String rightLabel;
  final List<ParityEntry> entries;

  const ParityResult({
    required this.leftLabel,
    required this.rightLabel,
    this.entries = const [],
  });

  List<ParityEntry> of(ParityStatus status) =>
      entries.where((entry) => entry.status == status).toList();

  int count(ParityStatus status) => of(status).length;

  bool get isIdentical =>
      count(ParityStatus.changed) == 0 &&
      count(ParityStatus.onlyLeft) == 0 &&
      count(ParityStatus.onlyRight) == 0;
}

/// Membandingkan dua graf arsitektur (mis. produksi vs staging) per node
/// ternormalisasi, lalu mendaftar field yang berbeda.
abstract final class TopologyParity {
  static const _factKeys = [
    'Domain',
    'Image',
    'Port',
    'Proxy',
    'Root',
    'FastCGI',
    'Target',
    'Alamat',
    'Socket',
    'Unit',
    'Bind',
    'Akses',
    'Proses',
    'Project',
  ];

  /// Kunci logis node: ID sudah stabil, hanya host yang menormalkan alamat.
  static String nodeKey(TopologyNode node) {
    if (node.kind == TopologyNodeKind.internet) return 'internet';
    if (node.kind == TopologyNodeKind.host) return 'host';
    if (node.id.startsWith('site:web:')) {
      return 'site:${node.id.substring('site:web:'.length)}';
    }
    if (node.id.startsWith('db:service:')) {
      return 'service:${node.id.substring('db:service:'.length)}';
    }
    return node.id;
  }

  static ParityResult compare(TopologyGraph left, TopologyGraph right) {
    final leftMap = _index(left);
    final rightMap = _index(right);
    final keys = {...leftMap.keys, ...rightMap.keys}.toList()..sort();
    final entries = <ParityEntry>[];
    for (final key in keys) {
      // Akar dan host selalu berbeda alamat antar server; bukan perbedaan
      // arsitektur yang perlu ditampilkan.
      if (key == 'internet' || key == 'host') continue;
      final a = leftMap[key];
      final b = rightMap[key];
      if (a != null && b != null) {
        final fields = _diff(a, b);
        entries.add(
          ParityEntry(
            key: key,
            label: a.label,
            layer: a.layer,
            status: fields.isEmpty ? ParityStatus.same : ParityStatus.changed,
            left: a,
            right: b,
            fields: fields,
          ),
        );
      } else if (a != null) {
        entries.add(
          ParityEntry(
            key: key,
            label: a.label,
            layer: a.layer,
            status: ParityStatus.onlyLeft,
            left: a,
          ),
        );
      } else {
        entries.add(
          ParityEntry(
            key: key,
            label: b!.label,
            layer: b.layer,
            status: ParityStatus.onlyRight,
            right: b,
          ),
        );
      }
    }
    const order = {
      ParityStatus.changed: 0,
      ParityStatus.onlyLeft: 1,
      ParityStatus.onlyRight: 2,
      ParityStatus.same: 3,
    };
    entries.sort((a, b) {
      final byStatus = order[a.status]!.compareTo(order[b.status]!);
      if (byStatus != 0) return byStatus;
      final byLayer = a.layer.index.compareTo(b.layer.index);
      if (byLayer != 0) return byLayer;
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });
    return ParityResult(
      leftLabel: left.serverLabel.isEmpty ? left.serverKey : left.serverLabel,
      rightLabel: right.serverLabel.isEmpty ? right.serverKey : right.serverLabel,
      entries: List.unmodifiable(entries),
    );
  }

  static Map<String, TopologyNode> _index(TopologyGraph graph) {
    final map = <String, TopologyNode>{};
    for (final node in graph.nodes) {
      final base = nodeKey(node);
      var key = base;
      var i = 2;
      while (map.containsKey(key)) {
        key = '$base#$i';
        i++;
      }
      map[key] = node;
    }
    return map;
  }

  static List<ParityField> _diff(TopologyNode left, TopologyNode right) {
    final fields = <ParityField>[];
    void add(String name, String? a, String? b) {
      final lv = (a ?? '').trim();
      final rv = (b ?? '').trim();
      if (lv == rv) return;
      fields.add(ParityField(name, lv, rv));
    }

    add('jenis', left.kind.name, right.kind.name);
    add('lapisan', left.layer.name, right.layer.name);
    add('status', left.status, right.status);
    for (final key in _factKeys) {
      add(key, left.facts[key], right.facts[key]);
    }
    return fields;
  }
}
