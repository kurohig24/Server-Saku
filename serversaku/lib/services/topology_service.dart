import '../data/models.dart';
import '../data/ops_models.dart';
import '../data/topology_models.dart';
import 'discovery_service.dart';
import 'nginx_service.dart';
import 'ops_service.dart';
import 'ssh_service.dart';

/// Hasil pemindaian mentah untuk peta arsitektur, termasuk sumber yang gagal.
class TopologySources {
  final List<NginxSite> sites;
  final List<WebAppDef> webApps;
  final DockerOverview docker;
  final List<PortListener> listeners;
  final List<String> warnings;

  const TopologySources({
    this.sites = const [],
    this.webApps = const [],
    this.docker = const DockerOverview(available: false),
    this.listeners = const [],
    this.warnings = const [],
  });
}

/// Mengumpulkan data dari Nginx, penemuan web app/port, Docker, dan daftar
/// layanan lalu menyusun peta arsitektur berlapis:
/// Internet → Domain → Nginx → Situs → Upstream/Container → Database.
class TopologyService {
  final SshService ssh;
  TopologyService(this.ssh);

  Future<TopologyGraph> load({
    ServerProfile? profile,
    List<ServiceDef> services = const [],
    TopologyViewMode viewMode = TopologyViewMode.web,
  }) async {
    final sources = await fetchSources();
    return buildGraph(
      profile: profile,
      services: services,
      sites: sources.sites,
      webApps: sources.webApps,
      docker: sources.docker,
      listeners: sources.listeners,
      warnings: sources.warnings,
      viewMode: viewMode,
    );
  }

  /// Ambil semua sumber secara paralel; kegagalan satu sumber dicatat sebagai
  /// peringatan alih-alih membuat peta kosong tanpa penjelasan.
  Future<TopologySources> fetchSources() async {
    final sitesFuture = _capture(
      'Nginx',
      () => NginxService(ssh).sites(),
      const <NginxSite>[],
    );
    final webAppsFuture = _capture(
      'Web app',
      () => DiscoveryService(ssh).discoverWebApps(),
      const <WebAppDef>[],
    );
    final dockerFuture = _capture(
      'Docker',
      () => DockerService(ssh).overview(),
      const DockerOverview(available: false),
    );
    final portsFuture = _capture(
      'Port',
      () async => DiscoveryService.parseListeners(
        await ssh.run(DiscoveryService.portsCommand),
      ),
      const <PortListener>[],
    );

    final sites = await sitesFuture;
    final webApps = await webAppsFuture;
    final docker = await dockerFuture;
    final ports = await portsFuture;
    return TopologySources(
      sites: sites.$1,
      webApps: webApps.$1,
      docker: docker.$1,
      listeners: ports.$1,
      warnings: [
        for (final item in [sites, webApps, docker, ports])
          if (item.$2 != null) item.$2!,
      ],
    );
  }

  Future<(T, String?)> _capture<T>(
    String label,
    Future<T> Function() run,
    T fallback,
  ) async {
    try {
      return (await run(), null);
    } catch (error) {
      return (fallback, '$label: ${_errorText(error)}');
    }
  }

  static String _errorText(Object error) {
    var text = error.toString().replaceFirst('Exception: ', '').trim();
    if (text.isEmpty) text = 'gagal dimuat';
    if (text.length > 120) text = '${text.substring(0, 120)}…';
    return text;
  }

  static final _domainRe = RegExp(
    r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$',
  );
  static final _dbRe = RegExp(
    r'mysql|mariadb|postgres|postgresql|mongo|redis|memcached|mssql|clickhouse|influx|cockroach|cassandra',
    caseSensitive: false,
  );
  static final _webServiceRe = RegExp(
    r'nginx|apache|httpd|caddy|php|fpm|gunicorn|uwsgi|node|opencode',
    caseSensitive: false,
  );

  /// Builder murni supaya bisa diuji tanpa SSH.
  static TopologyGraph buildGraph({
    ServerProfile? profile,
    List<NginxSite> sites = const [],
    List<WebAppDef> webApps = const [],
    List<ServiceDef> services = const [],
    DockerOverview docker = const DockerOverview(available: false),
    List<PortListener> listeners = const [],
    List<String> warnings = const [],
    TopologyViewMode viewMode = TopologyViewMode.web,
    String serverKey = '',
    String serverLabel = '',
    DateTime? now,
  }) {
    final stamp = now ?? DateTime.now();
    final key = serverKey.isNotEmpty
        ? serverKey
        : (profile == null ? '' : '${profile.host}:${profile.port}');
    final label = serverLabel.isNotEmpty
        ? serverLabel
        : (profile?.name ?? '');
    if (viewMode == TopologyViewMode.all) {
      return _buildAllServicesGraph(
        profile: profile,
        sites: sites,
        webApps: webApps,
        services: services,
        docker: docker,
        listeners: listeners,
        warnings: warnings,
        serverKey: key,
        serverLabel: label,
        now: stamp,
      );
    }
    final nodes = <TopologyNode>[];
    final edges = <TopologyEdge>[];
    final nodeIds = <String>{};
    final edgeIndex = <String, int>{};

    void addNode(TopologyNode node) {
      if (nodeIds.add(node.id)) nodes.add(node);
    }

    void addEdge(String from, String to, [String label = '']) {
      if (from == to || !nodeIds.contains(from) || !nodeIds.contains(to)) {
        return;
      }
      final key = '$from→$to';
      final index = edgeIndex[key];
      if (index != null) {
        final existing = edges[index];
        if (label.isEmpty || existing.label.split(' • ').contains(label)) {
          return;
        }
        edges[index] = TopologyEdge(
          from: from,
          to: to,
          label: existing.label.isEmpty
              ? label
              : '${existing.label} • $label',
        );
        return;
      }
      edgeIndex[key] = edges.length;
      edges.add(TopologyEdge(from: from, to: to, label: label));
    }

    // 0. Internet selalu ada sebagai akar peta.
    const internetId = 'internet';
    addNode(
      const TopologyNode(
        id: internetId,
        label: 'Internet',
        subtitle: 'Klien & pengunjung',
        layer: TopologyLayer.internet,
        kind: TopologyNodeKind.internet,
      ),
    );

    // 1. Domain dari vhost Nginx, URL web app, dan sertifikat terdeteksi.
    final domains = <String, String>{};
    void noteDomain(String raw, String source) {
      var domain = raw.trim().toLowerCase();
      if (domain.startsWith('www.')) domain = domain.substring(4);
      if (domain.isEmpty || !_domainRe.hasMatch(domain)) return;
      domains.putIfAbsent(domain, () => source);
    }

    for (final site in sites) {
      for (final domain in site.domains) {
        noteDomain(domain, 'Nginx');
      }
    }
    for (final app in webApps) {
      final host = _hostOf(app.url);
      if (host != null) noteDomain(host, _sourceLabel(app.sourceKey));
    }

    final hostId = profile != null ? 'host:${profile.address}' : null;
    if (domains.isEmpty && hostId != null) {
      addNode(
        TopologyNode(
          id: hostId,
          label: profile!.address,
          subtitle: profile.name,
          layer: TopologyLayer.domain,
          kind: TopologyNodeKind.host,
          facts: {
            'Host': profile.host,
            'Port SSH': '${profile.port}',
            'Pengguna': profile.username,
          },
          actions: const [TopologyAction.openDomainCheck],
        ),
      );
      addEdge(internetId, hostId);
    }
    for (final entry in domains.entries) {
      final id = 'domain:${entry.key}';
      addNode(
        TopologyNode(
          id: id,
          label: entry.key,
          subtitle: entry.value,
          layer: TopologyLayer.domain,
          kind: TopologyNodeKind.domain,
          facts: {'Domain': entry.key, 'Sumber': entry.value},
          actions: const [TopologyAction.openDomainCheck],
        ),
      );
      addEdge(internetId, id, 'HTTPS');
    }

    String? firstDomainOrHost() {
      if (domains.isNotEmpty) return 'domain:${domains.keys.first}';
      return hostId;
    }

    final siteDomains = <String>{};
    for (final site in sites) {
      for (final domain in site.domains) {
        var normalized = domain.trim().toLowerCase();
        if (normalized.startsWith('www.')) {
          normalized = normalized.substring(4);
        }
        if (domains.containsKey(normalized)) siteDomains.add(normalized);
      }
    }

    // 2. Nginx sebagai reverse proxy / web server.
    String? proxyId;
    if (sites.isNotEmpty) {
      proxyId = 'proxy:nginx';
      final enabled = sites.where((s) => s.enabled).length;
      addNode(
        TopologyNode(
          id: proxyId,
          label: 'Nginx',
          subtitle: '$enabled/${sites.length} vhost aktif',
          layer: TopologyLayer.proxy,
          kind: TopologyNodeKind.nginx,
          status: enabled > 0 ? 'active' : 'disabled',
          facts: {
            'Total vhost': '${sites.length}',
            'Aktif': '$enabled',
            'Nonaktif': '${sites.length - enabled}',
          },
          actions: const [TopologyAction.openNginx],
        ),
      );
      for (final domain in siteDomains) {
        addEdge('domain:$domain', proxyId, 'proxy');
      }
      if (siteDomains.isEmpty) {
        final root = firstDomainOrHost();
        if (root != null) addEdge(root, proxyId, 'vhost');
      }
    }

    // 3. Situs Nginx.
    final coveredDomains = <String>{};
    final sitePorts = <int, String>{};
    for (final site in sites) {
      // ID stabil (tanpa indeks) supaya diff, blueprint, dan cache tidak
      // menganggap situs yang sama sebagai node baru setiap refresh.
      final id = 'site:${site.name}';
      final facts = <String, String>{
        'Jenis': site.kind,
        'Status': site.enabled ? 'aktif' : 'nonaktif',
      };
      if (site.domains.isNotEmpty) {
        facts['Domain'] = site.domains.join(', ');
      }
      if (site.ports.isNotEmpty) {
        facts['Port'] = site.ports.join(', ');
      }
      if (site.proxyTarget != null && site.proxyTarget!.isNotEmpty) {
        facts['Proxy'] = site.proxyTarget!;
      }
      if (site.root != null && site.root!.isNotEmpty) {
        facts['Root'] = site.root!;
      }
      if (site.fastcgi != null && site.fastcgi!.isNotEmpty) {
        facts['FastCGI'] = site.fastcgi!;
      }
      addNode(
        TopologyNode(
          id: id,
          label: site.displayName,
          subtitle: '${_kindLabel(site.kind)} • ${site.path}',
          layer: TopologyLayer.site,
          kind: TopologyNodeKind.site,
          status: site.enabled ? 'active' : 'disabled',
          facts: facts,
          actions: const [
            TopologyAction.openNginx,
            TopologyAction.openDomainCheck,
          ],
        ),
      );
      final normalizedDomains = site.domains
          .map((d) {
            var v = d.trim().toLowerCase();
            if (v.startsWith('www.')) v = v.substring(4);
            return v;
          })
          .where(domains.containsKey)
          .toList();
      if (normalizedDomains.isNotEmpty) {
        for (final domain in normalizedDomains) {
          coveredDomains.add(domain);
          addEdge('domain:$domain', id, site.kind);
          if (proxyId != null) addEdge(proxyId, id, site.kind);
        }
      } else if (proxyId != null) {
        addEdge(proxyId, id, site.kind);
      } else {
        final root = firstDomainOrHost();
        addEdge(root ?? internetId, id, site.kind);
      }
      final port = _portOf(site.ports);
      if (port != null) sitePorts[port] = id;
    }

    // 4. Web app hasil penemuan (termasuk port lokal yang di-tunnel).
    final usedNames = <String>{};
    final portNodes = <int, String>{};
    final proxyTargetPorts = <int>{
      for (final site in sites)
        if (site.isProxy && site.proxyTarget != null)
          if (_portOfWorkload(site.proxyTarget!) case final int port) port,
    };
    for (final app in webApps) {
      final host = _hostOf(app.url);
      final port = app.remotePort;
      if (host != null && coveredDomains.contains(host)) continue;
      if (port != null && portNodes.containsKey(port)) continue;
      if (port != null && proxyTargetPorts.contains(port)) continue;

      if (port != null && port > 0) {
        final id = 'upstream:port:$port';
        portNodes[port] = id;
        addNode(
          TopologyNode(
            id: id,
            label: app.name,
            subtitle: '${app.remoteHost}:$port',
            layer: TopologyLayer.upstream,
            kind: TopologyNodeKind.upstream,
            facts: {
              'Alamat': '${app.remoteHost}:$port',
              'Sumber': app.sourceKey.isEmpty ? 'port' : app.sourceKey,
            },
            actions: const [
              TopologyAction.openWebApps,
              TopologyAction.openServices,
            ],
          ),
        );
        final root = proxyId ?? sitePorts[port] ?? firstDomainOrHost();
        addEdge(root ?? internetId, id, 'port $port');
      } else {
        final nameKey = host ?? app.name.toLowerCase();
        if (!usedNames.add(nameKey)) continue;
        final id = 'site:web:${app.name}';
        addNode(
          TopologyNode(
            id: id,
            label: app.name,
            subtitle: app.url.isEmpty ? _sourceLabel(app.sourceKey) : app.url,
            layer: TopologyLayer.site,
            kind: TopologyNodeKind.site,
            facts: {
              if (host != null) 'Domain': host,
              if (app.url.isNotEmpty) 'URL': app.url,
              'Sumber': _sourceLabel(app.sourceKey),
            },
            actions: const [
              TopologyAction.openWebApps,
              TopologyAction.openDomainCheck,
            ],
          ),
        );
        if (host != null && domains.containsKey(host)) {
          addEdge('domain:$host', id, _sourceLabel(app.sourceKey));
        } else if (proxyId != null) {
          addEdge(proxyId, id, 'web app');
        } else {
          final root = firstDomainOrHost();
          addEdge(root ?? internetId, id, 'web app');
        }
      }
    }

    // 5. Upstream dari konfigurasi Nginx (proxy_pass / fastcgi_pass).
    final upstreamTargets = <String, String>{};
    for (final site in sites) {
      final siteId = 'site:${site.name}';
      if (site.isProxy && site.proxyTarget != null) {
        final target = site.proxyTarget!
            .replaceFirst(RegExp(r'^https?://'), '')
            .replaceAll(RegExp(r'/$'), '');
        if (target.isEmpty) continue;
        final id = 'upstream:target:$target';
        upstreamTargets[target] = id;
        addNode(
          TopologyNode(
            id: id,
            label: target,
            subtitle: 'Proxy target',
            layer: TopologyLayer.upstream,
            kind: TopologyNodeKind.upstream,
            facts: {'Target': target, 'Situs': site.displayName},
            actions: const [TopologyAction.openNginx],
          ),
        );
        addEdge(siteId, id, 'proxy_pass');
        final targetPort = _portOfWorkload(target);
        if (targetPort != null) {
          final existing = portNodes[targetPort];
          if (existing != null) addEdge(id, existing, 'port $targetPort');
        }
      } else if (site.isPhp && site.fastcgi != null) {
        final socket = site.fastcgi!;
        final id = 'upstream:php:$socket';
        addNode(
          TopologyNode(
            id: id,
            label: 'PHP-FPM',
            subtitle: socket,
            layer: TopologyLayer.upstream,
            kind: TopologyNodeKind.upstream,
            facts: {'Socket': socket, 'Situs': site.displayName},
            actions: const [TopologyAction.openNginx],
          ),
        );
        addEdge(siteId, id, 'fastcgi_pass');
      }
    }

    // 6. Container Docker.
    final projectToAppId = <String, String>{};
    final publishedPorts = <int, String>{};
    for (final container in docker.containers) {
      final isDb =
          _dbRe.hasMatch(container.image) || _dbRe.hasMatch(container.name);
      final id = '${isDb ? 'db' : 'container'}:${container.name}';
      if (!isDb && container.project.isNotEmpty) {
        projectToAppId.putIfAbsent(container.project, () => id);
      }
      final facts = <String, String>{
        'Image': container.image,
        'Status': container.status.isEmpty ? container.state : container.status,
        if (container.ports.isNotEmpty && container.ports != '—')
          'Port': container.ports,
        if (container.project.isNotEmpty) 'Project': container.project,
      };
      addNode(
        TopologyNode(
          id: id,
          label: container.name,
          subtitle: isDb
              ? '${container.image} • database'
              : '${container.image} • ${container.running ? 'berjalan' : container.state}',
          layer: isDb ? TopologyLayer.database : TopologyLayer.upstream,
          kind: isDb ? TopologyNodeKind.database : TopologyNodeKind.container,
          status: container.running ? 'running' : 'stopped',
          facts: facts,
          actions: const [TopologyAction.openDocker],
        ),
      );
      if (!isDb) {
        final ports = _publishedPorts(container.ports);
        for (final port in ports) {
          publishedPorts[port] = id;
        }
      }
    }

    // Sambungkan container non-database ke situs/upstream yang cocok port.
    final matchedContainers = <String>{};
    for (final entry in publishedPorts.entries) {
      final containerId = entry.value;
      final siteId = sitePorts[entry.key];
      final upstreamId = portNodes[entry.key];
      if (siteId != null) {
        addEdge(siteId, containerId, 'port ${entry.key}');
        matchedContainers.add(containerId);
      }
      if (upstreamId != null) {
        addEdge(upstreamId, containerId, 'port ${entry.key}');
        matchedContainers.add(containerId);
      }
      for (final target in upstreamTargets.entries) {
        if (_portOfWorkload(target.key) == entry.key) {
          addEdge(target.value, containerId, 'port ${entry.key}');
          matchedContainers.add(containerId);
        }
      }
    }
    for (final container in docker.containers) {
      final isDb =
          _dbRe.hasMatch(container.image) || _dbRe.hasMatch(container.name);
      final id = '${isDb ? 'db' : 'container'}:${container.name}';
      if (!isDb) {
        if (!matchedContainers.contains(id)) {
          final root = proxyId ?? firstDomainOrHost();
          addEdge(root ?? internetId, id, 'docker');
        }
      }
    }

    // 7. Layanan database & layanan sistem yang relevan.
    final dbNames = <String>{
      for (final n in nodes.where((n) => n.layer == TopologyLayer.database))
        n.label.toLowerCase(),
    };
    for (final service in services) {
      final key = '${service.name} ${service.unit}'.toLowerCase();
      if (_dbRe.hasMatch(key)) {
        final base = _dbServiceName(key);
        if (!dbNames.add(base)) continue;
        final id = 'db:service:${service.unit}';
        addNode(
          TopologyNode(
            id: id,
            label: service.name,
            subtitle: '${service.unit} • database',
            layer: TopologyLayer.database,
            kind: TopologyNodeKind.database,
            facts: {'Unit': service.unit, 'Deskripsi': service.description},
            actions: const [
              TopologyAction.openServices,
              TopologyAction.openDocker,
            ],
          ),
        );
        final apps = nodes
            .where(
              (n) =>
                  n.layer == TopologyLayer.upstream &&
                  n.kind != TopologyNodeKind.upstream,
            )
            .map((n) => n.id)
            .toList();
        if (apps.isNotEmpty) {
          for (final app in apps.take(4)) {
            addEdge(app, id, 'database');
          }
        } else {
          final root = proxyId ?? firstDomainOrHost();
          addEdge(root ?? internetId, id, 'database');
        }
      } else {
        if (key.contains('nginx') && proxyId != null) continue;
        if (key.contains('docker') || key.contains('containerd')) continue;
        if (key.contains('ssh') || key.contains('systemd')) continue;
        final id = 'service:${service.unit}';
        addNode(
          TopologyNode(
            id: id,
            label: service.name,
            subtitle: service.unit,
            layer: TopologyLayer.upstream,
            kind: TopologyNodeKind.service,
            facts: {'Unit': service.unit, 'Deskripsi': service.description},
            actions: const [
              TopologyAction.openServices,
              TopologyAction.openWebApps,
            ],
          ),
        );
        final root =
            (_webServiceRe.hasMatch(key) ? proxyId : null) ??
            proxyId ??
            firstDomainOrHost();
        addEdge(root ?? internetId, id, 'layanan');
      }
    }

    // 8. Database container: sambungkan dari app satu project, atau dari
    // node upstream/root supaya tetap terhubung.
    for (final container in docker.containers) {
      final isDb =
          _dbRe.hasMatch(container.image) || _dbRe.hasMatch(container.name);
      if (!isDb) continue;
      final id = 'db:${container.name}';
      final linked = container.project.isNotEmpty
          ? projectToAppId[container.project]
          : null;
      final hasIncoming = edges.any((e) => e.to == id);
      if (hasIncoming) continue;
      if (linked != null && linked != id) {
        addEdge(linked, id, 'database');
      } else {
        final upstreams = nodes
            .where(
              (n) =>
                  n.layer == TopologyLayer.upstream &&
                  n.kind == TopologyNodeKind.container,
            )
            .map((n) => n.id)
            .toList();
        if (upstreams.isNotEmpty) {
          addEdge(upstreams.first, id, 'database');
        } else {
          final root = proxyId ?? firstDomainOrHost();
          addEdge(root ?? internetId, id, 'database');
        }
      }
    }

    return TopologyGraph(
      nodes: List.unmodifiable(nodes),
      edges: List.unmodifiable(edges),
      generatedAt: stamp,
      serverKey: key,
      serverLabel: label,
      viewMode: TopologyViewMode.web,
      warnings: warnings,
    );
  }

  static TopologyGraph _buildAllServicesGraph({
    ServerProfile? profile,
    List<NginxSite> sites = const [],
    List<WebAppDef> webApps = const [],
    List<ServiceDef> services = const [],
    DockerOverview docker = const DockerOverview(available: false),
    List<PortListener> listeners = const [],
    List<String> warnings = const [],
    String serverKey = '',
    String serverLabel = '',
    required DateTime now,
  }) {
    final base = buildGraph(
      profile: profile,
      sites: sites,
      webApps: webApps,
      services: services,
      docker: docker,
      now: now,
    );
    final nodes = List<TopologyNode>.of(base.nodes);
    final edges = List<TopologyEdge>.of(base.edges);
    final nodeIds = {for (final node in nodes) node.id};
    final edgeIndex = <String, int>{
      for (var i = 0; i < edges.length; i++)
        '${edges[i].from}→${edges[i].to}': i,
    };

    void addNode(TopologyNode node) {
      if (nodeIds.add(node.id)) nodes.add(node);
    }

    void addEdge(String from, String to, [String label = '']) {
      if (from == to || !nodeIds.contains(from) || !nodeIds.contains(to)) {
        return;
      }
      final key = '$from→$to';
      final index = edgeIndex[key];
      if (index != null) {
        final existing = edges[index];
        if (label.isEmpty || existing.label.split(' • ').contains(label)) {
          return;
        }
        edges[index] = TopologyEdge(
          from: from,
          to: to,
          label: existing.label.isEmpty ? label : '${existing.label} • $label',
        );
        return;
      }
      edgeIndex[key] = edges.length;
      edges.add(TopologyEdge(from: from, to: to, label: label));
    }

    // Host selalu tampil di mode ini supaya listener loopback punya akar.
    final hostId = 'host:${profile?.address ?? 'server'}';
    if (!nodeIds.contains(hostId)) {
      addNode(
        TopologyNode(
          id: hostId,
          label: profile?.address ?? 'Server',
          subtitle: profile?.name ?? 'VPS ini',
          layer: TopologyLayer.domain,
          kind: TopologyNodeKind.host,
          facts: {
            if (profile != null) 'Host': profile.host,
            if (profile != null) 'Port SSH': '${profile.port}',
            if (profile != null) 'Pengguna': profile.username,
          },
          actions: const [TopologyAction.openDomainCheck],
        ),
      );
      addEdge('internet', hostId, 'host');
    }

    TopologyNode? proxyFor(String process) {
      final name = process.toLowerCase();
      if (name.isEmpty) return null;
      for (final node in nodes.where((n) => n.layer == TopologyLayer.proxy)) {
        final label = node.label.toLowerCase();
        final unit = (node.facts['Unit'] ?? '')
            .toLowerCase()
            .replaceAll('.service', '');
        if (label.contains(name) ||
            name.contains(label) ||
            (unit.isNotEmpty && name.contains(unit))) {
          return node;
        }
      }
      return null;
    }

    TopologyNode dbFor(String process, int port) {
      final key = process.toLowerCase();
      for (final node in nodes.where(
        (n) => n.layer == TopologyLayer.database,
      )) {
        final label = node.label.toLowerCase();
        if (label.isNotEmpty && (key.contains(label) || label.contains(key))) {
          return node;
        }
      }
      final id = 'db:listen:$process';
      addNode(
        TopologyNode(
          id: id,
          label: _prettyProcess(process),
          subtitle: 'database • :$port',
          layer: TopologyLayer.database,
          kind: TopologyNodeKind.database,
          facts: {'Proses': process, 'Port': '$port'},
          actions: const [TopologyAction.openServices],
        ),
      );
      return nodes.firstWhere((node) => node.id == id);
    }

    // Port publik hasil publish container → node container/database.
    final containerByPort = <int, String>{};
    for (final container in docker.containers) {
      final isDb =
          _dbRe.hasMatch(container.image) || _dbRe.hasMatch(container.name);
      final id = '${isDb ? 'db' : 'container'}:${container.name}';
      if (!nodeIds.contains(id)) continue;
      for (final port in _publishedPorts(container.ports)) {
        containerByPort[port] = id;
      }
    }

    // Port yang sudah diwakili node upstream/database lain tidak diduplikasi.
    bool covered(int port) {
      final pattern = RegExp('(^|\\D)$port(\\D|\$)');
      for (final node in nodes) {
        if (node.layer != TopologyLayer.upstream &&
            node.layer != TopologyLayer.database) {
          continue;
        }
        if (node.id == 'upstream:port:$port') return true;
        for (final field in const ['Alamat', 'Target', 'Socket', 'Port']) {
          final value = node.facts[field];
          if (value != null && pattern.hasMatch(value)) return true;
        }
      }
      return false;
    }

    final byPort = <int, List<PortListener>>{};
    for (final listener in listeners) {
      byPort.putIfAbsent(listener.port, () => []).add(listener);
    }
    final ports = byPort.keys.toList()..sort();
    var added = 0;
    for (final port in ports) {
      if (added >= 80) break;
      final items = byPort[port]!;
      final isPublic = items.any((listener) => listener.isPublic);
      final sensitive = isPublic && _sensitivePorts.contains(port);
      if (covered(port) && !sensitive) continue;
      final processes =
          <String>{
            for (final listener in items)
              if (listener.process.isNotEmpty) listener.process,
          }.toList()..sort();
      final binds =
          <String>{
            for (final listener in items) listener.bind,
          }.toList()..sort();
      final id = 'port:$port';
      addNode(
        TopologyNode(
          id: id,
          label: ':$port',
          subtitle: processes.isEmpty
              ? 'socket listen'
              : processes.join(', '),
          layer: TopologyLayer.site,
          kind: TopologyNodeKind.upstream,
          status: sensitive ? 'exposed' : 'active',
          facts: {
            'Bind': binds.take(4).join(', '),
            'Proses': processes.isEmpty ? 'tidak terbaca' : processes.join(', '),
            'Akses': isPublic ? 'Publik' : 'Loopback',
          },
          actions: const [
            TopologyAction.openServices,
            TopologyAction.openWebApps,
          ],
        ),
      );
      added++;

      var rooted = false;
      for (final process in processes) {
        if (!_isWebServerProcess(process)) continue;
        var proxy = proxyFor(process);
        if (proxy == null) {
          final proxyId = 'proxy:${process.toLowerCase()}';
          addNode(
            TopologyNode(
              id: proxyId,
              label: _prettyProcess(process),
              subtitle: 'web server',
              layer: TopologyLayer.proxy,
              kind: TopologyNodeKind.nginx,
              status: 'active',
              facts: {'Proses': process},
              actions: const [TopologyAction.openServices],
            ),
          );
          proxy = nodes.firstWhere((node) => node.id == proxyId);
        }
        addEdge(proxy.id, id, 'listen');
        rooted = true;
      }
      if (!rooted) {
        addEdge(
          isPublic ? 'internet' : hostId,
          id,
          isPublic ? 'port' : 'loopback',
        );
      }

      final containerId = containerByPort[port];
      if (containerId != null) addEdge(id, containerId, 'port $port');
      for (final process in processes) {
        if (!_dbRe.hasMatch(process)) continue;
        final db = dbFor(process, port);
        addEdge(id, db.id, 'database');
        break;
      }
    }

    return TopologyGraph(
      nodes: List.unmodifiable(nodes),
      edges: List.unmodifiable(edges),
      generatedAt: now,
      serverKey: serverKey,
      serverLabel: serverLabel,
      viewMode: TopologyViewMode.all,
      warnings: warnings,
    );
  }

  /// Port yang biasanya tidak boleh terbuka ke internet.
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

  static bool _isWebServerProcess(String process) {
    final name = process.toLowerCase();
    return const {
      'nginx',
      'apache',
      'apache2',
      'httpd',
      'caddy',
      'traefik',
      'openresty',
      'litespeed',
      'lshttpd',
    }.any(name.contains);
  }

  static String _prettyProcess(String value) {
    final name = value
        .replaceAll(RegExp(r'\.service$'), '')
        .split('@')
        .first
        .replaceAll(RegExp(r'[_-]'), ' ');
    if (name.isEmpty) return value;
    return name
        .split(' ')
        .map((part) => part.isEmpty ? part : _capitalize(part))
        .join(' ');
  }

  static String _capitalize(String value) =>
      value[0].toUpperCase() + value.substring(1);

  static String? _hostOf(String url) {
    if (url.trim().isEmpty) return null;
    final uri = Uri.tryParse(url.contains('://') ? url : 'https://$url');
    final host = uri?.host.trim().toLowerCase();
    if (host == null || host.isEmpty) return null;
    if (!host.contains('.')) return null;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  static int? _portOfWorkload(String target) {
    final cleaned = target.replaceFirst(RegExp(r'^https?://'), '');
    final hostPort = cleaned.split('/').first;
    final colon = hostPort.lastIndexOf(':');
    if (colon < 0) return null;
    final port = int.tryParse(hostPort.substring(colon + 1));
    if (port == null || port <= 0) return null;
    return port;
  }

  static int? _portOf(List<int> ports) {
    if (ports.isEmpty) return null;
    for (final port in ports) {
      if (port > 0) return port;
    }
    return null;
  }

  static Set<int> _publishedPorts(String raw) {
    final ports = <int>{};
    for (final match in RegExp(
      r'(?:^|[,\s])(?:[\d.]+|\[[^\]]*\]|::)?:(\d+)->',
    ).allMatches(raw)) {
      final port = int.tryParse(match.group(1)!);
      if (port != null) ports.add(port);
    }
    return ports;
  }

  static String _kindLabel(String kind) => switch (kind) {
    'proxy' => 'Reverse proxy',
    'php' => 'PHP',
    _ => 'Situs statis',
  };

  static String _sourceLabel(String source) {
    if (source.trim().isEmpty) return 'Manual';
    return switch (source) {
      'nginx' => 'Nginx',
      'apache' => 'Apache',
      'litespeed' => 'LiteSpeed',
      'cloudflared' => 'Cloudflare Tunnel',
      'caddy' => 'Caddy',
      'certbot' => 'Certbot',
      'port' => 'Port lokal',
      _ => source[0].toUpperCase() + source.substring(1),
    };
  }

  static String _dbServiceName(String key) {
    for (final name in const [
      'postgres',
      'postgresql',
      'mariadb',
      'mysql',
      'mongodb',
      'mongo',
      'redis',
      'memcached',
    ]) {
      if (key.contains(name)) return name == 'postgresql' ? 'postgres' : name;
    }
    return key;
  }
}
