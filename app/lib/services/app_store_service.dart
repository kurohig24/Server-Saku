import 'ssh_service.dart';

enum StoreCategory { server, tools }

/// Aplikasi yang bisa dipasang cepat ke VPS lewat package manager.
class StoreApp {
  final String id;
  final String name;
  final String description;
  final StoreCategory category;
  final String iconKey;
  final String checkCommand;
  final String? aptPackage;
  final String? dnfPackage;
  final String? customInstall;

  const StoreApp({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.iconKey,
    required this.checkCommand,
    this.aptPackage,
    this.dnfPackage,
    this.customInstall,
  });

  String packageFor(String manager) {
    if (customInstall != null) return 'wp-cli.phar';
    return manager == 'apt' ? (aptPackage ?? '-') : (dnfPackage ?? '-');
  }
}

class AppStoreService {
  final SshService ssh;
  AppStoreService(this.ssh);

  static const catalog = <StoreApp>[
    StoreApp(
      id: 'nginx',
      name: 'Nginx',
      description: 'Web server & reverse proxy ringan.',
      category: StoreCategory.server,
      iconKey: 'globe',
      checkCommand: 'command -v nginx',
      aptPackage: 'nginx',
      dnfPackage: 'nginx',
    ),
    StoreApp(
      id: 'apache',
      name: 'Apache HTTP Server',
      description: 'Web server klasik dengan modul lengkap.',
      category: StoreCategory.server,
      iconKey: 'globe',
      checkCommand: 'command -v apache2 || command -v httpd',
      aptPackage: 'apache2',
      dnfPackage: 'httpd',
    ),
    StoreApp(
      id: 'mariadb',
      name: 'MariaDB',
      description: 'Database MySQL-compatible untuk aplikasi web.',
      category: StoreCategory.server,
      iconKey: 'database',
      checkCommand: 'command -v mariadbd || command -v mysqld',
      aptPackage: 'mariadb-server',
      dnfPackage: 'mariadb-server',
    ),
    StoreApp(
      id: 'postgres',
      name: 'PostgreSQL',
      description: 'Database relasional lanjutan (ACID).',
      category: StoreCategory.server,
      iconKey: 'database',
      checkCommand: 'command -v psql',
      aptPackage: 'postgresql',
      dnfPackage: 'postgresql-server',
    ),
    StoreApp(
      id: 'redis',
      name: 'Redis',
      description: 'Cache & message broker in-memory.',
      category: StoreCategory.server,
      iconKey: 'code',
      checkCommand: 'command -v redis-server',
      aptPackage: 'redis-server',
      dnfPackage: 'redis',
    ),
    StoreApp(
      id: 'node',
      name: 'Node.js',
      description: 'Runtime JavaScript (versi repo distro) + npm.',
      category: StoreCategory.server,
      iconKey: 'code',
      checkCommand: 'command -v node',
      aptPackage: 'nodejs npm',
      dnfPackage: 'nodejs npm',
    ),
    StoreApp(
      id: 'php',
      name: 'PHP',
      description: 'PHP CLI + FPM untuk WordPress/Laravel.',
      category: StoreCategory.server,
      iconKey: 'code',
      checkCommand: 'command -v php',
      aptPackage: 'php php-fpm',
      dnfPackage: 'php php-fpm',
    ),
    StoreApp(
      id: 'certbot',
      name: 'Certbot',
      description: "Sertifikat SSL gratis dari Let's Encrypt.",
      category: StoreCategory.server,
      iconKey: 'shield',
      checkCommand: 'command -v certbot',
      aptPackage: 'certbot python3-certbot-nginx',
      dnfPackage: 'certbot python3-certbot-nginx',
    ),
    StoreApp(
      id: 'docker',
      name: 'Docker',
      description: 'Container engine (paket distro).',
      category: StoreCategory.tools,
      iconKey: 'cloud',
      checkCommand: 'command -v docker',
      aptPackage: 'docker.io',
      dnfPackage: 'docker',
    ),
    StoreApp(
      id: 'wpcli',
      name: 'WP-CLI',
      description: 'Kelola WordPress dari terminal (wp).',
      category: StoreCategory.tools,
      iconKey: 'sparkles',
      checkCommand: 'command -v wp',
      customInstall:
          '(curl -fsSL https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar -o /tmp/wp-cli.phar '
          '|| wget -qO /tmp/wp-cli.phar https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar) '
          '&& install -m 0755 /tmp/wp-cli.phar /usr/local/bin/wp && /usr/local/bin/wp --allow-root --version',
    ),
    StoreApp(
      id: 'git',
      name: 'Git',
      description: 'Version control & deploy dari repository.',
      category: StoreCategory.tools,
      iconKey: 'code',
      checkCommand: 'command -v git',
      aptPackage: 'git',
      dnfPackage: 'git',
    ),
    StoreApp(
      id: 'htop',
      name: 'htop',
      description: 'Monitor proses interaktif di terminal.',
      category: StoreCategory.tools,
      iconKey: 'chart',
      checkCommand: 'command -v htop',
      aptPackage: 'htop',
      dnfPackage: 'htop',
    ),
    StoreApp(
      id: 'ufw',
      name: 'UFW',
      description: 'Firewall sederhana untuk Ubuntu/Debian.',
      category: StoreCategory.tools,
      iconKey: 'shield',
      checkCommand: 'command -v ufw',
      aptPackage: 'ufw',
      dnfPackage: 'ufw',
    ),
    StoreApp(
      id: 'fail2ban',
      name: 'Fail2ban',
      description: 'Blokir IP yang gagal login berulang.',
      category: StoreCategory.tools,
      iconKey: 'shield',
      checkCommand: 'command -v fail2ban-client',
      aptPackage: 'fail2ban',
      dnfPackage: 'fail2ban',
    ),
    StoreApp(
      id: 'ffmpeg',
      name: 'FFmpeg',
      description: 'Konversi audio/video di server.',
      category: StoreCategory.tools,
      iconKey: 'code',
      checkCommand: 'command -v ffmpeg',
      aptPackage: 'ffmpeg',
      dnfPackage: 'ffmpeg',
    ),
  ];

  static StoreApp? byId(String id) {
    for (final app in catalog) {
      if (app.id == id) return app;
    }
    return null;
  }

  /// Status terpasang semua aplikasi dalam satu perintah SSH.
  Future<Map<String, bool>> statuses() async {
    final checks = catalog
        .map((app) =>
            '(${app.checkCommand}) >/dev/null 2>&1 && echo "${app.id}:1" '
            '|| echo "${app.id}:0"')
        .join('; ');
    final out = await ssh.run('$checks; true');
    final result = <String, bool>{};
    for (final raw in out.split('\n')) {
      final line = raw.trim();
      final colon = line.lastIndexOf(':');
      if (colon <= 0) continue;
      result[line.substring(0, colon)] = line.substring(colon + 1) == '1';
    }
    return result;
  }

  Future<String> packageManager() async {
    final out = await ssh.run(
      'command -v apt-get >/dev/null 2>&1 && echo apt || '
      '(command -v dnf >/dev/null 2>&1 && echo dnf || '
      '(command -v yum >/dev/null 2>&1 && echo dnf || echo none))',
    );
    final value = out.trim();
    return value.isEmpty ? 'none' : value;
  }

  /// ID aplikasi yang punya versi lebih baru di repo distro.
  Future<Set<String>> updatable() async {
    final manager = await packageManager();
    if (manager == 'none') return {};
    final String out;
    if (manager == 'apt') {
      out = await ssh.runLong(
        "apt list --upgradable 2>/dev/null | cut -d/ -f1 || true",
        timeout: const Duration(seconds: 90),
      );
    } else {
      out = await ssh.runLong(
        "dnf -q check-update 2>/dev/null | awk '/^[A-Za-z0-9]/ {print \$1}' || true",
        timeout: const Duration(seconds: 90),
      );
    }
    final names = out
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty && !line.contains(' '))
        .toSet();
    final ids = <String>{};
    for (final app in catalog) {
      final packages = _packages(app, manager);
      if (packages.any(names.contains)) ids.add(app.id);
    }
    return ids;
  }

  Future<String> install(
    StoreApp app, {
    void Function(String log)? onLog,
  }) async {
    final manager = await packageManager();
    if (manager == 'none') {
      throw StateError('Package manager (apt/dnf/yum) tidak ditemukan.');
    }
    final base = _installCommand(app, manager);
    final script = manager == 'apt'
        ? '($base) || { apt-get update -qq && ($base); }'
        : '($base)';
    final result = await _runLogged(
      script,
      onLog: onLog,
      timeout: const Duration(minutes: 15),
    );
    if (result.exitCode != 0) {
      throw StateError(_tail(result.output));
    }
    await _verifyInstalled(app, result.output);
    return _tail(result.output);
  }

  /// Perbarui paket ke versi terbaru repo distro.
  Future<String> update(
    StoreApp app, {
    void Function(String log)? onLog,
  }) async {
    final manager = await packageManager();
    if (manager == 'none') {
      throw StateError('Package manager (apt/dnf/yum) tidak ditemukan.');
    }
    if (app.customInstall != null) {
      throw StateError('${app.name} tidak punya paket yang bisa di-update.');
    }
    final packages = _packages(app, manager);
    if (packages.isEmpty) {
      throw StateError('Paket untuk ${app.name} belum tersedia di katalog.');
    }
    final script = manager == 'apt'
        ? '(DEBIAN_FRONTEND=noninteractive apt-get install --only-upgrade -y '
            '${packages.join(' ')}) || { apt-get update -qq && '
            '(DEBIAN_FRONTEND=noninteractive apt-get install --only-upgrade -y '
            '${packages.join(' ')}); }'
        : 'dnf -y upgrade ${packages.join(' ')}';
    final result = await _runLogged(
      script,
      onLog: onLog,
      timeout: const Duration(minutes: 15),
    );
    if (result.exitCode != 0) {
      throw StateError(_tail(result.output));
    }
    await _verifyInstalled(app, result.output);
    return _tail(result.output);
  }

  /// Copot paket dari server.
  Future<String> uninstall(
    StoreApp app, {
    void Function(String log)? onLog,
  }) async {
    final manager = await packageManager();
    final script = app.customInstall != null
        ? 'rm -f /usr/local/bin/wp'
        : manager == 'apt'
            ? 'DEBIAN_FRONTEND=noninteractive apt-get remove -y '
                '${_packages(app, manager).join(' ')}'
            : manager == 'dnf'
                ? 'dnf -y remove ${_packages(app, manager).join(' ')}'
                : '';
    if (script.isEmpty) {
      throw StateError('Package manager (apt/dnf/yum) tidak ditemukan.');
    }
    final result = await _runLogged(
      script,
      onLog: onLog,
      timeout: const Duration(minutes: 10),
    );
    if (result.exitCode != 0) {
      throw StateError(_tail(result.output));
    }
    final verify = await ssh.run(
      '(${app.checkCommand}) >/dev/null 2>&1 && echo 1 || echo 0',
    );
    if (verify.trim() == '1') {
      throw StateError('${app.name} masih terdeteksi setelah dicopot.');
    }
    final clean = result.output.replaceAll('__SAKU_OK__', '').trim();
    return _tail(clean);
  }

  Future<void> _verifyInstalled(StoreApp app, String output) async {
    final verify = await ssh.run(
      '(${app.checkCommand}) >/dev/null 2>&1 && echo 1 || echo 0',
    );
    if (verify.trim() != '1') {
      throw StateError(_tail(output));
    }
  }

  List<String> _packages(StoreApp app, String manager) {
    if (app.customInstall != null) return const ['wp-cli.phar'];
    final raw = manager == 'apt' ? app.aptPackage : app.dnfPackage;
    if (raw == null || raw.trim().isEmpty) return const [];
    return raw
        .split(RegExp(r'\s+'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
  }

  /// Jalankan skrip di server sambil mem-polling log ke UI.
  Future<({String output, int exitCode})> _runLogged(
    String script, {
    void Function(String log)? onLog,
    Duration timeout = const Duration(minutes: 12),
  }) async {
    final id = DateTime.now().microsecondsSinceEpoch;
    final log = '/tmp/saku-store-$id.log';
    final done = '/tmp/saku-store-$id.done';
    final wrapped = '$script; echo \$? > $done';
    final started = await ssh.runSudo(
      'rm -f $log $done; nohup bash -c ${SshService.quote(wrapped)} '
      '> $log 2>&1 & echo __SAKU_STARTED__',
    );
    if (!started.contains('__SAKU_STARTED__')) {
      throw StateError(_tail(started));
    }

    final deadline = DateTime.now().add(timeout);
    var output = '';
    while (true) {
      await Future<void>.delayed(const Duration(seconds: 1));
      final snapshot = await ssh.run(
        'tail -c 12000 $log 2>/dev/null; '
        'echo __SAKU_SEP__; cat $done 2>/dev/null',
      );
      final parts = snapshot.split('__SAKU_SEP__');
      output = parts.first;
      onLog?.call(_cleanLog(output));
      final code = parts.length > 1 ? parts[1].trim() : '';
      if (code.isNotEmpty) {
        final exitCode = int.tryParse(code) ?? 1;
        await ssh
            .runSudo('rm -f $log $done')
            .catchError((_) => '');
        return (output: output, exitCode: exitCode);
      }
      if (DateTime.now().isAfter(deadline)) {
        await ssh.runSudo('rm -f $log $done').catchError((_) => '');
        throw StateError(
          'Waktu habis. Log terakhir:\n${_tail(_cleanLog(output))}',
        );
      }
    }
  }

  /// Buang karakter progress bar dan batasi ke 140 baris terakhir.
  static String _cleanLog(String raw) {
    final lines = raw
        .split('\n')
        .map((line) => line.replaceAll('\r', '').trimRight())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.length <= 140) return lines.join('\n');
    return lines.sublist(lines.length - 140).join('\n');
  }

  static String _installCommand(StoreApp app, String manager) {
    if (app.customInstall != null) return app.customInstall!;
    final packages = manager == 'apt' ? app.aptPackage : app.dnfPackage;
    if (packages == null || packages.isEmpty) {
      throw StateError('Paket untuk ${app.name} belum tersedia di katalog.');
    }
    return manager == 'apt'
        ? 'DEBIAN_FRONTEND=noninteractive apt-get install -y $packages'
        : 'dnf -y install $packages';
  }

  static String _tail(String output) {
    final lines = output
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) return 'Tidak ada output.';
    return lines.length <= 8
        ? lines.join('\n')
        : lines.sublist(lines.length - 8).join('\n');
  }
}
