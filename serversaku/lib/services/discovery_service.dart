import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/topology_models.dart';
import 'ssh_service.dart';

class DiscoveredSetup {
  final List<ServiceDef> services;
  final List<WebAppDef> webApps;
  final String rawSummary;

  const DiscoveredSetup({
    required this.services,
    required this.webApps,
    this.rawSummary = '',
  });
}

/// Memindai VPS apa saja yang berjalan, lalu menyusun daftar layanan & web app.
/// Dipakai supaya APK bisa dipakai untuk VPS lain tanpa hardcode.
class DiscoveryService {
  static const _opencodeStart =
      "pgrep -f 'opencode serve' >/dev/null || nohup /root/.opencode/bin/opencode serve --service >/root/.opencode/serve.log 2>&1 &";
  static const _opencodeStop = "pkill -f 'opencode serve' || true";

  /// Port yang listen di VPS (web app lokal dibuka lewat tunnel SSH).
  static const portsCommand =
      'ss -tulpn 2>/dev/null | grep LISTEN | head -160';
  static const _portsScan = portsCommand;

  /// Parser murni baris `ss -tulpn` menjadi daftar socket listener.
  /// Kolom: netid state recv-q send-q lokal peer [proses].
  static List<PortListener> parseListeners(String portsRaw) {
    final listeners = <PortListener>[];
    final seen = <String>{};
    for (final line in portsRaw.split('\n')) {
      final parts = line.trim().split(RegExp(r'\s+'));
      if (parts.length < 5 || !parts.contains('LISTEN')) continue;
      final match = RegExp(r'^(\S+):(\d+)$').firstMatch(parts[4]);
      if (match == null) continue;
      var address = match.group(1)!;
      if (address.startsWith('[') && address.endsWith(']')) {
        address = address.substring(1, address.length - 1);
      }
      final port = int.tryParse(match.group(2)!) ?? 0;
      if (port <= 0) continue;
      final processRaw = parts.length >= 7 ? parts[6] : '';
      final process =
          RegExp(r'\("([^"]+)"').firstMatch(processRaw)?.group(1) ?? '';
      final pid = int.tryParse(
        RegExp(r'pid=(\d+)').firstMatch(processRaw)?.group(1) ?? '',
      );
      final key = '${parts[0]}|$address|$port';
      if (!seen.add(key)) continue;
      listeners.add(
        PortListener(
          protocol: parts[0],
          address: address,
          port: port,
          process: process,
          pid: pid,
        ),
      );
    }
    return listeners;
  }

  /// Kumpulkan domain dari sumber yang umum dipakai VPS/panel:
  /// Nginx (aaPanel, CyberPanel, CloudPanel), Apache, LiteSpeed,
  /// Caddy, dan sertifikat Let's Encrypt.
  static const _domainScan = r'''
{
  nginx -T 2>/dev/null | sed -n 's/^[[:space:]]*server_name[[:space:]]*//p' | sed 's/;$//' | tr ' ' '\n' | sed 's/^/nginx:/'
  grep -RhoE --include='*.conf' '^[[:space:]]*server_name[[:space:]]+[^;]+' /etc/nginx /www/server/panel/vhost/nginx /www/server/nginx/conf /usr/local/nginx/conf 2>/dev/null | sed -E 's/^[[:space:]]*server_name[[:space:]]+//' | tr ' ' '\n' | sed 's/^/nginx:/'
  grep -RhoE '^[[:space:]]*(ServerName|ServerAlias)[[:space:]]+[^[:space:]]+' /etc/apache2/sites-enabled /etc/apache2/conf-enabled /etc/httpd/conf /etc/httpd/conf.d 2>/dev/null | awk '{print "apache:" $2}'
  grep -RhoE '^[[:space:]]*vhDomain[[:space:]]+[^[:space:]]+' /usr/local/lsws/conf 2>/dev/null | awk '{print "litespeed:" $2}'
  grep -RhoE '^[[:space:]]*hostname:[[:space:]]*[^[:space:]]+' /etc/cloudflared ~/.cloudflared 2>/dev/null | awk '{print "cloudflared:" $2}'
  grep -RhoE '^[[:space:]]*domains[[:space:]]*=.*' /etc/letsencrypt/renewal 2>/dev/null | sed -E 's/^[^=]*=[[:space:]]*//' | tr ',' '\n' | tr -d ' ' | sed 's/^/certbot:/'
  awk '/^[[:space:]]*[A-Za-z0-9*][^[:space:]{]*\.[A-Za-z]{2,}.*\{/ {gsub(/,/," "); for (i=1;i<=NF;i++) if ($i ~ /\./) print "caddy:" $i}' /etc/caddy/Caddyfile 2>/dev/null
} 2>/dev/null | grep -v ':$' | sort -u | head -160
''';

  static const _ignoreUnits = {
    'acpid.service',
    'apport.service',
    'blk-availability.service',
    'chrony.service',
    'chronyd.service',
    'cloud-config.service',
    'cloud-final.service',
    'cloud-init.service',
    'cloud-init-local.service',
    'console-setup.service',
    'cron.service',
    'dbus.service',
    'dmesg.service',
    'e2scrub_reap.service',
    'finalrd.service',
    'fwupd.service',
    'getty@tty1.service',
    'gpu-manager.service',
    'grub-initrd-fallback.service',
    'grub2-common.service',
    'kdump-tools.service',
    'keyboard-setup.service',
    'lvm2-monitor.service',
    'ModemManager.service',
    'multipathd.service',
    'netplan-configure.service',
    'networkd-dispatcher.service',
    'open-iscsi.service',
    'open-vm-tools.service',
    'pollinate.service',
    'polkit.service',
    'rsyslog.service',
    'serial-getty@ttyS0.service',
    'snapd.apparmor.service',
    'snapd.autoimport.service',
    'snapd.core-fixup.service',
    'snapd.seeded.service',
    'snapd.service',
    'snapd.system-shutdown.service',
    'ssh.service',
    'sshd.service',
    'ssl-cert.service',
    'sysstat.service',
    'systemd-journald.service',
    'systemd-logind.service',
    'systemd-networkd.service',
    'systemd-networkd-wait-online.service',
    'systemd-pstore.service',
    'systemd-resolved.service',
    'systemd-udevd.service',
    'tat_agent.service',
    'thermald.service',
    'ua-reboot-cmds.service',
    'ubuntu-advantage.service',
    'udisks2.service',
    'ufw.service',
    'unattended-upgrades.service',
    'upower.service',
    'user@0.service',
    'vgauth.service',
    'vmtoolsd.service',
  };

  final SshService _ssh;
  DiscoveryService(this._ssh);

  Future<DiscoveredSetup> discover() async {
    final results = await Future.wait([
      _run(
        '''systemctl list-units --type=service --state=running --no-pager --plain 2>/dev/null | awk '{print \$1}' | grep '\\.service\$' | head -80''',
      ),
      _run(_portsScan),
      _run(_domainScan),
      _run('''ps -eo comm=,args= --sort=-%cpu 2>/dev/null | head -50'''),
    ]);

    final services = _servicesFromUnits(results[0], results[3]);
    final webApps = _webAppsFromPortsAndDomains(results[1], results[2]);

    return DiscoveredSetup(
      services: services,
      webApps: webApps,
      rawSummary: '${services.length} layanan • ${webApps.length} web app',
    );
  }

  /// Pemindaian ringan khusus web app + domain. Dipakai watcher realtime
  /// supaya tidak ikut memindai systemd/proses setiap beberapa detik.
  Future<List<WebAppDef>> discoverWebApps() async {
    final results = await Future.wait([_run(_portsScan), _run(_domainScan)]);
    return _webAppsFromPortsAndDomains(results[0], results[1]);
  }

  /// Parser murni (tanpa SSH) supaya bisa diuji unit test.
  @visibleForTesting
  static List<WebAppDef> parseWebApps(String portsRaw, String domainsRaw) =>
      _webAppsFromPortsAndDomains(portsRaw, domainsRaw);

  Future<String> _run(String command) async {
    try {
      return await _ssh.run(command);
    } catch (_) {
      return '';
    }
  }

  List<ServiceDef> _servicesFromUnits(String unitsRaw, String processesRaw) {
    final result = <ServiceDef>[];
    for (final line in unitsRaw.split('\n')) {
      final unit = line.trim();
      if (unit.isEmpty || _ignoreUnits.contains(unit)) continue;
      final name = _prettyName(unit);
      result.add(
        ServiceDef(
          name: name,
          unit: unit,
          description: 'Unit systemd',
          iconKey: _iconFor(unit),
        ),
      );
    }

    // Proses yang tidak punya unit systemd (misalnya OpenCode serve).
    if (processesRaw.toLowerCase().contains('opencode')) {
      result.insert(
        0,
        ServiceDef(
          name: 'OpenCode AI',
          unit: 'opencode-process',
          description: 'Proses AI coding',
          iconKey: 'bot',
          checkCommand:
              "pgrep -f 'opencode serve' >/dev/null && echo active || echo inactive",
          startCommand: _opencodeStart,
          stopCommand: _opencodeStop,
          restartCommand: "$_opencodeStop; sleep 1; $_opencodeStart",
          logCommand:
              'tail -n 80 /root/.opencode/serve.log 2>/dev/null || echo "Tidak ada log."',
        ),
      );
    }

    // Potong supaya daftar tidak membengkak di VPS dengan banyak unit.
    return result.take(20).toList();
  }

  /// Port infrastruktur yang tidak perlu tampil sebagai web app.
  static const _skipPorts = {
    22,
    25,
    53,
    80,
    110,
    143,
    443,
    465,
    587,
    993,
    995,
    3306,
    5432,
    6379,
    11211,
    27017,
  };

  static final _ipv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');
  static final _domainRe = RegExp(
    r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$',
  );

  static List<WebAppDef> _webAppsFromPortsAndDomains(
    String portsRaw,
    String domainsRaw,
  ) {
    final apps = <WebAppDef>[];
    final seen = <String>{};

    // Domain → sumber dengan prioritas terbaik (Nginx > panel > certbot).
    final domainSources = <String, String>{};
    for (final raw in domainsRaw.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final colon = line.indexOf(':');
      final source = colon > 0 ? line.substring(0, colon) : 'server';
      var domain = (colon > 0 ? line.substring(colon + 1) : line)
          .trim()
          .toLowerCase();
      if (domain.endsWith('.')) {
        domain = domain.substring(0, domain.length - 1);
      }
      if (domain.startsWith('*.')) domain = domain.substring(2);
      if (!_isDomain(domain)) continue;
      final previous = domainSources[domain];
      if (previous == null ||
          _sourcePriority(source) < _sourcePriority(previous)) {
        domainSources[domain] = source;
      }
    }

    for (final entry in domainSources.entries) {
      final domain = entry.key;
      if (seen.contains(domain)) continue;
      seen.add(domain);
      apps.add(
        WebAppDef(
          name: _prettyDomain(domain),
          description: '',
          iconKey: 'globe',
          url: 'https://$domain',
          sourceKey: entry.value,
        ),
      );
    }

    for (final listener in parseListeners(portsRaw)) {
      final port = listener.port;
      if (port < 1024 || _skipPorts.contains(port)) continue;
      if (!_isLocalBind(listener.address)) continue;
      // Tanpa root, `ss` tidak selalu menampilkan nama proses.
      final processName = listener.process.isEmpty ? 'port' : listener.process;
      if (seen.contains('port:$port')) continue;
      seen.add('port:$port');
      apps.add(
        WebAppDef(
          name: '${_prettyName(processName)} :$port',
          description: '',
          iconKey: processName == 'port' ? 'globe' : _iconFor(processName),
          url: '',
          remoteHost: '127.0.0.1',
          remotePort: port,
          sourceKey: 'port',
        ),
      );
    }

    return apps.take(32).toList();
  }

  static bool _isDomain(String domain) {
    if (domain.isEmpty || domain == '_') return false;
    if (domain.contains('localhost')) return false;
    if (!domain.contains('.') || domain.length > 253) return false;
    if (_ipv4.hasMatch(domain)) return false;
    return _domainRe.hasMatch(domain);
  }

  /// Alamat bind yang tetap bisa dijangkau lewat `127.0.0.1` dari VPS.
  static bool _isLocalBind(String host) {
    if (host == '*' || host == '::' || host == '[::]' || host == '0.0.0.0') {
      return true;
    }
    final cleaned = host.replaceAll('[', '').replaceAll(']', '');
    return cleaned == '::1' || cleaned.startsWith('127.');
  }

  static int _sourcePriority(String source) => switch (source) {
    'nginx' => 0,
    'litespeed' => 1,
    'apache' => 2,
    'cloudflared' => 3,
    'caddy' => 4,
    'certbot' => 5,
    _ => 6,
  };

  static String _prettyName(String value) {
    final cleaned = value
        .replaceAll(RegExp(r'\.service$'), '')
        .replaceAll('@', ' ');
    return cleaned
        .split(RegExp(r'[_\-]'))
        .map((p) => p.isEmpty ? p : p[0].toUpperCase() + p.substring(1))
        .join(' ');
  }

  static String _prettyDomain(String domain) {
    final first = domain.split('.').first;
    return first[0].toUpperCase() + first.substring(1);
  }

  static String _iconFor(String key) {
    final k = key.toLowerCase();
    if (k.contains('opencode') || k.contains('bot') || k.contains('ai'))
      return 'bot';
    if (k.contains('nginx') || k.contains('apache') || k.contains('http'))
      return 'globe';
    if (k.contains('postgres') || k.contains('mysql') || k.contains('maria'))
      return 'database';
    if (k.contains('node') || k.contains('api')) return 'code';
    if (k.contains('php')) return 'code';
    if (k.contains('ssh') || k.contains('term')) return 'terminal';
    if (k.contains('docker')) return 'cloud';
    return 'server';
  }
}
