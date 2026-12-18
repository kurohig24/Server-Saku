import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../data/ai_ops_models.dart';

class McpClientException implements Exception {
  final String message;
  const McpClientException(this.message);

  @override
  String toString() => message;
}

/// Klien MCP Streamable HTTP ringan tanpa dependensi tambahan.
/// Mendukung `initialize`, `tools/list`, dan `tools/call` langsung dari
/// perangkat untuk server remote yang bisa dijangkau dari HP.
class McpHttpClient {
  final String url;
  final Map<String, String> headers;
  final Duration timeout;

  final HttpClient _http = HttpClient();
  int _nextId = 1;
  String? _sessionId;
  String _protocolVersion = '2025-06-18';
  bool _initialized = false;

  McpHttpClient({
    required this.url,
    this.headers = const {},
    this.timeout = const Duration(seconds: 30),
  });

  bool get isInitialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) return;
    final result = await _jsonRpc('initialize', {
      'protocolVersion': _protocolVersion,
      'capabilities': <String, dynamic>{},
      'clientInfo': {'name': 'ServerSaku', 'version': '1.17.0'},
    });
    final negotiated = result['protocolVersion'];
    if (negotiated is String && negotiated.isNotEmpty) {
      _protocolVersion = negotiated;
    }
    // Notifikasi initialized tidak butuh balasan; sebagian server
    // mengembalikan 202 tanpa body.
    try {
      await _post({
        'jsonrpc': '2.0',
        'method': 'notifications/initialized',
      }, expectResponse: false);
    } catch (_) {
      // Tidak fatal untuk server yang tidak mewajibkan notifikasi.
    }
    _initialized = true;
  }

  Future<List<McpToolInfo>> listTools() async {
    await initialize();
    final tools = <McpToolInfo>[];
    String? cursor;
    for (var page = 0; page < 20; page++) {
      final result = await _jsonRpc('tools/list', {
        'cursor': ?cursor,
      });
      final rawTools = result['tools'];
      if (rawTools is List) {
        for (final raw in rawTools) {
          if (raw is Map) {
            tools.add(
              McpToolInfo.fromJson(
                raw.map((k, v) => MapEntry('$k', v)),
              ),
            );
          }
        }
      }
      final next = result['nextCursor'];
      if (next is! String || next.isEmpty) break;
      cursor = next;
    }
    return tools;
  }

  Future<McpCallResult> callTool(
    String name, [
    Map<String, dynamic> arguments = const {},
  ]) async {
    await initialize();
    final result = await _jsonRpc('tools/call', {
      'name': name,
      'arguments': arguments,
    });
    final isError = result['isError'] == true;
    final content = result['content'];
    final parts = <String>[];
    if (content is List) {
      for (final item in content) {
        if (item is! Map) continue;
        final type = item['type'];
        if (type == 'text') {
          final text = item['text'];
          if (text != null) parts.add('$text');
        } else if (type == 'resource') {
          final resource = item['resource'];
          if (resource is Map && resource['text'] != null) {
            parts.add('${resource['text']}');
          }
        } else if (type == 'image') {
          parts.add('[gambar ${item['mimeType'] ?? 'image'}]');
        } else {
          parts.add(jsonEncode(item));
        }
      }
    }
    if (parts.isEmpty && result['structuredContent'] != null) {
      parts.add(jsonEncode(result['structuredContent']));
    }
    return McpCallResult(
      isError: isError,
      text: parts.isEmpty ? jsonEncode(result) : parts.join('\n'),
    );
  }

  Future<Map<String, dynamic>> _jsonRpc(
    String method,
    Map<String, dynamic> params,
  ) async {
    final id = _nextId++;
    final response = await _post({
      'jsonrpc': '2.0',
      'id': id,
      'method': method,
      'params': params,
    }, expectResponse: true);
    if (response == null) {
      throw McpClientException('Server tidak mengirim balasan untuk $method.');
    }
    final error = response['error'];
    if (error is Map) {
      final message = error['message']?.toString() ?? 'Kesalahan MCP';
      final code = error['code'];
      throw McpClientException(
        code == null ? message : '$message (kode $code)',
      );
    }
    final result = response['result'];
    if (result is Map) {
      return result.map((k, v) => MapEntry('$k', v));
    }
    return <String, dynamic>{'value': result};
  }

  Future<Map<String, dynamic>?> _post(
    Map<String, dynamic> payload, {
    required bool expectResponse,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme) {
      throw const McpClientException('URL server MCP tidak valid.');
    }
    final client = _http;
    try {
      final req = await client.postUrl(uri).timeout(timeout);
      req.headers.set('Content-Type', 'application/json');
      req.headers.set('Accept', 'application/json, text/event-stream');
      req.headers.set('MCP-Protocol-Version', _protocolVersion);
      if (_sessionId != null) {
        req.headers.set('Mcp-Session-Id', _sessionId!);
      }
      headers.forEach((key, value) {
        if (key.trim().isNotEmpty) req.headers.set(key.trim(), value);
      });
      req.write(jsonEncode(payload));
      final response = await req.close().timeout(timeout);
      final sid = response.headers.value('mcp-session-id');
      if (sid != null && sid.isNotEmpty) _sessionId = sid;
      final contentType = response.headers.contentType?.mimeType ?? '';
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);
      if (!expectResponse && response.statusCode >= 200 &&
          response.statusCode < 300) {
        return null;
      }
      if (response.statusCode >= 400) {
        final snippet = body.trim();
        throw McpClientException(
          'HTTP ${response.statusCode}'
          '${snippet.isEmpty ? '' : ': ${_short(snippet)}'}',
        );
      }
      if (contentType == 'text/event-stream' ||
          body.trimLeft().startsWith('event:') ||
          body.trimLeft().startsWith('data:')) {
        return _pickSseResponse(body, payload['id']);
      }
      if (body.trim().isEmpty) {
        if (!expectResponse) return null;
        throw const McpClientException('Balasan MCP kosong.');
      }
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry('$k', v));
      }
      throw const McpClientException('Format balasan MCP tidak dikenal.');
    } on McpClientException {
      rethrow;
    } on TimeoutException {
      throw McpClientException(
        'Waktu koneksi habis (${timeout.inSeconds} dtk).',
      );
    } on SocketException catch (e) {
      throw McpClientException('Tidak bisa terhubung: ${e.message}');
    } on HandshakeException catch (e) {
      throw McpClientException('TLS gagal: ${e.message}');
    } on FormatException {
      throw const McpClientException('Balasan server bukan JSON yang valid.');
    } catch (e) {
      throw McpClientException('Gagal memanggil MCP: $e');
    }
  }

  Map<String, dynamic>? _pickSseResponse(String body, Object? id) {
    Map<String, dynamic>? fallback;
    final data = StringBuffer();
    void flush() {
      final text = data.toString().trim();
      data.clear();
      if (text.isEmpty) return;
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          final map = decoded.map((k, v) => MapEntry('$k', v));
          if (id != null && map['id'] == id) {
            fallback = map;
          } else if (fallback == null &&
              (map.containsKey('result') || map.containsKey('error'))) {
            fallback = map;
          }
        }
      } catch (_) {
        // Abaikan event yang bukan JSON.
      }
    }

    for (final rawLine in body.split('\n')) {
      final line = rawLine.trimRight();
      if (line.isEmpty) {
        flush();
        if (fallback != null) break;
        continue;
      }
      if (line.startsWith('data:')) {
        final value = line.substring(5).trimLeft();
        if (data.isNotEmpty) data.write('\n');
        data.write(value);
      }
    }
    if (data.isNotEmpty) flush();
    return fallback;
  }

  String _short(String text) {
    final oneLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return oneLine.length <= 180 ? oneLine : '${oneLine.substring(0, 177)}…';
  }

  void close() {
    _http.close(force: true);
  }
}
