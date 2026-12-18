import 'dart:convert';

import '../data/ai_ops_models.dart';

/// Utilitas murni untuk membaca/menulis konfigurasi MCP OpenCode.
/// Dipisah dari service SSH supaya mudah diuji tanpa server.
abstract final class McpConfigParser {
  /// Buang komentar `//` dan `/* */` dari JSONC tanpa menyentuh isi string.
  static String stripComments(String source) {
    final out = StringBuffer();
    var inString = false;
    var escaped = false;
    var inLine = false;
    var inBlock = false;
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      final next = i + 1 < source.length ? source[i + 1] : '';
      if (inLine) {
        if (ch == '\n') {
          inLine = false;
          out.write(ch);
        }
        continue;
      }
      if (inBlock) {
        if (ch == '*' && next == '/') {
          inBlock = false;
          i++;
        }
        continue;
      }
      if (inString) {
        out.write(ch);
        if (escaped) {
          escaped = false;
        } else if (ch == '\\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
        out.write(ch);
        continue;
      }
      if (ch == '/' && next == '/') {
        inLine = true;
        i++;
        continue;
      }
      if (ch == '/' && next == '*') {
        inBlock = true;
        i++;
        continue;
      }
      out.write(ch);
    }
    return out.toString();
  }

  /// Hapus koma sebelum `}` atau `]` (trailing comma JSONC).
  static String stripTrailingCommas(String source) {
    final out = StringBuffer();
    var inString = false;
    var escaped = false;
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (inString) {
        out.write(ch);
        if (escaped) {
          escaped = false;
        } else if (ch == '\\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
        out.write(ch);
        continue;
      }
      if (ch == ',') {
        var j = i + 1;
        while (j < source.length && _isWhitespace(source[j])) {
          j++;
        }
        if (j < source.length && (source[j] == '}' || source[j] == ']')) {
          continue;
        }
      }
      out.write(ch);
    }
    return out.toString();
  }

  static bool _isWhitespace(String ch) =>
      ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t';

  static Map<String, dynamic> decode(String raw) {
    final cleaned = stripTrailingCommas(stripComments(raw));
    final decoded = jsonDecode(cleaned);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Konfigurasi OpenCode bukan objek JSON.');
    }
    return decoded;
  }

  static String encode(Map<String, dynamic> data) =>
      const JsonEncoder.withIndent('  ').convert(data);

  static Map<String, dynamic> _dynamicMap(Map source) {
    final result = <String, dynamic>{};
    source.forEach((key, value) => result['$key'] = value);
    return result;
  }

  /// Ambil salinan map server dari bentuk V2 (`mcp.servers`) atau V1
  /// (`mcp.<name>`). Dipakai untuk pembacaan.
  static Map<String, dynamic> serverMap(Map<String, dynamic> config) {
    final mcp = config['mcp'];
    if (mcp is Map) {
      final servers = mcp['servers'];
      if (servers is Map) return _dynamicMap(servers);
      if (mcp.isNotEmpty) return _dynamicMap(mcp);
    }
    return <String, dynamic>{};
  }

  /// Apakah konfigurasi memakai bentuk V2 (`mcp.servers`).
  static bool usesV2(Map<String, dynamic> config) {
    final mcp = config['mcp'];
    return mcp is Map && mcp['servers'] is Map;
  }

  /// Ambil map server sebagai referensi yang bisa diubah dan pastikan
  /// seluruh map perantara bertipe `Map<String, dynamic>`.
  static Map<String, dynamic> ensureServerMap(Map<String, dynamic> config) {
    final rawMcp = config['mcp'];
    if (rawMcp is Map) {
      final mcp = _dynamicMap(rawMcp);
      config['mcp'] = mcp;
      final rawServers = mcp['servers'];
      if (rawServers is Map) {
        final servers = _dynamicMap(rawServers);
        mcp['servers'] = servers;
        return servers;
      }
      // MCP V1: entri server berada langsung di bawah `mcp`.
      if (mcp.isNotEmpty) return mcp;
      final servers = <String, dynamic>{};
      mcp['servers'] = servers;
      return servers;
    }
    final servers = <String, dynamic>{};
    config['mcp'] = <String, dynamic>{'servers': servers};
    return servers;
  }

  static List<McpServerConfig> parseServers(Map<String, dynamic> config) {
    final map = serverMap(config);
    final result = <McpServerConfig>[];
    for (final entry in map.entries) {
      final value = entry.value;
      if (value is! Map) continue;
      result.add(_fromJson(entry.key, value));
    }
    result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result;
  }

  static McpServerConfig _fromJson(String name, Map value) {
    final type = value['type']?.toString();
    final rawCommand = value['command'];
    final commandParts = <String>[];
    if (rawCommand is List) {
      commandParts.addAll(rawCommand.map((e) => '$e'));
    } else if (rawCommand is String && rawCommand.trim().isNotEmpty) {
      commandParts.addAll(splitCommandLine(rawCommand));
    }
    final url = value['url']?.toString() ?? '';
    final isRemote = type == 'remote' || (url.isNotEmpty && commandParts.isEmpty);
    final envRaw = value['environment'] ?? value['env'];
    final headersRaw = value['headers'];
    final tools = value['tools'];
    return McpServerConfig(
      name: name,
      source: 'opencode',
      transport: isRemote ? McpTransport.remote : McpTransport.local,
      command: commandParts.isEmpty ? '' : commandParts.first,
      args: commandParts.length <= 1
          ? const []
          : commandParts.sublist(1),
      env: _stringMap(envRaw),
      url: url,
      headers: _stringMap(headersRaw),
      enabled: value['enabled'] != false,
      includeTools: tools is Map ? _stringList(tools['include']) : const [],
      excludeTools: tools is Map ? _stringList(tools['exclude']) : const [],
    );
  }

  static Map<String, String> _stringMap(Object? raw) {
    if (raw is! Map) return const {};
    return raw.map((key, value) => MapEntry('$key', '$value'));
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return raw.map((e) => '$e').where((e) => e.isNotEmpty).toList();
  }

  static Map<String, dynamic> toJson(McpServerConfig server) {
    final map = <String, dynamic>{
      'type': server.isRemote ? 'remote' : 'local',
      'enabled': server.enabled,
    };
    if (server.isRemote) {
      map['url'] = server.url.trim();
      if (server.headers.isNotEmpty) map['headers'] = server.headers;
    } else {
      map['command'] = [
        if (server.command.trim().isNotEmpty) server.command.trim(),
        ...server.args.where((a) => a.trim().isNotEmpty),
      ];
      if (server.env.isNotEmpty) map['environment'] = server.env;
    }
    if (server.includeTools.isNotEmpty || server.excludeTools.isNotEmpty) {
      map['tools'] = {
        if (server.includeTools.isNotEmpty) 'include': server.includeTools,
        if (server.excludeTools.isNotEmpty) 'exclude': server.excludeTools,
      };
    }
    return map;
  }

  /// Tambah/ubah server tanpa menghapus kunci lain yang sudah ada.
  static Map<String, dynamic> upsert(
    Map<String, dynamic> config,
    McpServerConfig server,
  ) {
    final servers = ensureServerMap(config);
    final previous = servers[server.name];
    final merged = <String, dynamic>{};
    if (previous is Map) {
      merged.addAll(previous.map((k, v) => MapEntry('$k', v)));
    }
    merged.addAll(toJson(server));
    servers[server.name] = merged;
    return config;
  }

  static Map<String, dynamic> remove(
    Map<String, dynamic> config,
    String name,
  ) {
    final servers = ensureServerMap(config);
    servers.remove(name);
    return config;
  }

  static Map<String, dynamic> setEnabled(
    Map<String, dynamic> config,
    String name,
    bool enabled,
  ) {
    final servers = ensureServerMap(config);
    final previous = servers[name];
    if (previous is Map) {
      final merged = _dynamicMap(previous);
      merged['enabled'] = enabled;
      servers[name] = merged;
    }
    return config;
  }

  /// Pecah baris perintah sederhana dengan dukungan tanda kutip.
  static List<String> splitCommandLine(String line) {
    final result = <String>[];
    final buffer = StringBuffer();
    String? quote;
    var escaped = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (escaped) {
        buffer.write(ch);
        escaped = false;
        continue;
      }
      if (ch == '\\') {
        escaped = true;
        continue;
      }
      if (quote != null) {
        if (ch == quote) {
          quote = null;
        } else {
          buffer.write(ch);
        }
        continue;
      }
      if (ch == '"' || ch == "'") {
        quote = ch;
        continue;
      }
      if (ch == ' ' || ch == '\t' || ch == '\n') {
        if (buffer.isNotEmpty) {
          result.add(buffer.toString());
          buffer.clear();
        }
        continue;
      }
      buffer.write(ch);
    }
    if (buffer.isNotEmpty) result.add(buffer.toString());
    return result;
  }

  /// Format argumen untuk ditampilkan/diedit sebagai satu baris.
  static String joinCommandLine(String command, List<String> args) {
    return [if (command.trim().isNotEmpty) command.trim(), ...args]
        .map(quoteArg)
        .join(' ');
  }

  static String quoteArg(String value) {
    if (value.isEmpty) return '""';
    if (!value.contains(RegExp(r'''[\s"']'''))) return value;
    return '"${value.replaceAll('"', r'\"')}"';
  }
}
