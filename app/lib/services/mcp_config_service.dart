import 'dart:convert';

import '../data/ai_ops_models.dart';
import 'mcp_config_parser.dart';
import 'ssh_service.dart';

/// Membaca dan menulis konfigurasi MCP di VPS:
/// - OpenCode: `~/.config/opencode/opencode.json(c)`
/// - Hermes: `~/.hermes/config.yaml` (lewat PyYAML milik instalasi Hermes)
class McpConfigService {
  final SshService ssh;

  McpConfigService(this.ssh);

  String? _opencodePath;
  String? _python;
  bool _pythonChecked = false;

  Future<McpConfigSnapshot> load() async {
    final opencodeF = _loadOpenCode();
    final hermesF = _loadHermes();
    final opencode = await opencodeF;
    final hermes = await hermesF;
    return McpConfigSnapshot(
      servers: [...opencode.servers, ...hermes.servers],
      opencodePath: opencode.path,
      hermesPath: hermes.path,
      hermesAvailable: hermes.available,
      note: [
        if (opencode.note != null) opencode.note!,
        if (hermes.note != null) hermes.note!,
      ].where((e) => e.isNotEmpty).join(' '),
    );
  }

  Future<({List<McpServerConfig> servers, String? path, String? note})>
  _loadOpenCode() async {
    try {
      final path = await _findOpenCodePath();
      if (path == null) {
        return (
          servers: <McpServerConfig>[],
          path: null,
          note: 'Konfigurasi OpenCode belum ada.',
        );
      }
      _opencodePath = path;
      final raw = await _readBase64(path);
      if (raw.trim().isEmpty) {
        return (servers: <McpServerConfig>[], path: path, note: null);
      }
      final config = McpConfigParser.decode(raw);
      return (
        servers: McpConfigParser.parseServers(config),
        path: path,
        note: null,
      );
    } catch (e) {
      return (
        servers: <McpServerConfig>[],
        path: _opencodePath,
        note: 'Gagal membaca OpenCode: $e',
      );
    }
  }

  Future<({List<McpServerConfig> servers, String? path, bool available, String? note})>
  _loadHermes() async {
    final py = await _pythonWithYaml();
    if (py == null) {
      return (
        servers: <McpServerConfig>[],
        path: null,
        available: false,
        note: 'PyYAML tidak ditemukan; kelola MCP Hermes lewat CLI.',
      );
    }
    try {
      const code = r'''
import json, os, yaml
path = os.path.expanduser('~/.hermes/config.yaml')
data = {}
if os.path.exists(path):
    with open(path, 'r', encoding='utf-8') as f:
        data = yaml.safe_load(f) or {}
servers = data.get('mcp_servers') or {}
print(json.dumps({'path': path, 'servers': servers}))
''';
      final out = await _runPython(py, code);
      final decoded = jsonDecode(out) as Map<String, dynamic>;
      final path = decoded['path'] as String?;
      final servers = <McpServerConfig>[];
      final raw = decoded['servers'];
      if (raw is Map) {
        for (final entry in raw.entries) {
          final value = entry.value;
          if (value is! Map) continue;
          servers.add(_hermesFromJson('${entry.key}', value));
        }
      }
      servers.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return (servers: servers, path: path, available: true, note: null);
    } catch (e) {
      return (
        servers: <McpServerConfig>[],
        path: null,
        available: true,
        note: 'Gagal membaca Hermes: $e',
      );
    }
  }

  McpServerConfig _hermesFromJson(String name, Map value) {
    final url = value['url']?.toString() ?? '';
    final command = value['command']?.toString() ?? '';
    final args = <String>[];
    final rawArgs = value['args'];
    if (rawArgs is List) args.addAll(rawArgs.map((e) => '$e'));
    final tools = value['tools'];
    return McpServerConfig(
      name: name,
      source: 'hermes',
      transport: url.isNotEmpty && command.isEmpty
          ? McpTransport.remote
          : McpTransport.local,
      command: command,
      args: args,
      env: _stringMap(value['env']),
      url: url,
      headers: _stringMap(value['headers']),
      enabled: value['enabled'] != false,
      includeTools: tools is Map ? _stringList(tools['include']) : const [],
      excludeTools: tools is Map ? _stringList(tools['exclude']) : const [],
    );
  }

  Map<String, dynamic> _hermesEntry(McpServerConfig server) {
    final map = <String, dynamic>{'enabled': server.enabled};
    if (server.isRemote) {
      map['url'] = server.url.trim();
      if (server.headers.isNotEmpty) map['headers'] = server.headers;
    } else {
      map['command'] = server.command.trim();
      if (server.args.isNotEmpty) map['args'] = server.args;
      if (server.env.isNotEmpty) map['env'] = server.env;
    }
    if (server.includeTools.isNotEmpty || server.excludeTools.isNotEmpty) {
      map['tools'] = {
        if (server.includeTools.isNotEmpty) 'include': server.includeTools,
        if (server.excludeTools.isNotEmpty) 'exclude': server.excludeTools,
      };
    }
    return map;
  }

  Future<void> save(McpServerConfig server, {bool isNew = false}) async {
    if (server.source == 'hermes') {
      await _hermesWrite('upsert', server.name, _hermesEntry(server));
      return;
    }
    final path = _opencodePath ?? await _findOpenCodePath();
    if (path == null) {
      throw StateError('Lokasi konfigurasi OpenCode tidak ditemukan.');
    }
    _opencodePath = path;
    var config = <String, dynamic>{};
    final raw = await _readBase64(path);
    if (raw.trim().isNotEmpty) config = McpConfigParser.decode(raw);
    if (isNew && McpConfigParser.serverMap(config).containsKey(server.name)) {
      throw StateError('Server "${server.name}" sudah ada.');
    }
    McpConfigParser.upsert(config, server);
    await _backup(path);
    await _writeBase64(path, McpConfigParser.encode(config));
  }

  Future<void> delete(McpServerConfig server) async {
    if (server.source == 'hermes') {
      await _hermesWrite('remove', server.name, const {});
      return;
    }
    final path = _opencodePath ?? await _findOpenCodePath();
    if (path == null) return;
    final raw = await _readBase64(path);
    if (raw.trim().isEmpty) return;
    final config = McpConfigParser.remove(McpConfigParser.decode(raw), server.name);
    await _backup(path);
    await _writeBase64(path, McpConfigParser.encode(config));
  }

  Future<void> setEnabled(McpServerConfig server, bool enabled) async {
    if (server.source == 'hermes') {
      await _hermesWrite('enabled', server.name, {'enabled': enabled});
      return;
    }
    final path = _opencodePath ?? await _findOpenCodePath();
    if (path == null) return;
    final raw = await _readBase64(path);
    if (raw.trim().isEmpty) return;
    final config = McpConfigParser.setEnabled(
      McpConfigParser.decode(raw),
      server.name,
      enabled,
    );
    await _backup(path);
    await _writeBase64(path, McpConfigParser.encode(config));
  }

  Future<String?> _findOpenCodePath() async {
    const command = r'''
for p in "$HOME/.config/opencode/opencode.json" \
"$HOME/.config/opencode/opencode.jsonc" \
"$HOME/.opencode/opencode.json" \
"$HOME/.opencode/opencode.jsonc"; do
  if [ -f "$p" ]; then echo "$p"; break; fi
done
''';
    final out = (await ssh.run(command)).trim();
    if (out.isEmpty) return null;
    return out.split('\n').first.trim();
  }

  Future<String?> _pythonWithYaml() async {
    if (_pythonChecked) return _python;
    _pythonChecked = true;
    const command = r'''
for p in "$HOME/.hermes/hermes-agent/.venv/bin/python" \
"$HOME/.hermes/venv/bin/python" \
"$HOME/.local/share/hermes/venv/bin/python" \
python3 python; do
  if command -v "$p" >/dev/null 2>&1 && \
  "$p" -c "import yaml" >/dev/null 2>&1; then
    command -v "$p" || echo "$p"; break
  fi
done
''';
    try {
      final out = (await ssh.run(command)).trim();
      if (out.isEmpty) return null;
      _python = out.split('\n').first.trim();
      return _python;
    } catch (_) {
      return null;
    }
  }

  Future<void> _hermesWrite(
    String action,
    String name,
    Map<String, dynamic> entry,
  ) async {
    final py = await _pythonWithYaml();
    if (py == null) {
      throw StateError(
        'PyYAML tidak ditemukan. Kelola MCP Hermes lewat `hermes mcp`.',
      );
    }
    final payload = base64.encode(
      utf8.encode(jsonEncode({'action': action, 'name': name, 'entry': entry})),
    );
    final code =
        '''
import base64, json, os, shutil, yaml
payload = json.loads(base64.b64decode('$payload'))
path = os.path.expanduser('~/.hermes/config.yaml')
os.makedirs(os.path.dirname(path), exist_ok=True)
data = {}
if os.path.exists(path):
    with open(path, 'r', encoding='utf-8') as f:
        data = yaml.safe_load(f) or {}
    shutil.copy2(path, path + '.serversaku.bak')
servers = data.get('mcp_servers') or {}
action = payload['action']
name = payload['name']
if action == 'remove':
    servers.pop(name, None)
elif action == 'enabled':
    current = servers.get(name)
    if isinstance(current, dict):
        current['enabled'] = bool(payload['entry'].get('enabled', True))
        servers[name] = current
else:
    current = servers.get(name)
    merged = dict(current) if isinstance(current, dict) else {}
    merged.update(payload['entry'])
    servers[name] = merged
data['mcp_servers'] = servers
with open(path, 'w', encoding='utf-8') as f:
    yaml.safe_dump(data, f, sort_keys=False, allow_unicode=True)
print('ok')
''';
    await _runPython(py, code);
  }

  Future<String> _runPython(String py, String code) async {
    final payload = base64.encode(utf8.encode(code));
    final errFile = '/tmp/saku-aiops-py-${DateTime.now().microsecondsSinceEpoch}.err';
    final command =
        'echo ${SshService.quote(payload)} | base64 -d | '
        '${SshService.quote(py)} 2>${SshService.quote(errFile)} || '
        'cat ${SshService.quote(errFile)}; rm -f ${SshService.quote(errFile)}';
    final out = await ssh.run(command);
    final trimmed = out.trim();
    if (trimmed.startsWith('Traceback') || trimmed.contains('Error:')) {
      final lines = trimmed.split('\n');
      throw StateError(lines.last.trim());
    }
    return trimmed;
  }

  Future<String> _readBase64(String path) async {
    final out = await ssh.run('base64 < ${SshService.quote(path)}');
    final compact = out.replaceAll(RegExp(r'\s'), '');
    if (compact.isEmpty) return '';
    return utf8.decode(base64.decode(compact));
  }

  Future<void> _writeBase64(String path, String content) async {
    final payload = base64.encode(utf8.encode(content));
    await ssh.run(
      'echo ${SshService.quote(payload)} | base64 -d > '
      '${SshService.quote(path)}',
    );
  }

  Future<void> _backup(String path) async {
    await ssh.run(
      'cp -p ${SshService.quote(path)} '
      '${SshService.quote('$path.serversaku.bak')} 2>/dev/null || true',
    );
  }

  Map<String, String> _stringMap(Object? raw) {
    if (raw is! Map) return const {};
    return raw.map((key, value) => MapEntry('$key', '$value'));
  }

  List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return raw.map((e) => '$e').where((e) => e.isNotEmpty).toList();
  }
}
