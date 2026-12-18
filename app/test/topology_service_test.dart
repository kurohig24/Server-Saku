import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/data/models.dart';
import 'package:serversaku/data/ops_models.dart';
import 'package:serversaku/data/topology_models.dart';
import 'package:serversaku/services/nginx_service.dart';
import 'package:serversaku/services/topology_service.dart';

DockerContainer _container({
  required String name,
  required String image,
  String state = 'running',
  String ports = '',
  String project = '',
}) {
  return DockerContainer(
    id: name,
    name: name,
    image: image,
    state: state,
    status: state == 'running' ? 'Up 2 hours' : 'Exited (1)',
    ports: ports,
    project: project,
  );
}

void main() {
  final profile = const ServerProfile(
    name: 'KopiInLombok',
    host: '103.150.62.11',
    port: 22,
    username: 'root',
    password: '',
  );

  test('buildGraph menyusun lapisan Internet → Domain → Nginx → Situs → '
      'Upstream → Database', () {
    final graph = TopologyService.buildGraph(
      profile: profile,
      sites: const [
        NginxSite(
          name: 'app.example.com',
          path: '/etc/nginx/sites-available/app.example.com',
          enabled: true,
          domains: ['app.example.com', 'www.app.example.com'],
          ports: [80, 443],
          proxyTarget: 'http://127.0.0.1:3000',
        ),
        NginxSite(
          name: 'wp.example.com',
          path: '/etc/nginx/sites-available/wp.example.com',
          enabled: true,
          domains: ['wp.example.com'],
          ports: [80],
          fastcgi: 'unix:/run/php/php8.3-fpm.sock',
        ),
        NginxSite(
          name: 'static.example.com',
          path: '/etc/nginx/sites-available/static.example.com',
          enabled: false,
          domains: ['static.example.com'],
          ports: [80],
          root: '/var/www/static',
        ),
      ],
      webApps: const [
        WebAppDef(
          name: 'API',
          description: '',
          iconKey: 'code',
          url: '',
          remotePort: 4000,
          sourceKey: 'port',
        ),
        WebAppDef(
          name: 'Blog',
          description: '',
          iconKey: 'globe',
          url: 'https://blog.example.com',
          sourceKey: 'certbot',
        ),
      ],
      services: const [
        ServiceDef(
          name: 'PostgreSQL',
          unit: 'postgresql.service',
          description: 'Basis data',
          iconKey: 'database',
        ),
        ServiceDef(
          name: 'OpenCode AI',
          unit: 'opencode-process',
          description: 'Proses AI',
          iconKey: 'bot',
        ),
      ],
      docker: DockerOverview(
        available: true,
        containers: [
          _container(
            name: 'web-app',
            image: 'ghcr.io/example/web:1.2',
            ports: '0.0.0.0:3000->3000/tcp',
            project: 'web',
          ),
          _container(
            name: 'mysql-db',
            image: 'mysql:8',
            ports: '3306/tcp',
            project: 'web',
          ),
          _container(name: 'redis-cache', image: 'redis:7', ports: '6379/tcp'),
        ],
      ),
      now: DateTime(2026, 1, 1),
    );

    // Semua lapisan terisi.
    for (final layer in TopologyLayer.values) {
      expect(
        graph.nodesOf(layer),
        isNotEmpty,
        reason: 'lapisan $layer harus punya node',
      );
    }

    final internet = graph.nodesOf(TopologyLayer.internet).single;
    expect(internet.id, 'internet');

    // Domain www dinormalisasi menjadi root domain dan tidak duplikat.
    final domainNodes = graph.nodesOf(TopologyLayer.domain);
    expect(
      domainNodes.map((n) => n.label).toSet(),
      containsAll([
        'app.example.com',
        'wp.example.com',
        'static.example.com',
        'blog.example.com',
      ]),
    );
    expect(domainNodes.where((n) => n.label == 'app.example.com').length, 1);

    final nginx = graph.nodesOf(TopologyLayer.proxy).single;
    expect(nginx.label, 'Nginx');
    expect(nginx.status, 'active');
    expect(nginx.facts['Aktif'], '2');

    // Situs dari Nginx, web app domain, dan port tunnel.
    final siteLabels = graph.nodesOf(TopologyLayer.site).map((n) => n.label);
    expect(
      siteLabels,
      containsAll(['app.example.com', 'wp.example.com', 'Blog']),
    );

    // Upstream target proxy, PHP-FPM, port 4000, dan container web-app.
    final upstreamIds = graph.nodesOf(TopologyLayer.upstream).map((n) => n.id);
    expect(upstreamIds, contains('upstream:target:127.0.0.1:3000'));
    expect(upstreamIds, contains('upstream:php:unix:/run/php/php8.3-fpm.sock'));
    expect(upstreamIds, contains('upstream:port:4000'));
    expect(upstreamIds, contains('container:web-app'));

    // Database dari container mysql & service postgresql.
    final dbLabels = graph.nodesOf(TopologyLayer.database).map((n) => n.label);
    expect(dbLabels, containsAll(['mysql-db', 'PostgreSQL']));

    // Edge penting: internet → domain → nginx → situs → upstream → container.
    bool hasEdge(String from, String to) =>
        graph.edges.any((e) => e.from == from && e.to == to);
    expect(hasEdge('internet', 'domain:app.example.com'), isTrue);
    expect(hasEdge('domain:app.example.com', 'proxy:nginx'), isTrue);
    final appSite = graph.nodes.firstWhere(
      (n) => n.layer == TopologyLayer.site && n.label == 'app.example.com',
    );
    expect(hasEdge('proxy:nginx', appSite.id), isTrue);
    expect(hasEdge(appSite.id, 'upstream:target:127.0.0.1:3000'), isTrue);
    expect(
      hasEdge('upstream:target:127.0.0.1:3000', 'container:web-app'),
      isTrue,
    );
    expect(hasEdge('container:web-app', 'db:mysql-db'), isTrue);

    // Semua edge menunjuk node yang benar-benar ada, tidak ada self-loop.
    final ids = graph.nodes.map((n) => n.id).toSet();
    for (final edge in graph.edges) {
      expect(ids, contains(edge.from));
      expect(ids, contains(edge.to));
      expect(edge.from, isNot(edge.to));
    }
    expect(graph.nodes.map((n) => n.id).toSet().length, graph.nodes.length);
  });

  test('buildGraph tetap punya akar dan host saat server belum punya data', () {
    final graph = TopologyService.buildGraph(profile: profile);
    expect(graph.nodesOf(TopologyLayer.internet).single.id, 'internet');
    final host = graph.nodesOf(TopologyLayer.domain).single;
    expect(host.layer, TopologyLayer.domain);
    expect(host.label, profile.address);
    expect(
      graph.edges.any((e) => e.from == 'internet' && e.to == host.id),
      isTrue,
    );
    expect(graph.nodesOf(TopologyLayer.site), isEmpty);
  });

  test('node status mengikuti vhost/container yang nonaktif atau mati', () {
    final graph = TopologyService.buildGraph(
      profile: profile,
      sites: const [
        NginxSite(
          name: 'off.example.com',
          path: '/etc/nginx/sites-available/off.example.com',
          enabled: false,
          domains: ['off.example.com'],
          proxyTarget: 'http://127.0.0.1:9000',
        ),
      ],
      docker: DockerOverview(
        available: true,
        containers: [
          _container(
            name: 'worker',
            image: 'worker:latest',
            state: 'exited',
            ports: '0.0.0.0:9000->9000/tcp',
          ),
        ],
      ),
    );
    final nginx = graph.nodesOf(TopologyLayer.proxy).single;
    expect(nginx.status, 'disabled');
    final site = graph.nodesOf(TopologyLayer.site).single;
    expect(site.status, 'disabled');
    final container = graph.nodes.firstWhere(
      (n) => n.kind == TopologyNodeKind.container,
    );
    expect(container.status, 'stopped');
    final upstream = graph.nodes.firstWhere(
      (n) => n.id == 'upstream:target:127.0.0.1:9000',
    );
    expect(upstream.facts['Target'], '127.0.0.1:9000');
    expect(
      graph.edges.any((e) => e.from == upstream.id && e.to == container.id),
      isTrue,
    );
  });

  test(
    'TopologyLayout menempatkan satu kolom per lapisan tanpa tumpang tindih',
    () {
      final graph = TopologyService.buildGraph(
        profile: profile,
        sites: const [
          NginxSite(
            name: 'a.example.com',
            path: '/etc/nginx/sites-available/a',
            enabled: true,
            domains: ['a.example.com'],
          ),
          NginxSite(
            name: 'b.example.com',
            path: '/etc/nginx/sites-available/b',
            enabled: true,
            domains: ['b.example.com'],
          ),
        ],
      );
      final layout = TopologyLayout.compute(graph);
      expect(layout.rects.length, graph.nodes.length);
      expect(
        layout.canvasSize.width,
        greaterThan(6 * TopologyLayout.nodeWidth),
      );
      expect(layout.canvasSize.height, greaterThan(0));

      // Kolom domain berada di kanan kolom internet, dan semua node dalam satu
      // lapisan punya x yang sama.
      for (final layer in TopologyLayer.values) {
        final rects = graph
            .nodesOf(layer)
            .map((n) => layout.rects[n.id]!)
            .toList();
        if (rects.length > 1) {
          for (final rect in rects) {
            expect(rect.left, rects.first.left);
          }
        }
      }
      final list = layout.rects.values.toList();
      for (var i = 0; i < list.length; i++) {
        for (var j = i + 1; j < list.length; j++) {
          expect(
            list[i].overlaps(list[j]),
            isFalse,
            reason: 'node ${i} dan ${j} tidak boleh bertumpuk',
          );
        }
      }
      final internet = layout.rects['internet']!;
      final domain = layout.rects.values.firstWhere(
        (r) => r.left > internet.left && r.center.dy == internet.center.dy,
      );
      expect(domain.left, greaterThan(internet.right));
    },
  );

  test('fakta situs nginx memuat jenis, port, proxy, root, atau fastcgi', () {
    final graph = TopologyService.buildGraph(
      profile: profile,
      sites: const [
        NginxSite(
          name: 'proxy.example.com',
          path: '/etc/nginx/sites-available/proxy.example.com',
          enabled: true,
          domains: ['proxy.example.com'],
          ports: [80, 443],
          proxyTarget: 'http://127.0.0.1:8080',
        ),
      ],
    );
    final site = graph.nodesOf(TopologyLayer.site).single;
    expect(site.facts['Jenis'], 'proxy');
    expect(site.facts['Domain'], 'proxy.example.com');
    expect(site.facts['Port'], '80, 443');
    expect(site.facts['Proxy'], 'http://127.0.0.1:8080');
    expect(site.actions, contains(TopologyAction.openNginx));
    expect(site.actions, contains(TopologyAction.openDomainCheck));
    expect(site.layer, TopologyLayer.site);
  });
}
