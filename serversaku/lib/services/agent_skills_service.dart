import 'dart:convert';

import '../data/ai_ops_models.dart';
import 'ssh_service.dart';

/// Mengelola skill agen (`SKILL.md`) dan dokumen instruksi (`AGENTS.md`,
/// `SOUL.md`) langsung di VPS lewat SSH.
class AgentSkillsService {
  final SshService ssh;

  AgentSkillsService(this.ssh);

  String? _home;

  Future<String> _homeDir() async {
    if (_home != null) return _home!;
    final out = (await ssh.run(r'echo "$HOME"')).trim();
    final value = out.isEmpty ? '/root' : out.split('\n').first.trim();
    _home = value;
    _cachedHome = value;
    return value;
  }

  static String prettyPath(String path) {
    final home = _cachedHome;
    if (home != null && home.isNotEmpty && path.startsWith(home)) {
      return '~${path.substring(home.length)}';
    }
    return path;
  }

  static String? _cachedHome;

  /// Akar direktori skill yang dipindai untuk tiap agen.
  Future<Map<String, List<String>>> _roots() async {
    final home = await _homeDir();
    _cachedHome = home;
    return {
      'opencode': [
        '$home/.config/opencode/skills',
        '$home/.opencode/skills',
      ],
      'hermes': ['$home/.hermes/skills'],
    };
  }

  Future<List<AgentSkillInfo>> listSkills() async {
    final roots = await _roots();
    final result = <AgentSkillInfo>[];
    final seen = <String>{};
    for (final entry in roots.entries) {
      for (final root in entry.value) {
        final files = await _listSkillFiles(root);
        for (final file in files) {
          if (!seen.add(file)) continue;
          final raw = await _readText(file);
          if (raw == null) continue;
          final meta = _parseFrontmatter(raw);
          final dirName = file.split('/').length >= 2
              ? file.split('/')[file.split('/').length - 2]
              : '';
          final name = meta['name']?.trim().isNotEmpty == true
              ? meta['name']!.trim()
              : dirName;
          result.add(
            AgentSkillInfo(
              path: file,
              name: name.isEmpty ? 'skill' : name,
              description: meta['description']?.trim() ?? '',
              agent: entry.key,
              size: utf8.encode(raw).length,
            ),
          );
        }
      }
    }
    result.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return result;
  }

  Future<List<String>> _listSkillFiles(String root) async {
    final path = SshService.quote(root);
    final command =
        'if [ -d $path ]; then '
        'find $path -maxdepth 3 -name SKILL.md -type f 2>/dev/null | head -150; '
        'fi';
    try {
      final out = await ssh.run(command);
      return out
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<AgentDocFile>> listDocs() async {
    final home = await _homeDir();
    _cachedHome = home;
    final docs = <AgentDocFile>[
      AgentDocFile(
        path: '$home/.config/opencode/AGENTS.md',
        label: 'AGENTS.md · OpenCode',
        agent: 'opencode',
      ),
      AgentDocFile(
        path: '$home/.hermes/SOUL.md',
        label: 'SOUL.md · Hermes',
        agent: 'hermes',
      ),
      AgentDocFile(
        path: '$home/.hermes/memories/MEMORY.md',
        label: 'MEMORY.md · Hermes',
        agent: 'hermes',
      ),
      AgentDocFile(
        path: '$home/.hermes/memories/USER.md',
        label: 'USER.md · Hermes',
        agent: 'hermes',
      ),
    ];
    final result = <AgentDocFile>[];
    for (final doc in docs) {
      final content = await _readText(doc.path);
      result.add(
        AgentDocFile(
          path: doc.path,
          label: doc.label,
          agent: doc.agent,
          content: content ?? '',
          exists: content != null,
        ),
      );
    }
    return result;
  }

  Future<void> saveDoc(AgentDocFile doc, String content) async {
    final path = SshService.quote(doc.path);
    final dir = SshService.quote(doc.path.substring(0, doc.path.lastIndexOf('/')));
    final payload = base64.encode(utf8.encode(content));
    final backup = SshService.quote('${doc.path}.serversaku.bak');
    final command =
        'mkdir -p $dir && '
        'if [ -f $path ]; then cp -p $path $backup 2>/dev/null || true; fi; '
        'echo ${SshService.quote(payload)} | base64 -d > $path';
    await ssh.run(command);
  }

  Future<AgentSkillInfo> createSkill({
    required String agent,
    required String name,
    required String description,
    required String body,
  }) async {
    final home = await _homeDir();
    final slug = _slugify(name);
    if (slug.isEmpty) {
      throw StateError('Nama skill tidak valid.');
    }
    final root = agent == 'hermes'
        ? '$home/.hermes/skills'
        : '$home/.config/opencode/skills';
    final path = '$root/$slug/SKILL.md';
    final display = name.trim().isEmpty ? slug : name.trim();
    final safeDescription = description.trim().replaceAll('\n', ' ');
    final content =
        '---\n'
        'name: $display\n'
        'description: $safeDescription\n'
        '---\n\n'
        '${body.trim()}\n';
    final dir = SshService.quote('$root/$slug');
    final file = SshService.quote(path);
    final payload = base64.encode(utf8.encode(content));
    await ssh.run(
      'mkdir -p $dir && echo ${SshService.quote(payload)} | base64 -d > $file',
    );
    return AgentSkillInfo(
      path: path,
      name: display,
      description: safeDescription,
      agent: agent,
      size: utf8.encode(content).length,
    );
  }

  Future<String> readSkillContent(AgentSkillInfo skill) async {
    return await _readText(skill.path) ?? '';
  }

  Future<void> saveSkillContent(AgentSkillInfo skill, String content) async {
    final file = SshService.quote(skill.path);
    final dir = skill.path.substring(0, skill.path.lastIndexOf('/'));
    final backup = SshService.quote('${skill.path}.serversaku.bak');
    final payload = base64.encode(utf8.encode(content));
    await ssh.run(
      'mkdir -p ${SshService.quote(dir)} && '
      'if [ -f $file ]; then cp -p $file $backup 2>/dev/null || true; fi; '
      'echo ${SshService.quote(payload)} | base64 -d > $file',
    );
  }

  Future<void> deleteSkill(AgentSkillInfo skill) async {
    if (!skill.path.contains('/skills/')) {
      throw StateError('Path skill tidak aman untuk dihapus.');
    }
    final dir = skill.path.substring(0, skill.path.lastIndexOf('/'));
    await ssh.run('rm -rf -- ${SshService.quote(dir)}');
  }

  Future<String?> _readText(String absolutePath) async {
    final quoted = SshService.quote(absolutePath);
    final out = await ssh.run(
      'if [ -f $quoted ]; then base64 < $quoted | tr -d "\\n"; else echo __MISSING__; fi',
    );
    final compact = out.trim();
    if (compact.isEmpty || compact == '__MISSING__') return null;
    try {
      return utf8.decode(base64.decode(compact));
    } catch (_) {
      return null;
    }
  }

  static String _slugify(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  /// Parser frontmatter YAML sederhana (cukup untuk `name`/`description`).
  static Map<String, String> _parseFrontmatter(String raw) {
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    if (lines.isEmpty || lines.first.trim() != '---') return const {};
    final result = <String, String>{};
    String? currentKey;
    final buffer = <String>[];
    void flush() {
      if (currentKey == null) return;
      result[currentKey!] = buffer.join(' ').trim();
      buffer.clear();
      currentKey = null;
    }

    for (var i = 1; i < lines.length; i++) {
      final line = lines[i];
      if (line.trim() == '---') break;
      if (line.trim().isEmpty) continue;
      final isIndented = line.startsWith(' ') || line.startsWith('\t');
      if (isIndented && currentKey != null) {
        buffer.add(line.trim());
        continue;
      }
      final colon = line.indexOf(':');
      if (colon < 0) continue;
      flush();
      final key = line.substring(0, colon).trim().toLowerCase();
      var value = line.substring(colon + 1).trim();
      if (value == '>' || value == '|' || value == '>-' || value == '|-') {
        currentKey = key;
        continue;
      }
      if (value.length >= 2 &&
          ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
      }
      result[key] = value;
    }
    flush();
    return result;
  }
}
