import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/ops_models.dart';
import '../data/topology_models.dart';

enum ReliabilitySeverity { critical, warning, info }

/// Satu temuan audit keandalan peta arsitektur.
@immutable
class ReliabilityIssue {
  final ReliabilitySeverity severity;

  /// Kunci terjemahan: `L10n.t('audit.<code>', params)`.
  final String code;
  final Map<String, String> params;
  final List<String> nodeIds;

  const ReliabilityIssue({
    required this.severity,
    required this.code,
    this.params = const {},
    this.nodeIds = const [],
  });

  @override
  bool operator ==(Object other) =>
      other is ReliabilityIssue &&
      other.severity == severity &&
      other.code == code &&
      other.params.length == params.length;

  @override
  int get hashCode => Object.hash(severity, code, params.length);
}

/// Hasil audit: daftar temuan terurut dari yang paling berbahaya.
@immutable
class ReliabilityReport {
  final List<ReliabilityIssue> issues;

  const ReliabilityReport(this.issues);

  static const empty = ReliabilityReport([]);

  List<ReliabilityIssue> of(ReliabilitySeverity severity) =>
      issues.where((issue) => issue.severity == severity).toList();

  int get criticalCount => of(ReliabilitySeverity.critical).length;
  int get warningCount => of(ReliabilitySeverity.warning).length;
  int get infoCount => of(ReliabilitySeverity.info).length;

  bool get isEmpty => issues.isEmpty;

  bool get isHealthy => criticalCount == 0 && warningCount == 0;
}

/// Audit statis (tanpa SSH tambahan) atas graf arsitektur yang sudah dimuat.
abstract final class TopologyAudit {
  static const _sensitivePorts = {
    1433,
    1521,
    2375,
    2376,
    3306,
    5432,
    5984,
    6379,
    8086,
    9042,
    9200,
    9300,
    11211,
    27017,
    27018,
  };

  static ReliabilityReport analyze(
    TopologyGraph graph, {
    List<ServiceDef> services = const [],
    DockerOverview docker = const DockerOverview(available: false),
    List<PortListener> listeners = const [],
  }) {
    final issues = <ReliabilityIssue>[];

    // 1. Satu reverse proxy menopang banyak situs = titik tunggal kegagalan.
    final proxies = graph.nodesOf(TopologyLayer.proxy);
    final sites = graph.nodesOf(TopologyLayer.site);
    if (proxies.length == 1 && sites.length > 1) {
      issues.add(
        ReliabilityIssue(
          severity: ReliabilitySeverity.critical,
          code: 'singleProxy',
          params: {
            'proxy': proxies.single.label,
            'count': '${sites.length}',
          },
          nodeIds: [proxies.single.id],
        ),
      );
    }

    // 2. Container berhenti atau unhealthy.
    for (final node in graph.nodes.where(
      (n) => n.kind == TopologyNodeKind.container,
    )) {
      if (node.status == 'stopped') {
        issues.add(
          ReliabilityIssue(
            severity: ReliabilitySeverity.warning,
            code: 'containerStopped',
            params: {'name': node.label},
            nodeIds: [node.id],
          ),
        );
      } else if ((node.facts['Status'] ?? '').toLowerCase().contains(
        'unhealthy',
      )) {
        issues.add(
          ReliabilityIssue(
            severity: ReliabilitySeverity.warning,
            code: 'containerUnhealthy',
            params: {'name': node.label},
            nodeIds: [node.id],
          ),
        );
      }
    }

    // 3. Database dipakai banyak aplikasi = SPOF.
    for (final db in graph.nodesOf(TopologyLayer.database)) {
      final consumers = graph.edges
          .where((edge) => edge.to == db.id)
          .map((edge) => edge.from)
          .toSet();
      if (consumers.length >= 2) {
        issues.add(
          ReliabilityIssue(
            severity: ReliabilitySeverity.warning,
            code: 'dbShared',
            params: {'db': db.label, 'count': '${consumers.length}'},
            nodeIds: [db.id],
          ),
        );
      }
    }

    // 4. Port sensitif mendengar di publik.
    final exposed = <int>{};
    for (final listener in listeners) {
      if (!listener.isPublic) continue;
      if (!_sensitivePorts.contains(listener.port)) continue;
      exposed.add(listener.port);
      issues.add(
        ReliabilityIssue(
          severity: ReliabilitySeverity.critical,
          code: 'publicPort',
          params: {
            'port': '${listener.port}',
            'process': listener.process.isEmpty
                ? 'tidak terbaca'
                : listener.process,
          },
          nodeIds: [
            if (graph.nodeById('port:${listener.port}') != null)
              'port:${listener.port}',
          ],
        ),
      );
    }

    // 5. Target proxy_pass tidak ada yang mendengarkan.
    final listened = {for (final listener in listeners) listener.port};
    final published = <int>{};
    for (final container in docker.containers) {
      for (final match in RegExp(
        r':(\d+)->',
      ).allMatches(container.ports)) {
        final port = int.tryParse(match.group(1)!);
        if (port != null) published.add(port);
      }
    }
    for (final node in graph.nodesOf(TopologyLayer.site)) {
      final target = node.facts['Proxy'];
      if (target == null || target.isEmpty) continue;
      final port = _portOf(target);
      if (port == null) continue;
      if (listened.contains(port) || published.contains(port)) continue;
      issues.add(
        ReliabilityIssue(
          severity: ReliabilitySeverity.warning,
          code: 'proxyTargetDown',
          params: {'site': node.label, 'port': '$port'},
          nodeIds: [node.id],
        ),
      );
    }

    // 6. Upstream tanpa konsumen.
    for (final node in graph.nodes.where(
      (n) => n.kind == TopologyNodeKind.upstream,
    )) {
      final hasIncoming = graph.edges.any((edge) => edge.to == node.id);
      if (hasIncoming) continue;
      issues.add(
        ReliabilityIssue(
          severity: ReliabilitySeverity.info,
          code: 'upstreamOrphan',
          params: {'name': node.label},
          nodeIds: [node.id],
        ),
      );
    }

    // 7. Situs aktif tanpa jalur keluar.
    for (final node in sites.where((n) => n.status == 'active')) {
      final hasOutgoing = graph.edges.any((edge) => edge.from == node.id);
      if (hasOutgoing) continue;
      issues.add(
        ReliabilityIssue(
          severity: ReliabilitySeverity.info,
          code: 'siteNoUpstream',
          params: {'site': node.label},
          nodeIds: [node.id],
        ),
      );
    }

    // 8. Layanan yang diharapkan jalan tetapi tidak ada di daftar sistem.
    if (services.isNotEmpty && graph.nodesOf(TopologyLayer.proxy).isEmpty) {
      final hasWebServer = services.any((service) {
        final key = '${service.name} ${service.unit}'.toLowerCase();
        return key.contains('nginx') ||
            key.contains('apache') ||
            key.contains('caddy') ||
            key.contains('traefik');
      });
      if (hasWebServer) {
        issues.add(
          const ReliabilityIssue(
            severity: ReliabilitySeverity.info,
            code: 'proxyNotMapped',
          ),
        );
      }
    }

    issues.sort(
      (a, b) => a.severity.index.compareTo(b.severity.index),
    );
    return ReliabilityReport(List.unmodifiable(issues));
  }

  static int? _portOf(String target) {
    final cleaned = target.replaceFirst(RegExp(r'^https?://'), '');
    final hostPort = cleaned.split('/').first;
    final colon = hostPort.lastIndexOf(':');
    if (colon < 0) return null;
    final port = int.tryParse(hostPort.substring(colon + 1));
    if (port == null || port <= 0) return null;
    return port;
  }
}
