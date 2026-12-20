import '../data/topology_models.dart';

/// Graf contoh untuk mode demo Peta Arsitektur.
///
/// Dipakai pengguna baru yang belum punya VPS: seluruh alur peta (pan/zoom,
/// detail node, audit keandalan, ekspor) bisa dicoba tanpa koneksi SSH.
/// Datanya fiktif dan sengaja memuat satu-dua masalah supaya nilai audit
/// langsung terlihat.
abstract final class TopologyDemo {
  static const serverLabel = 'ngopi.example.com';

  /// Listener fiktif: MySQL terbuka ke publik (temuan kritis audit) dan dua
  /// port aplikasi loopback di belakang Nginx.
  static const List<PortListener> listeners = [
    PortListener(
      protocol: 'tcp',
      address: '0.0.0.0',
      port: 80,
      process: 'nginx',
    ),
    PortListener(
      protocol: 'tcp',
      address: '0.0.0.0',
      port: 443,
      process: 'nginx',
    ),
    PortListener(
      protocol: 'tcp',
      address: '127.0.0.1',
      port: 8081,
      process: 'toko-app',
    ),
    PortListener(
      protocol: 'tcp',
      address: '127.0.0.1',
      port: 8082,
      process: 'api-app',
    ),
    PortListener(
      protocol: 'tcp',
      address: '0.0.0.0',
      port: 3306,
      process: 'mysqld',
      pid: 812,
    ),
  ];

  static const _webNodes = <TopologyNode>[
    TopologyNode(
      id: 'internet',
      label: 'Internet',
      subtitle: 'Pengunjung publik',
      layer: TopologyLayer.internet,
      kind: TopologyNodeKind.internet,
    ),
    TopologyNode(
      id: 'domain:ngopi.example.com',
      label: 'ngopi.example.com',
      subtitle: 'A → 103.150.62.11',
      layer: TopologyLayer.domain,
      kind: TopologyNodeKind.domain,
      facts: {'DNS': 'A 103.150.62.11', 'TLS': "Let's Encrypt (aktif)"},
    ),
    TopologyNode(
      id: 'proxy:nginx',
      label: 'Nginx',
      subtitle: 'nginx 1.24 • :80, :443',
      layer: TopologyLayer.proxy,
      kind: TopologyNodeKind.nginx,
      status: 'running',
      facts: {'Versi': 'nginx/1.24.0', 'Port': '80, 443'},
    ),
    TopologyNode(
      id: 'site:toko.example.com',
      label: 'toko.example.com',
      subtitle: 'Proxy ke 127.0.0.1:8081',
      layer: TopologyLayer.site,
      kind: TopologyNodeKind.site,
      status: 'active',
      facts: {
        'Proxy': 'http://127.0.0.1:8081',
        'Root': '/var/www/toko',
        'SSL': 'aktif',
      },
    ),
    TopologyNode(
      id: 'site:api.example.com',
      label: 'api.example.com',
      subtitle: 'Proxy ke 127.0.0.1:8082',
      layer: TopologyLayer.site,
      kind: TopologyNodeKind.site,
      status: 'active',
      facts: {
        'Proxy': 'http://127.0.0.1:8082',
        'Root': '/var/www/api',
        'SSL': 'aktif',
      },
    ),
    TopologyNode(
      id: 'container:toko-app',
      label: 'toko-app',
      subtitle: 'ghcr.io/ngopi/toko:1.4',
      layer: TopologyLayer.upstream,
      kind: TopologyNodeKind.container,
      status: 'running',
      facts: {
        'Image': 'ghcr.io/ngopi/toko:1.4',
        'Port': '8081',
        'Status': 'Up 3 hari',
      },
    ),
    TopologyNode(
      id: 'container:api-app',
      label: 'api-app',
      subtitle: 'ghcr.io/ngopi/api:2.1',
      layer: TopologyLayer.upstream,
      kind: TopologyNodeKind.container,
      status: 'running',
      facts: {
        'Image': 'ghcr.io/ngopi/api:2.1',
        'Port': '8082',
        'Status': 'Up 3 hari',
      },
    ),
    TopologyNode(
      id: 'db:mysql',
      label: 'MySQL',
      subtitle: 'mysql:8.0 • :3306',
      layer: TopologyLayer.database,
      kind: TopologyNodeKind.database,
      status: 'running',
      facts: {'Image': 'mysql:8.0', 'Port': '3306'},
    ),
  ];

  static const _webEdges = <TopologyEdge>[
    TopologyEdge(from: 'internet', to: 'domain:ngopi.example.com'),
    TopologyEdge(from: 'domain:ngopi.example.com', to: 'proxy:nginx'),
    TopologyEdge(
      from: 'proxy:nginx',
      to: 'site:toko.example.com',
      label: 'server_name',
    ),
    TopologyEdge(
      from: 'proxy:nginx',
      to: 'site:api.example.com',
      label: 'server_name',
    ),
    TopologyEdge(
      from: 'site:toko.example.com',
      to: 'container:toko-app',
      label: 'proxy_pass',
    ),
    TopologyEdge(
      from: 'site:api.example.com',
      to: 'container:api-app',
      label: 'proxy_pass',
    ),
    TopologyEdge(from: 'container:toko-app', to: 'db:mysql'),
    TopologyEdge(from: 'container:api-app', to: 'db:mysql'),
  ];

  /// Node tambahan untuk mode "Semua layanan": socket MySQL yang mendengar
  /// di publik, ditandai audit sebagai port sensitif yang terekspos.
  static const _portNode = TopologyNode(
    id: 'port:3306',
    label: 'mysqld :3306',
    subtitle: '0.0.0.0 • tcp',
    layer: TopologyLayer.database,
    kind: TopologyNodeKind.service,
    facts: {'Bind': '0.0.0.0:3306', 'Proses': 'mysqld (pid 812)'},
  );

  /// Graf demo sesuai mode tampilan. `generatedAt` sengaja tetap supaya
  /// pratinjau dan tes deterministik.
  static TopologyGraph graph([TopologyViewMode mode = TopologyViewMode.all]) {
    final all = mode == TopologyViewMode.all;
    return TopologyGraph(
      nodes: [..._webNodes, if (all) _portNode],
      edges: [
        ..._webEdges,
        if (all) const TopologyEdge(from: 'db:mysql', to: 'port:3306'),
      ],
      generatedAt: DateTime(2026, 12, 20, 9, 30),
      serverKey: 'demo:ngopi.example.com',
      serverLabel: serverLabel,
      viewMode: mode,
    );
  }
}
