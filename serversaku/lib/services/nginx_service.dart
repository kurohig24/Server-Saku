import 'dart:convert';

import 'ssh_service.dart';

/// Satu vhost Nginx yang terdeteksi dari server.
class NginxSite {
  final String name;
  final String path;
  final bool enabled;
  final List<String> domains;
  final List<int> ports;
  final String? proxyTarget;
  final String? root;
  final String? fastcgi;
  final bool managed;

  const NginxSite({
    required this.name,
    required this.path,
    required this.enabled,
    this.domains = const [],
    this.ports = const [],
    this.proxyTarget,
    this.root,
    this.fastcgi,
    this.managed = true,
  });

  bool get isProxy => proxyTarget != null;
  bool get isPhp => !isProxy && fastcgi != null;

  String get displayName => domains.isNotEmpty ? domains.first : name;

  String get kind => isProxy ? 'proxy' : (isPhp ? 'php' : 'static');
}

/// Hasil `tail` log akses dan error Nginx untuk satu situs.
class NginxSiteLogs {
  final String access;
  final String error;

  const NginxSiteLogs({required this.access, required this.error});
}

/// Kelola vhost Nginx: baca, aktif/nonaktif, tambah reverse proxy, reload.
/// Hanya menyentuh konfigurasi standar (`sites-available`, `conf.d`).
class NginxService {
  final SshService ssh;
  NginxService(this.ssh);

  static final _domain = RegExp(
    r'^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?'
    r'(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$',
  );

  static final _upstream = RegExp(
    r'^(https?://)?[A-Za-z0-9._-]+(:[0-9]{1,5})?(/[^\s]*)?$',
  );

  static bool isValidDomain(String value) => _domain.hasMatch(value.trim());

  static bool isValidUpstream(String value) {
    final text = value.trim();
    if (!_upstream.hasMatch(text)) return false;
    final match = RegExp(
      r':([0-9]{1,5})',
    ).firstMatch(text.replaceFirst(RegExp(r'^https?://'), ''));
    if (match == null) return true;
    final port = int.tryParse(match.group(1)!) ?? 0;
    return port >= 1 && port <= 65535;
  }

  Future<bool> available() async {
    try {
      final out = await ssh.run(
        'command -v nginx >/dev/null 2>&1 && echo 1 || echo 0',
      );
      return out.trim() == '1';
    } catch (_) {
      return false;
    }
  }

  static const _scanScript = r'''
for f in /etc/nginx/sites-available/*; do
  [ -f "$f" ] || continue
  b=$(basename "$f")
  if [ -e "/etc/nginx/sites-enabled/$b" ]; then e=1; else e=0; fi
  echo "__SAKU_FILE__|$e|$f"
  grep -hE "^[[:space:]]*(server_name|listen|proxy_pass|root|fastcgi_pass)[[:space:]]" "$f" 2>/dev/null | head -40
  echo "__SAKU_END__"
done
for f in /etc/nginx/sites-enabled/*; do
  [ -f "$f" ] || continue
  b=$(basename "$f")
  [ -f "/etc/nginx/sites-available/$b" ] && continue
  echo "__SAKU_FILE__|1|$f"
  grep -hE "^[[:space:]]*(server_name|listen|proxy_pass|root|fastcgi_pass)[[:space:]]" "$f" 2>/dev/null | head -40
  echo "__SAKU_END__"
done
for f in /etc/nginx/conf.d/*.conf /etc/nginx/conf.d/*.conf.disabled /www/server/panel/vhost/nginx/*.conf; do
  [ -f "$f" ] || continue
  case "$f" in
    *.conf.disabled) e=0 ;;
    *) e=1 ;;
  esac
  echo "__SAKU_FILE__|$e|$f"
  grep -hE "^[[:space:]]*(server_name|listen|proxy_pass|root|fastcgi_pass)[[:space:]]" "$f" 2>/dev/null | head -40
  echo "__SAKU_END__"
done
true
''';

  Future<List<NginxSite>> sites() async {
    final out = await ssh.runSudo(
      _scanScript,
      timeout: const Duration(seconds: 60),
    );
    return parseSites(out);
  }

  /// Parser dipisah supaya bisa diuji tanpa SSH.
  static List<NginxSite> parseSites(String output) {
    final sites = <NginxSite>[];
    String? path;
    var enabled = false;
    final domains = <String>{};
    final ports = <int>{};
    String? proxy;
    String? root;
    String? fastcgi;

    void flush() {
      if (path == null) return;
      final file = path!;
      var name = file.split('/').last;
      if (name.endsWith('.conf.disabled')) {
        name = name.substring(0, name.length - '.conf.disabled'.length);
      } else if (name.endsWith('.conf')) {
        name = name.substring(0, name.length - '.conf'.length);
      }
      final managed =
          file.startsWith('/etc/nginx/sites-available/') ||
          file.startsWith('/etc/nginx/sites-enabled/') ||
          file.startsWith('/etc/nginx/conf.d/');
      sites.add(
        NginxSite(
          name: name,
          path: file,
          enabled: enabled,
          domains: domains.toList(),
          ports: ports.toList()..sort(),
          proxyTarget: proxy,
          root: root,
          fastcgi: fastcgi,
          managed: managed,
        ),
      );
      path = null;
      domains.clear();
      ports.clear();
      proxy = null;
      root = null;
      fastcgi = null;
    }

    for (final raw in output.split('\n')) {
      final line = raw.trim();
      if (line.startsWith('__SAKU_FILE__|')) {
        flush();
        final parts = line.split('|');
        if (parts.length >= 3) {
          enabled = parts[1] == '1';
          path = parts.sublist(2).join('|');
        }
        continue;
      }
      if (line == '__SAKU_END__') {
        flush();
        continue;
      }
      if (path == null) continue;
      final body = line.replaceAll(';', '').trim();
      if (body.startsWith('server_name ')) {
        for (final token in body.substring(12).split(RegExp(r'\s+'))) {
          final value = token.trim();
          if (value.isEmpty ||
              value == '_' ||
              value == 'localhost' ||
              value.contains(r'$')) {
            continue;
          }
          domains.add(value);
        }
      } else if (body.startsWith('listen ')) {
        final first = body.substring(7).split(RegExp(r'\s+')).first;
        final match = RegExp(r'(?:^|:|])([0-9]{1,5})$').firstMatch(first);
        if (match != null) {
          final port = int.tryParse(match.group(1)!);
          if (port != null && port > 0 && port <= 65535) ports.add(port);
        } else if (RegExp(r'^[0-9]{1,5}$').hasMatch(first)) {
          ports.add(int.parse(first));
        }
      } else if (body.startsWith('proxy_pass ')) {
        final value = body.substring(11).trim();
        if (value.isNotEmpty && !value.contains(r'$')) {
          proxy ??= value;
        }
      } else if (body.startsWith('root ')) {
        final value = body.substring(5).trim();
        if (value.isNotEmpty && !value.contains(r'$')) {
          root ??= value;
        }
      } else if (body.startsWith('fastcgi_pass ')) {
        final value = body.substring(13).trim();
        if (value.isNotEmpty && !value.contains(r'$')) {
          fastcgi ??= value;
        }
      }
    }
    flush();
    sites.sort((a, b) {
      if (a.enabled != b.enabled) return a.enabled ? -1 : 1;
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    return sites;
  }

  /// `nginx -t && reload`. Melempar error berisi output bila konfigurasi salah.
  Future<String> reload() async {
    final out = await ssh.runSudo(
      'nginx -t 2>&1 && '
      '(systemctl reload nginx 2>&1 || nginx -s reload 2>&1) && echo __SAKU_OK__',
      timeout: const Duration(seconds: 90),
    );
    if (!out.contains('__SAKU_OK__')) {
      throw StateError(out.trim());
    }
    return out.replaceAll('__SAKU_OK__', '').trim();
  }

  Future<void> setEnabled(NginxSite site, bool enabled) async {
    if (!site.managed) {
      throw StateError('Situs panel harus diubah dari panelnya.');
    }
    final path = site.path;
    if (path.startsWith('/etc/nginx/sites-available/')) {
      final name = path.split('/').last;
      final link = '/etc/nginx/sites-enabled/$name';
      await ssh.runSudo(enabled ? 'ln -sfn "$path" "$link"' : 'rm -f "$link"');
    } else if (path.startsWith('/etc/nginx/conf.d/')) {
      final target = path.endsWith('.disabled')
          ? path.substring(0, path.length - '.disabled'.length)
          : path;
      if (enabled) {
        if (path.endsWith('.disabled')) {
          await ssh.runSudo('mv "$path" "$target"');
        }
      } else {
        if (!path.endsWith('.disabled')) {
          await ssh.runSudo('mv "$path" "$path.disabled"');
        }
      }
    } else {
      throw StateError('Lokasi konfigurasi tidak didukung.');
    }
  }

  Future<void> delete(NginxSite site) async {
    if (!site.managed) {
      throw StateError('Situs panel harus dihapus dari panelnya.');
    }
    if (site.path.startsWith('/etc/nginx/sites-available/')) {
      final name = site.path.split('/').last;
      await ssh.runSudo(
        'rm -f "/etc/nginx/sites-enabled/$name" "${site.path}"',
      );
    } else {
      await ssh.runSudo('rm -f "${site.path}"');
    }
  }

  static final _phpSocketPattern = RegExp(
    r'^/(?:run|var/run)/[A-Za-z0-9_./-]+\.sock$',
  );

  static bool isValidPhpSocket(String socket) {
    final value = socket.trim();
    if (!_phpSocketPattern.hasMatch(value)) return false;
    return !value.split('/').contains('..');
  }

  static final _safeDomain = RegExp(r'^[a-z0-9.-]+$');

  static String shellQuote(String value) =>
      "'${value.replaceAll("'", "'\\''")}'";

  static List<String> parsePhpSockets(String output) {
    final sockets = <String>{};
    for (final raw in output.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (!isValidPhpSocket(line)) continue;
      sockets.add(line);
    }
    final sorted = sockets.toList()..sort();
    return sorted;
  }

  static String phpLabel(String socket) {
    final match = RegExp(r'php([0-9]+(?:\.[0-9]+)?)-fpm').firstMatch(socket);
    if (match != null) return 'PHP ${match.group(1)}';
    if (socket.contains('php-fpm')) return 'PHP-FPM';
    return socket.split('/').last;
  }

  /// Cari socket PHP-FPM yang tersedia di VPS.
  Future<List<String>> phpSockets() async {
    final out = await ssh.runSudo(
      'ls -1 /run/php/php*-fpm.sock /run/php-fpm/www.sock '
      '/var/run/php-fpm/www.sock 2>/dev/null | sort -u; true',
      timeout: const Duration(seconds: 30),
    );
    return parsePhpSockets(out);
  }

  static String buildStaticConfig({
    required String domain,
    required String root,
    String? phpSocket,
  }) {
    final names = domain.startsWith('www.') ? domain : '$domain www.$domain';
    final socket = phpSocket?.trim() ?? '';
    final fastcgiTarget = socket.startsWith('unix:') ? socket : 'unix:$socket';
    final php = socket.isEmpty
        ? ''
        : '''
    location ~ \\.php\$ {
        try_files \$uri =404;
        fastcgi_split_path_info ^(.+\\.php)(/.+)\$;
        fastcgi_pass $fastcgiTarget;
        fastcgi_index index.php;
        include fastcgi_params;
    }
''';
    final index = socket.isEmpty
        ? 'index index.html index.htm;'
        : 'index index.html index.htm index.php;';
    return '''
server {
    listen 80;
    listen [::]:80;
    server_name $names;
    root $root;
    $index

    location / {
        try_files \$uri \$uri/ =404;
    }
$php}
''';
  }

  /// Buat situs statis atau PHP-FPM lengkap dengan folder root dan index awal.
  Future<void> addStaticSite({
    required String domain,
    bool php = false,
    String? phpSocket,
  }) async {
    final host = domain.trim().toLowerCase();
    if (!isValidDomain(host)) {
      throw StateError('Domain tidak valid.');
    }
    if (!_safeDomain.hasMatch(host)) {
      throw StateError('Domain mengandung karakter tidak aman.');
    }
    String socket = '';
    if (php) {
      socket = (phpSocket ?? '').trim();
      if (socket.isEmpty) {
        final found = await phpSockets();
        if (found.isEmpty) {
          throw StateError(
            'Socket PHP-FPM tidak ditemukan. Pasang PHP dari App Store.',
          );
        }
        socket = found.first;
      }
      if (!isValidPhpSocket(socket)) {
        throw StateError('Path socket PHP-FPM tidak valid.');
      }
    }
    final root = '/var/www/$host';
    final slug = host.replaceAll(RegExp(r'[^a-z0-9.-]'), '-');
    final available = '/etc/nginx/sites-available/$slug';
    final enabled = '/etc/nginx/sites-enabled/$slug';
    final exists = await ssh.runSudo(
      'test -e "$available" && echo 1 || echo 0',
      timeout: const Duration(seconds: 20),
    );
    if (exists.trim() == '1') {
      throw StateError('Vhost untuk $host sudah ada.');
    }
    final config = base64.encode(
      utf8.encode(
        buildStaticConfig(domain: host, root: root, phpSocket: socket),
      ),
    );
    final html = base64.encode(
      utf8.encode(
        '<!doctype html>\n<html lang="id"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        '<title>$host</title></head><body style="font-family:sans-serif;'
        'display:grid;place-items:center;min-height:100vh;margin:0;'
        'background:#fbf3e6;color:#1d1b18">'
        '<main style="text-align:center"><h1>$host</h1>'
        '<p>Situs berhasil dibuat dari ServerSaku.</p></main></body></html>',
      ),
    );
    await ssh.runSudo(
      'mkdir -p /etc/nginx/sites-available /etc/nginx/sites-enabled "$root" && '
      'printf %s \'$config\' | base64 -d > "$available" && '
      'if [ ! -f "$root/index.html" ]; then '
      'printf %s \'$html\' | base64 -d > "$root/index.html"; fi && '
      'chmod 644 "$root/index.html" && '
      'ln -sfn "$available" "$enabled"',
      timeout: const Duration(seconds: 60),
    );
    try {
      await reload();
    } catch (error) {
      await ssh.runSudo('rm -f "$enabled" "$available"').catchError((_) => '');
      rethrow;
    }
  }

  static String siteLogsCommand(String domain) {
    final safe = domain.trim().toLowerCase();
    if (!_safeDomain.hasMatch(safe) || safe.isEmpty) {
      throw StateError('Domain tidak valid.');
    }
    final q = shellQuote(safe);
    return '''
ACCESS="/var/log/nginx/access.log"
for f in "/var/log/nginx/$safe.access.log" "/var/log/nginx/$safe.log"; do
  if [ -f "\$f" ]; then ACCESS="\$f"; break; fi
done
echo '__SAKU_ACCESS__'
if [ "\$ACCESS" = "/var/log/nginx/access.log" ]; then
  grep -F $q "\$ACCESS" 2>/dev/null | tail -n 120 || true
else
  tail -n 120 "\$ACCESS" 2>/dev/null || true
fi
echo '__SAKU_ERROR__'
tail -n 120 /var/log/nginx/error.log 2>/dev/null || true
''';
  }

  static NginxSiteLogs parseSiteLogs(String output) {
    const accessMarker = '__SAKU_ACCESS__';
    const errorMarker = '__SAKU_ERROR__';
    final accessIndex = output.indexOf(accessMarker);
    final errorIndex = output.indexOf(errorMarker);
    if (errorIndex < 0) {
      return NginxSiteLogs(access: output.trim(), error: '');
    }
    final accessStart = accessIndex >= 0
        ? accessIndex + accessMarker.length
        : 0;
    final access = output.substring(accessStart, errorIndex).trim();
    final error = output.substring(errorIndex + errorMarker.length).trim();
    return NginxSiteLogs(access: access, error: error);
  }

  Future<NginxSiteLogs> siteLogs(NginxSite site) async {
    final domain = site.domains.isNotEmpty ? site.domains.first : site.name;
    final out = await ssh.runSudo(
      siteLogsCommand(domain),
      timeout: const Duration(seconds: 40),
    );
    return parseSiteLogs(out);
  }

  Future<void> addProxySite({
    required String domain,
    required String upstream,
    bool websocket = true,
  }) async {
    final host = domain.trim().toLowerCase();
    if (!isValidDomain(host)) {
      throw StateError('Domain tidak valid.');
    }
    if (!isValidUpstream(upstream)) {
      throw StateError('Upstream harus host:port atau URL http(s).');
    }
    var target = upstream.trim();
    if (!target.startsWith('http://') && !target.startsWith('https://')) {
      target = 'http://$target';
    }
    final slug = host.replaceAll(RegExp(r'[^a-z0-9.-]'), '-');
    final available = '/etc/nginx/sites-available/$slug';
    final enabled = '/etc/nginx/sites-enabled/$slug';

    final ws = websocket
        ? '''
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
'''
        : '';
    final block =
        '''
server {
    listen 80;
    listen [::]:80;
    server_name $host www.$host;

    location / {
        proxy_pass $target;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_read_timeout 3600s;
$ws    }
}
''';
    final encoded = base64.encode(utf8.encode(block));
    await ssh.runSudo(
      'mkdir -p /etc/nginx/sites-available /etc/nginx/sites-enabled && '
      'printf %s \'$encoded\' | base64 -d > "$available" && '
      'ln -sfn "$available" "$enabled"',
    );
    try {
      await reload();
    } catch (error) {
      // Jangan tinggalkan konfigurasi rusak yang membuat Nginx gagal reload.
      await ssh.runSudo('rm -f "$enabled" "$available"').catchError((_) => '');
      rethrow;
    }
  }
}
