import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/data/models.dart';
import 'package:serversaku/data/ops_models.dart';
import 'package:serversaku/data/topology_models.dart';
import 'package:serversaku/services/discovery_service.dart';
import 'package:serversaku/services/nginx_service.dart';
import 'package:serversaku/services/topology_ai_context.dart';
import 'package:serversaku/services/topology_audit.dart';
import 'package:serversaku/services/topology_blueprint.dart';
import 'package:serversaku/services/topology_html_exporter.dart';
import 'package:serversaku/services/topology_parity.dart';
import 'package:serversaku/services/topology_service.dart';

DockerContainer _container({
  required String name,
  required String image,
  String state = 'running',
  String ports = '',
  String project = '',
}) => DockerContainer(
  id: name,
  name: name,
  image: image,
  state: state,
  status: state == 'running' ? 'Up 2 hours' : 'Exited (1)',
  ports: ports,
  project: project,
);

NginxSite _site(
  String name, {
  String? domain,
  bool enabled = true,
  int port = 80,
  String? proxyTarget,
  String? fastcgi,
}) => NginxSite(
  name: name,
  path: '/etc/nginx/sites-available/$name',
  enabled: enabled,
  domains: [domain ?? (name.contains('.') ? name : '$name.example.com')],
  ports: [port],
  proxyTarget: proxyTarget,
  fastcgi: fastcgi,
);

void main() {
  const profile = ServerProfile(
    name: 'KopiInLombok',
    host: '103.150.62.11',
    port: 22,
    username: 'root',
    password: '',
  );
  final stamp = DateTime(2026, 12, 19, 8, 30);

  group('fondasi topologi', () {
    test('graf bisa diserialisasi dan dipulihkan utuh', () {
      final graph = TopologyService.buildGraph(
        profile: profile,
        sites: [
          _site('app.example.com', proxyTarget: 'http://127.0.0.1:3000'),
        ],
        now: stamp,
      );
      final restored = TopologyGraph.fromJson(
        jsonDecode(jsonEncode(graph.toJson())) as Map<String, dynamic>,
      );
      expect(restored.nodes.length, graph.nodes.length);
      expect(restored.edges.length, graph.edges.length);
      expect(restored.serverKey, '103.150.62.11:22');
      expect(restored.generatedAt, graph.generatedAt);
      expect(
        restored.nodeById('proxy:nginx')?.actions,
        graph.nodeById('proxy:nginx')?.actions,
      );
    });

    test('ID situs stabil walau urutan situs berubah', () {
      final a = _site('alpha.example.com');
      final b = _site('beta.example.com');
      final first = TopologyService.buildGraph(
        profile: profile,
        sites: [a, b],
      );
      final second = TopologyService.buildGraph(
        profile: profile,
        sites: [b, a],
      );
      expect(first.nodeById('site:alpha.example.com'), isNotNull);
      expect(first.nodeById('site:beta.example.com'), isNotNull);
      expect(second.nodeById('site:alpha.example.com'), isNotNull);
      expect(second.nodeById('site:beta.example.com'), isNotNull);
    });

    test('edge dengan pasangan sama tetapi label beda digabung', () {
      final graph = TopologyService.buildGraph(
        profile: profile,
        sites: [
          _site(
            'dup',
            domain: 'dup.example.com',
            proxyTarget: 'http://127.0.0.1:3000',
          ),
          _site(
            'dup',
            domain: 'dup.example.com',
            fastcgi: 'unix:/run/php/php8.3-fpm.sock',
          ),
        ],
      );
      final edges = graph.edges
          .where(
            (edge) =>
                edge.from == 'domain:dup.example.com' &&
                edge.to == 'site:dup',
          )
          .toList();
      expect(edges.length, 1);
      expect(edges.single.label, contains('proxy'));
      expect(edges.single.label, contains('php'));
    });

    test('downstreamOf dan pathBetween menelusuri arah panah', () {
      final graph = TopologyGraph(
        nodes: [],
        edges: [
          TopologyEdge(from: 'a', to: 'b'),
          TopologyEdge(from: 'b', to: 'c'),
          TopologyEdge(from: 'd', to: 'a'),
        ],
        generatedAt: DateTime(2026),
      );
      expect(graph.downstreamOf('a'), {'a', 'b', 'c'});
      expect(graph.pathBetween('a', 'c'), ['a', 'b', 'c']);
      expect(graph.pathBetween('c', 'a'), isEmpty);
    });
  });

  group('semua layanan', () {
    test('parser ss menghasilkan listener dengan exposure benar', () {
      const raw =
          'tcp   LISTEN 0 4096 0.0.0.0:22 0.0.0.0:* users:(("sshd",pid=812,fd=3))\n'
          'tcp   LISTEN 0 511     [::]:80    [::]:* users:(("nginx",pid=1000,fd=6))\n'
          'tcp   LISTEN 0 511 127.0.0.1:3000 0.0.0.0:* users:(("node",pid=2000,fd=20))\n'
          'udp  UNCONN 0 0 0.0.0.0:68 0.0.0.0:*\n'
          'tcp   LISTEN 0 4096 0.0.0.0:22 0.0.0.0:* users:(("sshd",pid=812,fd=3))';
      final listeners = DiscoveryService.parseListeners(raw);
      expect(listeners.length, 3);
      expect(listeners[1].address, '::');
      expect(listeners[1].exposure, PortExposure.public);
      expect(listeners[2].process, 'node');
      expect(listeners[2].pid, 2000);
      expect(listeners[2].exposure, PortExposure.loopback);
    });

    test('mode all menambah port, menandai port sensitif, dan host', () {
      final web = TopologyService.buildGraph(
        profile: profile,
        sites: [
          _site('app.example.com', proxyTarget: 'http://127.0.0.1:3000'),
        ],
        listeners: const [
          PortListener(
            protocol: 'tcp',
            address: '0.0.0.0',
            port: 80,
            process: 'nginx',
          ),
        ],
      );
      expect(web.nodeById('port:80'), isNull);

      final all = TopologyService.buildGraph(
        profile: profile,
        sites: [
          _site('app.example.com', proxyTarget: 'http://127.0.0.1:3000'),
        ],
        listeners: const [
          PortListener(
            protocol: 'tcp',
            address: '0.0.0.0',
            port: 80,
            process: 'nginx',
          ),
          PortListener(
            protocol: 'tcp',
            address: '0.0.0.0',
            port: 3306,
            process: 'mysqld',
          ),
          PortListener(
            protocol: 'tcp',
            address: '127.0.0.1',
            port: 5432,
            process: 'postgres',
          ),
        ],
        viewMode: TopologyViewMode.all,
      );
      expect(all.viewMode, TopologyViewMode.all);
      expect(all.nodeById('port:80')?.facts['Akses'], 'Publik');
      expect(all.nodeById('port:3306')?.status, 'exposed');
      expect(all.nodeById('port:5432')?.facts['Akses'], 'Loopback');
      expect(all.nodes.any((n) => n.kind == TopologyNodeKind.host), isTrue);
      expect(
        all.edges.any((e) => e.from == 'proxy:nginx' && e.to == 'port:80'),
        isTrue,
      );
      expect(
        all.edges.any(
          (e) => e.from == 'port:5432' && e.to == 'db:listen:postgres',
        ),
        isTrue,
      );
    });
  });

  group('audit keandalan', () {
    test('menemukan proxy tunggal, database bersama, port publik, dan '
        'container mati', () {
      final graph = TopologyGraph(
        nodes: const [
          TopologyNode(
            id: 'proxy:nginx',
            label: 'Nginx',
            subtitle: 'proxy',
            layer: TopologyLayer.proxy,
            kind: TopologyNodeKind.nginx,
            status: 'active',
          ),
          TopologyNode(
            id: 'site:a',
            label: 'a.example.com',
            subtitle: '',
            layer: TopologyLayer.site,
            kind: TopologyNodeKind.site,
            status: 'active',
          ),
          TopologyNode(
            id: 'site:b',
            label: 'b.example.com',
            subtitle: '',
            layer: TopologyLayer.site,
            kind: TopologyNodeKind.site,
            status: 'active',
          ),
          TopologyNode(
            id: 'container:app1',
            label: 'app1',
            subtitle: '',
            layer: TopologyLayer.upstream,
            kind: TopologyNodeKind.container,
            status: 'running',
          ),
          TopologyNode(
            id: 'container:app2',
            label: 'app2',
            subtitle: '',
            layer: TopologyLayer.upstream,
            kind: TopologyNodeKind.container,
            status: 'stopped',
          ),
          TopologyNode(
            id: 'db:mysql',
            label: 'MySQL',
            subtitle: '',
            layer: TopologyLayer.database,
            kind: TopologyNodeKind.database,
          ),
        ],
        edges: const [
          TopologyEdge(from: 'container:app1', to: 'db:mysql'),
          TopologyEdge(from: 'container:app2', to: 'db:mysql'),
        ],
        generatedAt: stamp,
      );
      final report = TopologyAudit.analyze(
        graph,
        listeners: const [
          PortListener(
            protocol: 'tcp',
            address: '0.0.0.0',
            port: 3306,
            process: 'mysqld',
          ),
        ],
      );
      expect(report.criticalCount, 2);
      expect(report.warningCount, 2);
      expect(
        report.issues.map((issue) => issue.code),
        containsAll([
          'singleProxy',
          'dbShared',
          'publicPort',
          'containerStopped',
        ]),
      );
    });
  });

  group('blueprint', () {
    test('template cocok dengan peta dan node opsional tidak menggagalkan', () {
      final graph = TopologyService.buildGraph(
        profile: profile,
        sites: [
          _site('app.example.com', proxyTarget: 'http://127.0.0.1:3000'),
        ],
      );
      final blueprint = BlueprintTemplates.all.first.materialize('k');
      final result = TopologyBlueprint.compare(blueprint, graph);
      expect(result.matchedCount, 4);
      expect(result.missingCount, 1); // database opsional
      expect(result.requiredMissingCount, 0);
      expect(result.isAligned, isTrue);
      for (final edge in result.edges) {
        expect(edge.status, BlueprintEdgeStatus.satisfied);
      }
    });

    test('node hilang dan tak terduga terdeteksi', () {
      final graph = TopologyService.buildGraph(
        profile: profile,
        sites: [
          _site('a.example.com'),
          _site('b.example.com'),
        ],
      );
      final blueprint = ArchitectureBlueprint(
        serverKey: 'k',
        name: 'b',
        updatedAt: stamp,
        nodes: const [
          BlueprintNodeSpec(
            key: 'domain',
            label: 'Domain',
            layer: TopologyLayer.domain,
            kind: TopologyNodeKind.domain,
            domain: 'a.example.com',
          ),
          BlueprintNodeSpec(
            key: 'nginx',
            label: 'Nginx',
            layer: TopologyLayer.proxy,
            kind: TopologyNodeKind.nginx,
          ),
          BlueprintNodeSpec(
            key: 'queue',
            label: 'Queue worker',
            layer: TopologyLayer.upstream,
            kind: TopologyNodeKind.service,
            labelContains: 'worker',
          ),
        ],
        edges: const [BlueprintEdgeSpec(fromKey: 'domain', toKey: 'nginx')],
      );
      final result = TopologyBlueprint.compare(blueprint, graph);
      expect(result.matchedCount, 2);
      expect(result.missingCount, 1);
      expect(result.unexpected, isNotEmpty);
    });

    test('blueprint dari peta bisa disimpan dan dipulihkan', () {
      final graph = TopologyService.buildGraph(
        profile: profile,
        sites: [
          _site('app.example.com', proxyTarget: 'http://127.0.0.1:3000'),
        ],
      );
      final blueprint = TopologyBlueprint.fromGraph(graph);
      final restored = ArchitectureBlueprint.fromJson(
        jsonDecode(jsonEncode(blueprint.toJson())) as Map<String, dynamic>,
      );
      expect(restored.nodes.length, blueprint.nodes.length);
      expect(restored.edges.length, blueprint.edges.length);
      expect(restored.serverKey, blueprint.serverKey);
    });
  });

  group('paritas server', () {
    test('status container yang berbeda muncul sebagai perubahan', () {
      final left = TopologyService.buildGraph(
        profile: profile,
        sites: [
          _site('app.example.com', proxyTarget: 'http://127.0.0.1:3000'),
        ],
        docker: DockerOverview(
          available: true,
          containers: [
            _container(
              name: 'web',
              image: 'nginx:latest',
              ports: '0.0.0.0:8080->80/tcp',
            ),
          ],
        ),
      );
      final right = TopologyService.buildGraph(
        profile: profile,
        sites: [
          _site('app.example.com', proxyTarget: 'http://127.0.0.1:3000'),
        ],
        docker: DockerOverview(
          available: true,
          containers: [
            _container(
              name: 'web',
              image: 'nginx:latest',
              state: 'exited',
              ports: '0.0.0.0:8080->80/tcp',
            ),
          ],
        ),
      );
      final result = TopologyParity.compare(left, right);
      final entry = result.entries.firstWhere(
        (item) => item.key == 'container:web',
      );
      expect(entry.status, ParityStatus.changed);
      expect(entry.fields.map((field) => field.name), contains('status'));
      expect(result.isIdentical, isFalse);
    });
  });

  group('ekspor HTML', () {
    final graph = TopologyGraph(
      nodes: const [
        TopologyNode(
          id: 'host:192.168.1.10',
          label: '192.168.1.10',
          subtitle: 'prod',
          layer: TopologyLayer.domain,
          kind: TopologyNodeKind.host,
          facts: {
            'Host': '192.168.1.10',
            'Domain': 'app.example.com',
            'Port': '8080',
          },
        ),
        TopologyNode(
          id: 'site:evil',
          label: '<script>alert(1)</script>',
          subtitle: 'x',
          layer: TopologyLayer.site,
          kind: TopologyNodeKind.site,
        ),
      ],
      edges: const [
        TopologyEdge(from: 'host:192.168.1.10', to: 'site:evil'),
      ],
      generatedAt: stamp,
    );

    test('label di-escape dan detail teknis/alamat disembunyikan default', () {
      final html = TopologyHtmlExporter.build(graph);
      expect(html, contains('&lt;script&gt;'));
      expect(html, isNot(contains('<script>alert')));
      expect(html, isNot(contains('8080')));
      expect(html, isNot(contains('192.168.1.10')));
      expect(html, contains('app.example.com'));
    });

    test('opsi teknis dan alamat menampilkan detail lengkap', () {
      final html = TopologyHtmlExporter.build(
        graph,
        options: const TopologyHtmlOptions(
          includeTechnicalDetails: true,
          includeAddress: true,
        ),
      );
      expect(html, contains('8080'));
      expect(html, contains('192.168.1.10'));
    });
  });

  group('konteks AI', () {
    test('graf besar dipotong dan node fokus dijelaskan', () {
      final many = TopologyGraph(
        nodes: [
          for (var i = 0; i < 100; i++)
            TopologyNode(
              id: 'node:$i',
              label: 'Node $i',
              subtitle: '',
              layer: TopologyLayer.upstream,
              kind: TopologyNodeKind.service,
            ),
        ],
        edges: const [],
        generatedAt: stamp,
      );
      final summary = TopologyAiContext.build(many);
      expect(summary, contains('20 node lain dipotong'));

      final chain = TopologyGraph(
        nodes: [
          TopologyNode(
            id: 'a',
            label: 'A',
            subtitle: '',
            layer: TopologyLayer.proxy,
            kind: TopologyNodeKind.nginx,
          ),
          TopologyNode(
            id: 'b',
            label: 'B',
            subtitle: '',
            layer: TopologyLayer.site,
            kind: TopologyNodeKind.site,
          ),
          TopologyNode(
            id: 'c',
            label: 'C',
            subtitle: '',
            layer: TopologyLayer.upstream,
            kind: TopologyNodeKind.upstream,
          ),
        ],
        edges: [
          TopologyEdge(from: 'a', to: 'b'),
          TopologyEdge(from: 'b', to: 'c'),
        ],
        generatedAt: DateTime(2026),
      );
      final focused = TopologyAiContext.build(chain, focusNodeId: 'a');
      expect(focused, contains('Fokus node: [a] A'));
      expect(focused, contains('2 node hilir'));

      final withAudit = TopologyAiContext.build(
        chain,
        audit: const ReliabilityReport([
          ReliabilityIssue(
            severity: ReliabilitySeverity.critical,
            code: 'singleProxy',
            params: {'proxy': 'Nginx', 'count': '3'},
          ),
        ]),
      );
      expect(withAudit, contains('Audit keandalan'));
      expect(withAudit, contains('singleProxy'));
    });
  });
}
