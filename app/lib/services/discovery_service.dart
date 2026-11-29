import '../data/models.dart';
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

  static const _ignoreUnits = {
    'acpid.service', 'apport.service', 'blk-availability.service',
    'chrony.service', 'chronyd.service', 'cloud-config.service',
    'cloud-final.service', 'cloud-init.service', 'cloud-init-local.service',
    'console-setup.service', 'cron.service', 'dbus.service', 'dmesg.service',
    'e2scrub_reap.service', 'finalrd.service', 'fwupd.service', 'getty@tty1.service',
    'gpu-manager.service', 'grub-initrd-fallback.service', 'grub2-common.service',
    'kdump-tools.service', 'keyboard-setup.service', 'lvm2-monitor.service',
    'ModemManager.service', 'multipathd.service', 'netplan-configure.service',
    'networkd-dispatcher.service', 'open-iscsi.service', 'open-vm-tools.service',
    'pollinate.service', 'polkit.service', 'rsyslog.service', 'serial-getty@ttyS0.service',
    'snapd.apparmor.service', 'snapd.autoimport.service', 'snapd.core-fixup.service',
    'snapd.seeded.service', 'snapd.service', 'snapd.system-shutdown.service',
    'ssh.service', 'sshd.service', 'ssl-cert.service', 'sysstat.service',
    'systemd-journald.service', 'systemd-logind.service', 'systemd-networkd.service',
    'systemd-networkd-wait-online.service', 'systemd-pstore.service',
    'systemd-resolved.service', 'systemd-udevd.service', 'tat_agent.service',
    'thermald.service', 'ua-reboot-cmds.service', 'ubuntu-advantage.service',
    'udisks2.service', 'ufw.service', 'unattended-upgrades.service',
    'upower.service', 'user@0.service', 'vgauth.service', 'vmtoolsd.service',
  };

  final SshService _ssh;
  DiscoveryService(this._ssh);

  Future<DiscoveredSetup> discover() async {
    final results = await Future.wait([
      _run('''systemctl list-units --type=service --state=running --no-pager --plain 2>/dev/null | awk '{print \$1}' | grep '\\.service\$' | head -80'''),
      _run('''ss -tulpn 2>/dev/null | grep LISTEN | head -80'''),
      _run('''nginx -T 2>/dev/null | sed -n 's/^[[:space:]]*server_name[[:space:]]*//p' | sed 's/;\$//' | tr ' ' '\\n' | grep -v '^\$' | sort -u | head -40'''),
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
      result.add(ServiceDef(
        name: name,
        unit: unit,
        description: 'Unit systemd',
        iconKey: _iconFor(unit),
      ));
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
          checkCommand: "pgrep -f 'opencode serve' >/dev/null && echo active || echo inactive",
          startCommand: _opencodeStart,
          stopCommand: _opencodeStop,
          restartCommand: "$_opencodeStop; sleep 1; $_opencodeStart",
          logCommand: 'tail -n 80 /root/.opencode/serve.log 2>/dev/null || echo "Tidak ada log."',
        ),
      );
    }

    // Potong supaya daftar tidak membengkak di VPS dengan banyak unit.
    return result.take(20).toList();
  }

  List<WebAppDef> _webAppsFromPortsAndDomains(String portsRaw, String domainsRaw) {
    final apps = <WebAppDef>[];
    final seen = <String>{};

    for (final raw in domainsRaw.split('\n')) {
      final domain = raw.trim();
      if (domain.isEmpty || domain == '_' || domain.contains('localhost')) continue;
      if (!domain.contains('.')) continue;
      if (seen.contains(domain)) continue;
      seen.add(domain);
      apps.add(WebAppDef(
        name: _prettyDomain(domain),
        description: 'Terdeteksi dari konfigurasi Nginx',
        iconKey: 'globe',
        url: 'https://$domain',
      ));
    }

    for (final line in portsRaw.split('\n')) {
      final parts = line.trim().split(RegExp(r'\s+'));
      if (parts.length < 7 || !parts.contains('LISTEN')) continue;
      final address = parts[3];
      final user = parts[6];
      final m = RegExp(r'^(\S+):(\d+)$').firstMatch(address);
      final proc = RegExp(r'\("([^"]+)"').firstMatch(user);
      if (m == null || proc == null) continue;
      final host = m.group(1)!;
      final port = int.tryParse(m.group(2)!) ?? 0;
      if (port == 22 || port == 80 || port == 443 || port == 53 || port < 1024) continue;
      if (!host.startsWith('127.0.0.1') && !host.startsWith('[::1]')) continue;
      final processName = proc.group(1)!;
      if (seen.contains('port:$port')) continue;
      seen.add('port:$port');
      apps.add(WebAppDef(
        name: '${_prettyName(processName)} :$port',
        description: 'Port lokal • dibuka lewat tunnel SSH',
        iconKey: _iconFor(processName),
        url: '',
        remoteHost: '127.0.0.1',
        remotePort: port,
      ));
    }

    return apps.take(16).toList();
  }

  static String _prettyName(String value) {
    final cleaned = value.replaceAll(RegExp(r'\.service$'), '').replaceAll('@', ' ');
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
    if (k.contains('opencode') || k.contains('bot') || k.contains('ai')) return 'bot';
    if (k.contains('nginx') || k.contains('apache') || k.contains('http')) return 'globe';
    if (k.contains('postgres') || k.contains('mysql') || k.contains('maria')) return 'database';
    if (k.contains('node') || k.contains('api')) return 'code';
    if (k.contains('php')) return 'code';
    if (k.contains('ssh') || k.contains('term')) return 'terminal';
    if (k.contains('docker')) return 'cloud';
    return 'server';
  }
}
