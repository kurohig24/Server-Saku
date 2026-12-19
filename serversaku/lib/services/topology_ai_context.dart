import '../data/topology_models.dart';
import 'ai_toolkit.dart';
import 'topology_audit.dart';
import 'topology_blueprint.dart';

/// Merangkum graf arsitektur (dan hasil audit/blueprint) menjadi konteks
/// ringkas untuk AI Copilot. Ukurannya dibatasi supaya prompt tetap cepat.
abstract final class TopologyAiContext {
  static const _maxNodes = 80;
  static const _maxEdges = 160;

  static String build(
    TopologyGraph graph, {
    String? focusNodeId,
    ReliabilityReport? audit,
    BlueprintCompareResult? blueprint,
  }) {
    final lines = <String>[
      'Konteks peta arsitektur ServerSaku (data terbaca dari server; '
          'jangan tampilkan ulang kecuali perlu):',
      '- Server: ${graph.serverLabel.isEmpty ? 'tidak diketahui' : graph.serverLabel}'
          '${graph.serverKey.isEmpty ? '' : ' (${graph.serverKey})'}',
      '- Dipindai: ${graph.generatedAt.toIso8601String()}',
      '- Mode: ${graph.viewMode.name} • ${graph.nodes.length} node • '
          '${graph.edges.length} edge',
    ];
    if (graph.warnings.isNotEmpty) {
      lines.add('- Peringatan data: ${graph.warnings.join('; ')}');
    }

    lines.add('- Node:');
    for (final node in graph.nodes.take(_maxNodes)) {
      final facts = node.facts.entries
          .take(6)
          .map((entry) => '${entry.key}=${entry.value}')
          .join(', ');
      lines.add(
        '  • [${node.id}] ${node.label} (${node.layer.name}/${node.kind.name})'
        '${node.status == null ? '' : ' status=${node.status}'}'
        '${facts.isEmpty ? '' : ' • $facts'}',
      );
    }
    if (graph.nodes.length > _maxNodes) {
      lines.add('  • … ${graph.nodes.length - _maxNodes} node lain dipotong');
    }

    lines.add('- Edge:');
    for (final edge in graph.edges.take(_maxEdges)) {
      lines.add(
        '  • ${edge.from} → ${edge.to}'
        '${edge.label.isEmpty ? '' : ' (${edge.label})'}',
      );
    }
    if (graph.edges.length > _maxEdges) {
      lines.add('  • … ${graph.edges.length - _maxEdges} edge lain dipotong');
    }

    if (focusNodeId != null) {
      final node = graph.nodeById(focusNodeId);
      if (node != null) {
        lines.add(
          '- Fokus node: [${node.id}] ${node.label} (${node.subtitle})',
        );
        final downstream = graph.downstreamOf(node.id);
        lines.add(
          '- Dampak bila node fokus mati: ${downstream.length - 1} node hilir '
          '(${downstream.take(20).join(', ')}'
          '${downstream.length > 20 ? ', …' : ''})',
        );
      }
    }

    if (audit != null && !audit.isEmpty) {
      lines.add(
        '- Audit keandalan (${audit.criticalCount} kritis, '
        '${audit.warningCount} peringatan, ${audit.infoCount} info):',
      );
      for (final issue in audit.issues.take(12)) {
        final params = issue.params.entries
            .map((entry) => '${entry.key}=${entry.value}')
            .join(' ');
        lines.add(
          '  • [${issue.severity.name}] ${issue.code}'
          '${params.isEmpty ? '' : ' $params'}',
        );
      }
    }

    if (blueprint != null && !blueprint.blueprint.isEmpty) {
      lines.add(
        '- Blueprint "${blueprint.blueprint.name}": '
        '${blueprint.matchedCount} cocok, ${blueprint.missingCount} hilang, '
        '${blueprint.mismatchCount} beda jenis, '
        '${blueprint.unexpected.length} tak terduga, '
        '${blueprint.unsatisfiedEdges} relasi tidak terpenuhi.',
      );
      for (final missing in blueprint.missing.take(6)) {
        lines.add('  • Hilang: ${missing.spec.label}');
      }
      for (final mismatch in blueprint.mismatched.take(6)) {
        lines.add(
          '  • Beda jenis: ${mismatch.spec.label} '
          '(diharapkan, aktual: ${mismatch.actual?.label ?? '-'})',
        );
      }
    }

    lines.add(
      'Gunakan konteks ini untuk menjawab. Jangan mengarang node, port, '
      'atau status yang tidak tercantum.',
    );
    return AiRedactor.redact(lines.join('\n')).text;
  }
}
