import 'package:flutter/material.dart';

import '../core/l10n.dart';

enum DeployCategory { website, tools, monitoring, automation, devops }

class DeploySecrets {
  final String dbPassword;
  final String dbRootPassword;
  final String adminPassword;

  const DeploySecrets({
    required this.dbPassword,
    required this.dbRootPassword,
    required this.adminPassword,
  });
}

/// Template aplikasi siap pasang lewat Docker Compose.
class DeployApp {
  final String id;
  final String name;
  final DeployCategory category;
  final IconData icon;
  final String descriptionId;
  final String descriptionEn;
  final int defaultPort;
  final String composeTemplate;
  final String? credentialsId;
  final String? credentialsEn;

  const DeployApp({
    required this.id,
    required this.name,
    required this.category,
    required this.icon,
    required this.descriptionId,
    required this.descriptionEn,
    required this.defaultPort,
    required this.composeTemplate,
    this.credentialsId,
    this.credentialsEn,
  });

  String get categoryKey => switch (category) {
    DeployCategory.website => 'deploy.cat.website',
    DeployCategory.tools => 'deploy.cat.tools',
    DeployCategory.monitoring => 'deploy.cat.monitoring',
    DeployCategory.automation => 'deploy.cat.automation',
    DeployCategory.devops => 'deploy.cat.devops',
  };

  String get description {
    final english = L10n.current == AppLanguage.en;
    return english ? descriptionEn : descriptionId;
  }

  String? get credentials {
    final english = L10n.current == AppLanguage.en;
    return english ? credentialsEn : credentialsId;
  }

  bool get usesDbPassword => composeTemplate.contains('__DB_PASSWORD__');
  bool get usesAdminPassword => composeTemplate.contains('__ADMIN_PASSWORD__');

  String renderCompose({
    required int port,
    String domain = '',
    required DeploySecrets secrets,
  }) {
    final host = domain.trim().isEmpty ? 'localhost:$port' : domain.trim();
    return composeTemplate
        .replaceAll('__PORT__', '$port')
        .replaceAll('__DOMAIN__', host)
        .replaceAll('__DB_PASSWORD__', secrets.dbPassword)
        .replaceAll('__DB_ROOT_PASSWORD__', secrets.dbRootPassword)
        .replaceAll('__ADMIN_PASSWORD__', secrets.adminPassword);
  }
}

const _n8nCompose = r'''
services:
  n8n:
    image: docker.n8n.io/n8nio/n8n:latest
    container_name: saku-n8n
    restart: unless-stopped
    ports:
      - "__PORT__:5678"
    environment:
      - N8N_HOST=__DOMAIN__
      - N8N_PROTOCOL=http
      - WEBHOOK_URL=http://__DOMAIN__/
      - GENERIC_TIMEZONE=Asia/Jakarta
      - N8N_SECURE_COOKIE=false
    volumes:
      - ./data:/home/node/.n8n
''';

const _uptimeKumaCompose = r'''
services:
  uptime-kuma:
    image: louislam/uptime-kuma:1
    container_name: saku-uptime-kuma
    restart: unless-stopped
    ports:
      - "__PORT__:3001"
    environment:
      - TZ=Asia/Jakarta
    volumes:
      - ./data:/app/data
''';

const _giteaCompose = r'''
services:
  gitea:
    image: gitea/gitea:1
    container_name: saku-gitea
    restart: unless-stopped
    environment:
      - USER_UID=1000
      - USER_GID=1000
      - GITEA__server__ROOT_URL=http://__DOMAIN__/
      - GITEA__server__DOMAIN=__DOMAIN__
      - GITEA__database__DB_TYPE=sqlite3
      - GITEA__security__INSTALL_LOCK=false
    ports:
      - "__PORT__:3000"
    volumes:
      - ./data:/data
      - /etc/timezone:/etc/timezone:ro
      - /etc/localtime:/etc/localtime:ro
''';

const _wordpressCompose = r'''
services:
  db:
    image: mariadb:11
    container_name: saku-wordpress-db
    restart: unless-stopped
    environment:
      - MYSQL_DATABASE=wordpress
      - MYSQL_USER=wordpress
      - MYSQL_PASSWORD=__DB_PASSWORD__
      - MYSQL_ROOT_PASSWORD=__DB_ROOT_PASSWORD__
    volumes:
      - ./data/db:/var/lib/mysql
  wordpress:
    image: wordpress:6-php8.3-apache
    container_name: saku-wordpress
    restart: unless-stopped
    depends_on:
      - db
    ports:
      - "__PORT__:80"
    environment:
      - WORDPRESS_DB_HOST=db
      - WORDPRESS_DB_USER=wordpress
      - WORDPRESS_DB_PASSWORD=__DB_PASSWORD__
      - WORDPRESS_DB_NAME=wordpress
    volumes:
      - ./data/html:/var/www/html
''';

const _nextcloudCompose = r'''
services:
  db:
    image: mariadb:11
    container_name: saku-nextcloud-db
    restart: unless-stopped
    environment:
      - MYSQL_DATABASE=nextcloud
      - MYSQL_USER=nextcloud
      - MYSQL_PASSWORD=__DB_PASSWORD__
      - MYSQL_ROOT_PASSWORD=__DB_ROOT_PASSWORD__
    volumes:
      - ./data/db:/var/lib/mysql
  nextcloud:
    image: nextcloud:30-apache
    container_name: saku-nextcloud
    restart: unless-stopped
    depends_on:
      - db
    ports:
      - "__PORT__:80"
    environment:
      - MYSQL_HOST=db
      - MYSQL_DATABASE=nextcloud
      - MYSQL_USER=nextcloud
      - MYSQL_PASSWORD=__DB_PASSWORD__
      - NEXTCLOUD_ADMIN_USER=admin
      - NEXTCLOUD_ADMIN_PASSWORD=__ADMIN_PASSWORD__
      - NEXTCLOUD_TRUSTED_DOMAINS=__DOMAIN__
      - TRUSTED_PROXIES=172.16.0.0/12
      - OVERWRITEPROTOCOL=http
    volumes:
      - ./data/html:/var/www/html
''';

const _portainerCompose = r'''
services:
  portainer:
    image: portainer/portainer-ce:lts
    container_name: saku-portainer
    restart: unless-stopped
    ports:
      - "__PORT__:9000"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
      - ./data:/data
''';

const _grafanaCompose = r'''
services:
  grafana:
    image: grafana/grafana-oss:11
    container_name: saku-grafana
    restart: unless-stopped
    ports:
      - "__PORT__:3000"
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=__ADMIN_PASSWORD__
      - GF_USERS_ALLOW_SIGN_UP=false
    volumes:
      - ./data:/var/lib/grafana
''';

const _nodeRedCompose = r'''
services:
  node-red:
    image: nodered/node-red:latest
    container_name: saku-node-red
    restart: unless-stopped
    ports:
      - "__PORT__:1880"
    environment:
      - TZ=Asia/Jakarta
    volumes:
      - ./data:/data
''';

const _vaultwardenCompose = r'''
services:
  vaultwarden:
    image: vaultwarden/server:latest
    container_name: saku-vaultwarden
    restart: unless-stopped
    ports:
      - "__PORT__:80"
    environment:
      - SIGNUPS_ALLOWED=true
      - DOMAIN=http://__DOMAIN__
      - ADMIN_TOKEN=__ADMIN_PASSWORD__
    volumes:
      - ./data:/data
''';

const _ghostCompose = r'''
services:
  ghost:
    image: ghost:5-alpine
    container_name: saku-ghost
    restart: unless-stopped
    ports:
      - "__PORT__:2368"
    environment:
      - url=http://__DOMAIN__
      - NODE_ENV=production
      - database__client=sqlite3
      - database__connection__filename=/var/lib/ghost/content/data/ghost.db
    volumes:
      - ./data:/var/lib/ghost/content
''';

const _metabaseCompose = r'''
services:
  db:
    image: postgres:16-alpine
    container_name: saku-metabase-db
    restart: unless-stopped
    environment:
      - POSTGRES_DB=metabase
      - POSTGRES_USER=metabase
      - POSTGRES_PASSWORD=__DB_PASSWORD__
    volumes:
      - ./data/pg:/var/lib/postgresql/data
  metabase:
    image: metabase/metabase:latest
    container_name: saku-metabase
    restart: unless-stopped
    depends_on:
      - db
    ports:
      - "__PORT__:3000"
    environment:
      - MB_DB_TYPE=postgres
      - MB_DB_DBNAME=metabase
      - MB_DB_PORT=5432
      - MB_DB_USER=metabase
      - MB_DB_PASS=__DB_PASSWORD__
      - MB_DB_HOST=db
''';

const _codeServerCompose = r'''
services:
  code-server:
    image: lscr.io/linuxserver/code-server:latest
    container_name: saku-code-server
    restart: unless-stopped
    environment:
      - PUID=1000
      - PGID=1000
      - TZ=Asia/Jakarta
      - PASSWORD=__ADMIN_PASSWORD__
      - SUDO_PASSWORD=__ADMIN_PASSWORD__
    ports:
      - "__PORT__:8443"
    volumes:
      - ./data:/config
''';

const deployCatalog = <DeployApp>[
  DeployApp(
    id: 'n8n',
    name: 'n8n',
    category: DeployCategory.automation,
    icon: Icons.account_tree_rounded,
    descriptionId: 'Otomasi workflow dan integrasi API tanpa kode.',
    descriptionEn: 'Low-code workflow automation and API integrations.',
    defaultPort: 5678,
    composeTemplate: _n8nCompose,
    credentialsId: 'Buat akun pemilik saat pertama kali membuka halaman n8n.',
    credentialsEn: 'Create the owner account on your first visit to n8n.',
  ),
  DeployApp(
    id: 'uptime-kuma',
    name: 'Uptime Kuma',
    category: DeployCategory.monitoring,
    icon: Icons.monitor_heart_rounded,
    descriptionId: 'Monitor uptime situs, port, dan layanan dengan notifikasi.',
    descriptionEn: 'Monitor website, port, and service uptime with alerts.',
    defaultPort: 3001,
    composeTemplate: _uptimeKumaCompose,
    credentialsId: 'Buat akun admin pada tampilan pertama Uptime Kuma.',
    credentialsEn: 'Create the admin account on first setup in Uptime Kuma.',
  ),
  DeployApp(
    id: 'gitea',
    name: 'Gitea',
    category: DeployCategory.devops,
    icon: Icons.fork_right_rounded,
    descriptionId: 'Git server pribadi ringan dengan web UI dan issues.',
    descriptionEn: 'Lightweight self-hosted Git server with web UI and issues.',
    defaultPort: 3000,
    composeTemplate: _giteaCompose,
    credentialsId: 'Selesaikan instalasi awal di halaman web Gitea.',
    credentialsEn: 'Finish the initial installation in the Gitea web UI.',
  ),
  DeployApp(
    id: 'wordpress',
    name: 'WordPress',
    category: DeployCategory.website,
    icon: Icons.wordpress_rounded,
    descriptionId: 'CMS blog dan situs bisnis dengan database MariaDB.',
    descriptionEn: 'Blog and business CMS with a MariaDB database.',
    defaultPort: 8080,
    composeTemplate: _wordpressCompose,
    credentialsId: 'Ikuti wizard WordPress saat pertama kali dibuka.',
    credentialsEn: 'Follow the WordPress setup wizard on first open.',
  ),
  DeployApp(
    id: 'nextcloud',
    name: 'Nextcloud',
    category: DeployCategory.tools,
    icon: Icons.cloud_queue_rounded,
    descriptionId:
        'Penyimpanan awan pribadi, kalender, dan kolaborasi dokumen.',
    descriptionEn:
        'Private cloud storage, calendar, and document collaboration.',
    defaultPort: 8081,
    composeTemplate: _nextcloudCompose,
    credentialsId: 'Login admin dengan sandi yang tertulis di hasil deploy.',
    credentialsEn:
        'Log in as admin with the password shown in the deploy result.',
  ),
  DeployApp(
    id: 'portainer',
    name: 'Portainer CE',
    category: DeployCategory.devops,
    icon: Icons.dashboard_customize_rounded,
    descriptionId: 'Panel manajemen Docker, container, image, dan volume.',
    descriptionEn: 'Docker management UI for containers, images, and volumes.',
    defaultPort: 9000,
    composeTemplate: _portainerCompose,
    credentialsId: 'Buat akun admin saat pertama kali membuka Portainer.',
    credentialsEn: 'Create the admin account on your first visit to Portainer.',
  ),
  DeployApp(
    id: 'grafana',
    name: 'Grafana',
    category: DeployCategory.monitoring,
    icon: Icons.insights_rounded,
    descriptionId: 'Dashboard metrik dan grafik monitoring yang fleksibel.',
    descriptionEn: 'Flexible monitoring dashboards and metric charts.',
    defaultPort: 3002,
    composeTemplate: _grafanaCompose,
    credentialsId: 'Login admin dengan sandi yang tertulis di hasil deploy.',
    credentialsEn:
        'Log in as admin with the password shown in the deploy result.',
  ),
  DeployApp(
    id: 'node-red',
    name: 'Node-RED',
    category: DeployCategory.automation,
    icon: Icons.hub_rounded,
    descriptionId: 'Pemrograman alur berbasis node untuk IoT dan otomasi.',
    descriptionEn: 'Flow-based visual programming for IoT and automation.',
    defaultPort: 1880,
    composeTemplate: _nodeRedCompose,
  ),
  DeployApp(
    id: 'vaultwarden',
    name: 'Vaultwarden',
    category: DeployCategory.tools,
    icon: Icons.key_rounded,
    descriptionId: 'Server kata sandi kompatibel Bitwarden yang ringan.',
    descriptionEn: 'Lightweight Bitwarden-compatible password server.',
    defaultPort: 8082,
    composeTemplate: _vaultwardenCompose,
    credentialsId:
        'Daftar akun di halaman utama; token admin ada di hasil deploy.',
    credentialsEn:
        'Register on the main page; admin token is in the deploy result.',
  ),
  DeployApp(
    id: 'ghost',
    name: 'Ghost',
    category: DeployCategory.website,
    icon: Icons.edit_note_rounded,
    descriptionId: 'Platform publikasi dan newsletter modern dengan SQLite.',
    descriptionEn: 'Modern publishing and newsletter platform using SQLite.',
    defaultPort: 2368,
    composeTemplate: _ghostCompose,
    credentialsId: 'Ikuti wizard Ghost saat pertama kali dibuka.',
    credentialsEn: 'Follow the Ghost setup wizard on first open.',
  ),
  DeployApp(
    id: 'metabase',
    name: 'Metabase',
    category: DeployCategory.monitoring,
    icon: Icons.bar_chart_rounded,
    descriptionId:
        'Business intelligence dan dashboard data dengan PostgreSQL.',
    descriptionEn: 'Business intelligence and data dashboards with PostgreSQL.',
    defaultPort: 3003,
    composeTemplate: _metabaseCompose,
    credentialsId: 'Ikuti wizard Metabase saat pertama kali dibuka.',
    credentialsEn: 'Follow the Metabase setup wizard on first open.',
  ),
  DeployApp(
    id: 'code-server',
    name: 'code-server',
    category: DeployCategory.devops,
    icon: Icons.code_rounded,
    descriptionId: 'VS Code di browser untuk mengedit proyek di VPS.',
    descriptionEn: 'VS Code in the browser for editing projects on the VPS.',
    defaultPort: 8443,
    composeTemplate: _codeServerCompose,
    credentialsId: 'Masuk dengan sandi yang tertulis di hasil deploy.',
    credentialsEn: 'Sign in with the password shown in the deploy result.',
  ),
];

DeployApp? deployAppById(String id) {
  for (final app in deployCatalog) {
    if (app.id == id) return app;
  }
  return null;
}

class DeployedAppInfo {
  final String id;
  final int running;
  final int total;

  const DeployedAppInfo({required this.id, this.running = 0, this.total = 0});

  DeployApp? get app => deployAppById(id);
  bool get runningNow => running > 0;
  bool get hasContainers => total > 0;
}

class DeployEnvironment {
  final bool dockerAvailable;
  final bool composeAvailable;
  final String? dockerVersion;
  final String? composeVersion;
  final String? error;
  final Set<int> usedPorts;
  final List<DeployedAppInfo> installed;

  const DeployEnvironment({
    required this.dockerAvailable,
    required this.composeAvailable,
    this.dockerVersion,
    this.composeVersion,
    this.error,
    this.usedPorts = const {},
    this.installed = const [],
  });

  int suggestPort(int preferred) {
    for (var offset = 0; offset < 100; offset++) {
      final candidate = preferred + offset;
      if (candidate > 65535) break;
      if (!usedPorts.contains(candidate)) return candidate;
    }
    return preferred;
  }
}

class DeployOutcome {
  final DeployApp app;
  final int port;
  final String domain;
  final DeploySecrets secrets;
  final String composePath;
  final String dataDir;
  final String composeLog;
  final bool proxyInstalled;
  final bool sslInstalled;
  final String? proxyError;
  final String? sslError;

  const DeployOutcome({
    required this.app,
    required this.port,
    required this.domain,
    required this.secrets,
    required this.composePath,
    required this.dataDir,
    this.composeLog = '',
    this.proxyInstalled = false,
    this.sslInstalled = false,
    this.proxyError,
    this.sslError,
  });
}
