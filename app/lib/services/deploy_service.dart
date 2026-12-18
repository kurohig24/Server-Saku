import 'dart:convert';
import 'dart:math';

import '../core/format.dart';
import '../data/deploy_models.dart';
import 'nginx_service.dart';
import 'ssl_auto_service.dart';
import 'ssh_service.dart';

class _DockerProbe {
  final bool available;
  final bool composeAvailable;
  final String? version;
  final String? composeVersion;
  final String? error;

  const _DockerProbe({
    required this.available,
    required this.composeAvailable,
    this.version,
    this.composeVersion,
    this.error,
  });
}

/// Deployment aplikasi sekali ketuk berbasis Docker Compose di VPS.
class DeployService {
  final SshService ssh;

  DeployService(this.ssh);

  static const baseDir = '/opt/serversaku/apps';
  static final _validId = RegExp(r'^[a-z0-9][a-z0-9-]{0,40}$');
  static const _secretChars =
      'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static void _checkId(String id) {
    if (!_validId.hasMatch(id)) {
      throw StateError('ID aplikasi tidak valid.');
    }
  }

  static String appDir(String id) {
    _checkId(id);
    return '$baseDir/$id';
  }

  static String composeFilePath(String id) =>
      '${appDir(id)}/docker-compose.yml';

  static String dataDirFor(String id) => '${appDir(id)}/data';

  static String projectName(String id) => 'saku-$id';

  static String randomSecret({int length = 20, Random? random}) {
    final rng = random ?? Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(_secretChars[rng.nextInt(_secretChars.length)]);
    }
    return buffer.toString();
  }

  static DeploySecrets generateSecrets({Random? random}) {
    return DeploySecrets(
      dbPassword: randomSecret(length: 20, random: random),
      dbRootPassword: randomSecret(length: 20, random: random),
      adminPassword: randomSecret(length: 16, random: random),
    );
  }

  /// Ambil nomor port dari keluaran `ss -ltn` / `netstat -ltn`.
  static Set<int> parsePorts(String output) {
    final ports = <int>{};
    for (final raw in output.split('\n')) {
      final value = int.tryParse(raw.trim());
      if (value != null && value >= 1 && value <= 65535) ports.add(value);
    }
    return ports;
  }

  static List<DeployedAppInfo> parseInstalled(String output) {
    const marker = '__SAKU_APP__|';
    final result = <DeployedAppInfo>[];
    for (final raw in output.split('\n')) {
      final line = raw.trim();
      if (!line.startsWith(marker)) continue;
      final parts = line.substring(marker.length).split('|');
      if (parts.length < 3) continue;
      final id = parts[0].trim();
      if (!_validId.hasMatch(id)) continue;
      final running = int.tryParse(parts[1].trim()) ?? 0;
      final total = int.tryParse(parts[2].trim()) ?? running;
      result.add(DeployedAppInfo(id: id, running: running, total: total));
    }
    return result;
  }

  static String _clean(String output) {
    return output
        .split('\n')
        .where(
          (line) =>
              line.trim() != '__SAKU_OK__' && line.trim() != '__SAKU_FAIL__',
        )
        .join('\n')
        .trim();
  }

  Future<String> _run(
    String command, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final output = await ssh.runLong(command, timeout: timeout);
    final lower = output.toLowerCase();
    if (ssh.profile?.username != 'root' &&
        (lower.contains('permission denied') ||
            lower.contains('got permission denied') ||
            lower.contains('a password is required'))) {
      return ssh.runSudo(command, timeout: timeout);
    }
    return output;
  }

  Future<_DockerProbe> _probeDocker() async {
    const command = '''
echo __SAKU_BIN__
command -v docker >/dev/null 2>&1 && echo 1 || echo 0
echo __SAKU_INFO__
docker info --format '{{.ServerVersion}}' 2>&1 || true
echo __SAKU_COMPOSE__
docker compose version 2>&1 || true
''';
    final output = await _run(command, timeout: const Duration(seconds: 30));
    var section = '';
    var bin = false;
    final info = StringBuffer();
    final compose = StringBuffer();
    for (final raw in output.split('\n')) {
      final line = raw.trimRight();
      if (line == '__SAKU_BIN__') {
        section = 'bin';
        continue;
      }
      if (line == '__SAKU_INFO__') {
        section = 'info';
        continue;
      }
      if (line == '__SAKU_COMPOSE__') {
        section = 'compose';
        continue;
      }
      if (section == 'bin') {
        if (line.trim() == '1') bin = true;
      } else if (section == 'info') {
        info.writeln(line);
      } else if (section == 'compose') {
        compose.writeln(line);
      }
    }
    final infoText = info.toString().trim();
    final composeText = compose.toString().trim();
    if (!bin) {
      return const _DockerProbe(
        available: false,
        composeAvailable: false,
        error: 'Docker belum terpasang di server ini.',
      );
    }
    final lowerInfo = infoText.toLowerCase();
    final daemonError =
        infoText.isEmpty ||
        lowerInfo.contains('cannot connect') ||
        lowerInfo.contains('permission denied') ||
        lowerInfo.contains('daemon') ||
        lowerInfo.contains('no such file') ||
        lowerInfo.contains('command not found');
    final composeAvailable =
        composeText.isNotEmpty &&
        composeText.toLowerCase().contains('docker compose version');
    final firstComposeLine = composeText
        .split('\n')
        .map((e) => e.trim())
        .firstWhere((e) => e.isNotEmpty, orElse: () => '');
    return _DockerProbe(
      available: !daemonError,
      composeAvailable: composeAvailable,
      version: daemonError ? null : infoText.split('\n').first.trim(),
      composeVersion: composeAvailable ? firstComposeLine : null,
      error: daemonError
          ? (infoText.isEmpty
                ? 'Docker daemon tidak merespons.'
                : infoText.split('\n').first.trim())
          : null,
    );
  }

  Future<Set<int>> _probePorts() async {
    const command =
        r"(ss -ltnH 2>/dev/null || netstat -ltn 2>/dev/null || true) | "
        r"awk '{print $4}' | sed -E 's/.*:([0-9]+)$/\1/' | "
        r"grep -E '^[0-9]+$' | sort -un";
    try {
      final out = await ssh.runLong(
        command,
        timeout: const Duration(seconds: 20),
      );
      return parsePorts(out);
    } catch (_) {
      return <int>{};
    }
  }

  Future<List<DeployedAppInfo>> listInstalled() async {
    const command = r'''
if [ -d /opt/serversaku/apps ]; then
  for f in /opt/serversaku/apps/*/docker-compose.yml; do
    [ -f "$f" ] || continue
    d=$(basename "$(dirname "$f")")
    r=$(docker compose -p "saku-$d" -f "$f" ps -q 2>/dev/null | wc -l | tr -d ' ')
    t=$(docker compose -p "saku-$d" -f "$f" ps -a -q 2>/dev/null | wc -l | tr -d ' ')
    echo "__SAKU_APP__|$d|$r|$t"
  done
fi
''';
    try {
      final out = await _run(command, timeout: const Duration(seconds: 40));
      return parseInstalled(out);
    } catch (_) {
      return const [];
    }
  }

  Future<DeployEnvironment> inspect() async {
    final results = await Future.wait<Object>([_probeDocker(), _probePorts()]);
    final probe = results[0] as _DockerProbe;
    final ports = results[1] as Set<int>;
    var installed = const <DeployedAppInfo>[];
    if (probe.available) {
      installed = await listInstalled();
    }
    return DeployEnvironment(
      dockerAvailable: probe.available,
      composeAvailable: probe.composeAvailable,
      dockerVersion: probe.version,
      composeVersion: probe.composeVersion,
      error: probe.error,
      usedPorts: ports,
      installed: installed,
    );
  }

  Future<DeployOutcome> deploy(
    DeployApp app, {
    required int port,
    String domain = '',
    bool proxy = false,
    bool ssl = false,
    String email = '',
    DeploySecrets? secretsOverride,
    void Function(String message)? onLog,
  }) async {
    _checkId(app.id);
    if (port < 1 || port > 65535) {
      throw StateError('Port tidak valid.');
    }
    final host = domain.trim().toLowerCase();
    if (proxy && !NginxService.isValidDomain(host)) {
      throw StateError('Domain untuk reverse proxy tidak valid.');
    }
    if (ssl && !proxy) {
      throw StateError('SSL membutuhkan reverse proxy.');
    }
    final secrets = secretsOverride ?? generateSecrets();
    final compose = app.renderCompose(
      port: port,
      domain: host,
      secrets: secrets,
    );
    final dir = appDir(app.id);
    final composePath = composeFilePath(app.id);
    final dataDir = dataDirFor(app.id);
    final encoded = base64.encode(utf8.encode(compose));

    onLog?.call('compose');
    final dataPath = SshService.quote(dataDir);
    final writeCommand =
        'mkdir -p $dataPath/db $dataPath/html $dataPath/pg && '
        'printf %s ${SshService.quote(encoded)} | base64 -d > '
        '${SshService.quote(composePath)} && '
        'chmod 644 ${SshService.quote(composePath)} && '
        'chmod 0777 $dataPath $dataPath/db $dataPath/html $dataPath/pg && '
        'echo __SAKU_OK__ || echo __SAKU_FAIL__';
    final writeOut = await _run(
      writeCommand,
      timeout: const Duration(seconds: 60),
    );
    if (!writeOut.contains('__SAKU_OK__')) {
      throw StateError(
        'Gagal menulis konfigurasi compose: ${_clean(writeOut)}',
      );
    }

    onLog?.call('up');
    final project = projectName(app.id);
    final upCommand =
        'cd ${SshService.quote(dir)} && '
        'docker compose -p ${SshService.quote(project)} '
        '-f ${SshService.quote(composePath)} up -d --remove-orphans 2>&1; '
        r'code=$?; if [ $code -eq 0 ]; then echo __SAKU_OK__; '
        'else echo __SAKU_FAIL__; fi';
    final upOut = await _run(upCommand, timeout: const Duration(minutes: 15));
    if (!upOut.contains('__SAKU_OK__')) {
      throw StateError('Gagal menjalankan container: ${_clean(upOut)}');
    }

    var proxyInstalled = false;
    String? proxyError;
    if (proxy) {
      onLog?.call('proxy');
      try {
        await NginxService(ssh).addProxySite(
          domain: host,
          upstream: 'http://127.0.0.1:$port',
          websocket: true,
        );
        proxyInstalled = true;
      } catch (e) {
        proxyError = errText(e);
      }
    }

    var sslInstalled = false;
    String? sslError;
    if (ssl && proxyInstalled) {
      onLog?.call('ssl');
      try {
        await SslAutoService(ssh).issue(domain: host, email: email);
        sslInstalled = true;
      } catch (e) {
        sslError = errText(e);
      }
    }

    return DeployOutcome(
      app: app,
      port: port,
      domain: host,
      secrets: secrets,
      composePath: composePath,
      dataDir: dataDir,
      composeLog: _clean(upOut),
      proxyInstalled: proxyInstalled,
      sslInstalled: sslInstalled,
      proxyError: proxyError,
      sslError: sslError,
    );
  }

  Future<String> composeAction(String id, String action) async {
    _checkId(id);
    const allowed = {'up', 'down', 'restart', 'logs'};
    if (!allowed.contains(action)) {
      throw ArgumentError('Aksi aplikasi tidak didukung.');
    }
    final dir = appDir(id);
    final path = composeFilePath(id);
    final project = projectName(id);
    if (action == 'logs') {
      final out = await _run(
        'docker compose -p ${SshService.quote(project)} '
        '-f ${SshService.quote(path)} logs --tail 160 --no-color 2>&1',
        timeout: const Duration(seconds: 45),
      );
      return out.trim().isEmpty ? 'Belum ada log.' : out.trim();
    }
    final suffix = action == 'up' ? '-d ' : '';
    final command =
        'cd ${SshService.quote(dir)} && '
        'docker compose -p ${SshService.quote(project)} '
        '-f ${SshService.quote(path)} $action $suffix--remove-orphans 2>&1; '
        r'code=$?; if [ $code -eq 0 ]; then echo __SAKU_OK__; '
        'else echo __SAKU_FAIL__; fi';
    final out = await _run(command, timeout: const Duration(minutes: 4));
    if (!out.contains('__SAKU_OK__')) {
      throw StateError(_clean(out));
    }
    return _clean(out);
  }

  Future<String> remove(String id) async {
    _checkId(id);
    final dir = appDir(id);
    final path = composeFilePath(id);
    final project = projectName(id);
    final command =
        'cd ${SshService.quote(dir)} 2>/dev/null && '
        'docker compose -p ${SshService.quote(project)} '
        '-f ${SshService.quote(path)} down --remove-orphans 2>&1; '
        r'code=$?; '
        'rm -f ${SshService.quote(path)}; '
        r'if [ $code -eq 0 ]; then echo __SAKU_OK__; '
        'else echo __SAKU_FAIL__; fi';
    final out = await _run(command, timeout: const Duration(minutes: 3));
    if (!out.contains('__SAKU_OK__')) {
      throw StateError(_clean(out));
    }
    return _clean(out);
  }
}
