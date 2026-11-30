import 'dart:async';
import 'dart:convert';

import 'remote_file_service.dart';
import 'ssh_service.dart';

class AiReply {
  final String text;
  final String sessionId;

  const AiReply(this.text, this.sessionId);
}

class AiModel {
  final String id;
  final String providerID;
  final String name;

  const AiModel({
    required this.id,
    required this.providerID,
    required this.name,
  });

  String get key => '$providerID/$id';
  String get label => name.isEmpty ? key : name;

  Map<String, dynamic> get ref => {'id': id, 'providerID': providerID};
}

/// Memanggil OpenCode lewat CLI `opencode api` di VPS (melalui SSH).
/// Lebih stabil daripada membuka HTTP tunnel lokal dari HP.
class OpenCodeApi {
  final SshService ssh;
  final RemoteFileService files;
  final Future<bool> Function()? reconnect;

  String? _binary;
  String? _currentSessionId;

  OpenCodeApi(this.ssh, {this.reconnect})
      : files = RemoteFileService(ssh, reconnect: reconnect);

  bool get isReady => ssh.isConnected;

  Future<String> get _bin async {
    if (_binary != null) return _binary!;
    final found = await ssh.run(
      'command -v opencode 2>/dev/null || echo /root/.opencode/bin/opencode',
    );
    _binary = found.trim().isEmpty ? '/root/.opencode/bin/opencode' : found.trim();
    return _binary!;
  }

  Future<void> prepare() async {
    final bin = await _bin;
    var portText = await ssh.run(
      "ss -tulpn 2>/dev/null | grep -i opencode | grep -oE '127\\.0\\.0\\.1:[0-9]+' | head -1 | cut -d: -f2",
    );
    if (int.tryParse(portText.trim()) == null) {
      await ssh.run(
        'nohup $bin serve --service >/root/.opencode/serve.log 2>&1 &',
      );
      for (var i = 0; i < 8; i++) {
        await Future.delayed(const Duration(seconds: 1));
        portText = await ssh.run(
          "ss -tulpn 2>/dev/null | grep -i opencode | grep -oE '127\\.0\\.0\\.1:[0-9]+' | head -1 | cut -d: -f2",
        );
        if (int.tryParse(portText.trim()) != null) break;
      }
    }
  }

  /// Hentikan lalu jalankan ulang `opencode serve`, berguna saat model
  /// kosong atau proses di VPS berhenti.
  Future<void> restartServer() async {
    final bin = await _bin;
    try {
      await ssh.run("pkill -f 'opencode serve' >/dev/null 2>&1 || true");
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 800));
    await ssh.run(
      'nohup $bin serve --service >/root/.opencode/serve.log 2>&1 &',
    );
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    await prepare();
  }

  Future<String> _api(String method, String path, {Object? body}) async {
    final bin = await _bin;
    final dataPart =
        body == null ? '' : ' -d ${SshService.quote(jsonEncode(body))}';
    final command = '$bin api $method ${SshService.quote(path)}$dataPart 2>/dev/null';

    Future<String> runOnce() async => ssh.runLong(command);

    try {
      return await runOnce();
    } catch (e) {
      final text = e.toString().toLowerCase();
      if ((text.contains('connection') ||
              text.contains('socket') ||
              text.contains('abort')) &&
          reconnect != null &&
          await reconnect!()) {
        return runOnce();
      }
      rethrow;
    }
  }

  bool _stopRequested = false;

  Future<void> interrupt() async {
    _stopRequested = true;
    final id = _currentSessionId;
    if (id == null) return;
    try {
      await _api('POST', '/api/session/$id/interrupt');
    } catch (_) {
      // Polling lokal tetap berhenti walau server gagal merespons.
    }
  }

  Map<String, dynamic> _decode(String raw) {
    final start = raw.indexOf('{');
    if (start < 0) throw StateError('Respons OpenCode bukan JSON: $raw');
    return jsonDecode(raw.substring(start)) as Map<String, dynamic>;
  }

  Future<List<AiModel>> models() async {
    final json = _decode(await _api('GET', '/api/model'));
    final data = (json['data'] as List<dynamic>? ?? [])
        .map((e) {
          final m = e as Map<String, dynamic>;
          return AiModel(
            id: m['id'] as String? ?? '',
            providerID: m['providerID'] as String? ?? '',
            name: m['name'] as String? ?? '',
          );
        })
        .where((m) => m.id.isNotEmpty && m.providerID.isNotEmpty)
        .toList();
    data.sort((a, b) => a.key.compareTo(b.key));
    return data;
  }

  static String _messageText(Map<String, dynamic> message) {
    final content = message['content'] as List<dynamic>? ?? [];
    final parts = <String>[];
    for (final part in content) {
      if (part is Map<String, dynamic> && part['type'] == 'text') {
        final value = part['text'] as String? ?? '';
        if (value.isNotEmpty) parts.add(value);
      }
    }
    return parts.join('\n');
  }

  /// Kirim prompt dan pantau balasan. [sessionId] diisi untuk melanjutkan
  /// percakapan yang sama. [onProgress] dipanggil berkala dengan teks parsial
  /// sehingga UI bisa menampilkan jawaban secara bertahap.
  Future<AiReply> chat({
    required String text,
    required AiModel model,
    String? uploadedPath,
    String? sessionId,
    void Function(String partial)? onProgress,
  }) async {
    Future<String> createSession() async {
      final created = _decode(await _api('POST', '/api/session', body: {
        'model': model.ref,
      }));
      final createdId = created['data']?['id'] as String?;
      if (createdId == null) throw StateError('Gagal membuat session OpenCode.');
      return createdId;
    }

    _stopRequested = false;
    var id = sessionId;
    var existingMax = 0;
    if (id == null || id.isEmpty) {
      id = await createSession();
    } else {
      // Session lama: catat pesan terakhir supaya polling tidak mengambil
      // jawaban lama. Kalau session sudah tidak ada, buat session baru.
      try {
        final before =
            _decode(await _api('GET', '/api/session/$id/message'));
        for (final raw in (before['data'] as List<dynamic>? ?? [])) {
          if (raw is! Map<String, dynamic>) continue;
          final time = raw['time'];
          final created =
              (time is Map<String, dynamic> ? time['created'] as num? : null)
                      ?.toInt() ??
                  0;
          if (created > existingMax) existingMax = created;
        }
      } catch (_) {
        id = await createSession();
        existingMax = 0;
      }
    }
    _currentSessionId = id;

    final fullText =
        '$text\n\nJika kamu membuat file sebagai hasil, simpan di '
        '/root/serversaku_outputs/ dan sebutkan namanya di jawaban.';
    final body = <String, dynamic>{'text': fullText};
    if (uploadedPath != null && uploadedPath.isNotEmpty) {
      body['files'] = [
        {'uri': 'file://$uploadedPath'},
      ];
    }
    try {
      await _api('POST', '/api/session/$id/prompt', body: body);
    } catch (_) {
      body.remove('files');
      body['text'] = '$fullText\n\nFile: $uploadedPath';
      await _api('POST', '/api/session/$id/prompt', body: body);
    }

    final deadline = DateTime.now().add(const Duration(minutes: 4));
    var lastPartial = '';
    while (DateTime.now().isBefore(deadline)) {
      if (_stopRequested) {
        _currentSessionId = null;
        _stopRequested = false;
        return AiReply(
          lastPartial.isEmpty ? 'Diberhentikan.' : lastPartial,
          id,
        );
      }
      await Future.delayed(const Duration(milliseconds: 1200));
      final result = _decode(await _api('GET', '/api/session/$id/message'));
      final messages =
          (result['data'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      for (final message in messages.reversed) {
        if (message['type'] != 'assistant') continue;
        final time = message['time'];
        final created =
            (time is Map<String, dynamic> ? time['created'] as num? : null)
                    ?.toInt() ??
                0;
        if (created > 0 && created <= existingMax) continue;
        final error = message['error'];
        if (error != null) {
          _currentSessionId = null;
          return AiReply('OpenCode error: ${error['message'] ?? error}', id);
        }
        final current = _messageText(message);
        if (current.isNotEmpty && current != lastPartial) {
          lastPartial = current;
          onProgress?.call(current);
        }
        if (message['finish'] != null) {
          _currentSessionId = null;
          if (current.isNotEmpty) return AiReply(current, id);
        }
      }
    }
    _currentSessionId = null;
    throw TimeoutException('OpenCode tidak merespons dalam 4 menit.');
  }

  void dispose() {}
}
