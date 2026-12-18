import 'dart:async';
import 'dart:convert';

import '../data/ai_ops_models.dart';
import 'remote_file_service.dart';
import 'ssh_service.dart';

class AiReply {
  final String text;
  final String sessionId;

  const AiReply(this.text, this.sessionId);
}

/// Tahapan kerja asisten yang bisa ditampilkan langsung di bubble chat.
enum AiPhase { thinking, uploading, reading, writing, building, running }

/// Satu kejadian fase beserta detail aktivitasnya untuk log proses.
class AiPhaseEvent {
  final AiPhase phase;
  final String? tool;
  final String? detail;
  final DateTime time;

  AiPhaseEvent(this.phase, {this.tool, this.detail}) : time = DateTime.now();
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
    _binary = found.trim().isEmpty
        ? '/root/.opencode/bin/opencode'
        : found.trim();
    return _binary!;
  }

  Future<void> prepare() async {
    final bin = await _bin;
    await ssh.run('mkdir -p ~/.opencode');
    var portText = await ssh.run(
      "ss -tulpn 2>/dev/null | grep -i opencode | grep -oE '127\\.0\\.0\\.1:[0-9]+' | head -1 | cut -d: -f2",
    );
    if (int.tryParse(portText.trim()) == null) {
      await ssh.run('nohup $bin serve --service >~/.opencode/serve.log 2>&1 &');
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
    await ssh.run('nohup $bin serve --service >~/.opencode/serve.log 2>&1 &');
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    await prepare();
  }

  /// Pasang OpenCode di VPS bila belum ada, jalankan `opencode serve`, lalu
  /// verifikasi API. Dipakai tombol "Install OpenCode" di Setelan.
  Future<String> installAndConfigure() async {
    const findCmd =
        'command -v opencode 2>/dev/null || '
        '{ test -x "\$HOME/.opencode/bin/opencode" && '
        'echo "\$HOME/.opencode/bin/opencode"; } || true';
    final found = await ssh.run(findCmd, includeStderr: true);
    var bin = found.trim();
    if (bin.isEmpty) {
      final out = await ssh.runLong(
        'if command -v curl >/dev/null 2>&1; then '
        'curl -fsSL https://opencode.ai/install | bash 2>&1; '
        'elif command -v npm >/dev/null 2>&1; then '
        'npm i -g opencode-ai 2>&1; '
        'else echo "curl/npm tidak tersedia"; fi',
        timeout: const Duration(minutes: 5),
      );
      final after = await ssh.run(findCmd, includeStderr: true);
      bin = after.trim();
      if (bin.isEmpty) {
        throw StateError(
          'Gagal memasang OpenCode. Periksa koneksi internet VPS. Output: ${out.trim()}',
        );
      }
    }
    _binary = bin;
    await ssh.run('mkdir -p ~/.opencode');
    await restartServer();
    final decoded = _decode(await _api('GET', '/api/model'));
    final models = (decoded['data'] as List?)?.length ?? 0;
    return 'OpenCode siap. $models model tersedia.';
  }

  Future<String> _api(String method, String path, {Object? body}) async {
    final bin = await _bin;
    final dataPart = body == null
        ? ''
        : ' -d ${SshService.quote(jsonEncode(body))}';
    final command =
        '$bin api $method ${SshService.quote(path)}$dataPart 2>/dev/null';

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

  /// skrip stdlib di VPS untuk mengubah dokumen (pdf/docx/xlsx/pptx/odt)
  /// menjadi teks. Model jauh lebih cepat membaca .txt daripada file biner,
  /// jadi analisis tidak sampai timeout.
  static const _extractScript = r'''
import html
import os
import re
import subprocess
import sys
import zipfile

src, dst = sys.argv[1], sys.argv[2]
ext = os.path.splitext(src)[1].lower()
raw = ''
try:
    if ext == '.pdf':
        try:
            raw = subprocess.check_output(
                ['pdftotext', '-layout', src, '-'],
                stderr=subprocess.DEVNULL, timeout=90,
            ).decode('utf-8', 'ignore')
        except Exception:
            raw = open(src, 'rb').read().decode('utf-8', 'ignore')
    elif ext in ('.docx', '.xlsx', '.pptx', '.odt', '.ods', '.odp'):
        with zipfile.ZipFile(src) as z:
            names = z.namelist()
            if ext == '.docx':
                xml = z.read('word/document.xml').decode('utf-8', 'ignore')
                xml = re.sub(r'</w:p>', '\n', xml)
                xml = re.sub(r'<w:tab[^>]*/>', '\t', xml)
                xml = re.sub(r'<w:br[^>]*/>', '\n', xml)
                raw = re.sub(r'<[^>]+>', '', xml)
            elif ext == '.xlsx':
                shared = []
                if 'xl/sharedStrings.xml' in names:
                    sx = z.read('xl/sharedStrings.xml').decode('utf-8', 'ignore')
                    for si in re.findall(r'<si>(.*?)</si>', sx, re.S):
                        shared.append(''.join(re.findall(r'<t[^>]*>(.*?)</t>', si, re.S)))
                for n in sorted(x for x in names if re.match(r'xl/worksheets/sheet\d+\.xml$', x)):
                    sx = z.read(n).decode('utf-8', 'ignore')
                    raw += '\n--- %s ---\n' % n
                    for row in re.findall(r'<row[^>]*>(.*?)</row>', sx, re.S):
                        cells = []
                        for m in re.finditer(r'<c\b([^>]*)>(.*?)</c>', row, re.S):
                            attrs, body = m.group(1), m.group(2)
                            t = re.search(r't="([^"]+)"', attrs)
                            t = t.group(1) if t else ''
                            v = re.search(r'<v>(.*?)</v>', body, re.S)
                            val = v.group(1) if v else ''
                            if t == 's' and val.isdigit():
                                i = int(val)
                                val = shared[i] if i < len(shared) else val
                            elif t == 'inlineStr':
                                val = ''.join(re.findall(r'<t[^>]*>(.*?)</t>', body, re.S))
                            cells.append(val)
                        raw += '\t'.join(cells) + '\n'
            else:
                pattern = r'ppt/slides/slide\d+\.xml$' if ext == '.pptx' else r'content\.xml$'
                for n in sorted(x for x in names if re.search(pattern, x)):
                    sx = z.read(n).decode('utf-8', 'ignore')
                    raw += '\n--- %s ---\n' % n
                    raw += '\n'.join(re.findall(r'<(?:a:t|text:p)[^>]*>(.*?)</(?:a:t|text:p)>', sx, re.S))
    else:
        data = open(src, 'rb').read()
        raw = data.decode('utf-8', 'ignore')
        if not raw.strip():
            raw = data.decode('latin-1', 'ignore')
except Exception:
    raw = ''
text = html.unescape(raw).replace('\xa0', ' ')
text = re.sub(r'[ \t]+\n', '\n', text)
text = re.sub(r'\n{3,}', '\n\n', text).strip()[:200000]
open(dst, 'w', encoding='utf-8').write(text)
print(len(text))
''';

  /// Ekstrak teks dokumen agar AI tidak perlu membaca file biner (yang sering
  /// membuat respons lama/timeout). Mengembalikan path .txt bila berhasil.
  Future<String?> extractText(String remotePath) async {
    final lower = remotePath.toLowerCase();
    const supported = [
      '.pdf',
      '.doc',
      '.docx',
      '.xls',
      '.xlsx',
      '.ppt',
      '.pptx',
      '.odt',
      '.ods',
      '.odp',
      '.rtf',
      '.txt',
      '.md',
      '.csv',
      '.json',
      '.log',
    ];
    if (!supported.any(lower.endsWith)) return null;

    final script = '/root/.serversaku_extract_text.py';
    final encoded = base64.encode(utf8.encode(_extractScript));
    try {
      await ssh.run(
        'echo ${SshService.quote(encoded)} | base64 -d > ${SshService.quote(script)}',
      );
      final dot = remotePath.lastIndexOf('.');
      final target = dot > 20
          ? '${remotePath.substring(0, dot)}_serversaku.txt'
          : '$remotePath.txt';
      final output = await ssh.runLong(
        'python3 ${SshService.quote(script)} '
        '${SshService.quote(remotePath)} ${SshService.quote(target)}',
        timeout: const Duration(minutes: 4),
      );
      final length =
          int.tryParse(output.trim().split(RegExp(r'\s+')).last) ?? 0;
      return length > 0 ? target : null;
    } catch (_) {
      return null;
    }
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

  static AiPhase _phaseForTool(String? tool) {
    switch (tool) {
      case 'read':
      case 'glob':
      case 'grep':
      case 'list':
      case 'webfetch':
      case 'websearch':
        return AiPhase.reading;
      case 'write':
      case 'edit':
      case 'patch':
      case 'bash':
      case 'task':
        return AiPhase.building;
      default:
        return AiPhase.building;
    }
  }

  static String _short(Object? value, [int max = 700]) {
    if (value == null) return '';
    var text = value.toString().replaceAll('\r\n', '\n').trim();
    if (text.length > max) text = '…${text.substring(text.length - max)}';
    return text;
  }

  static String? _pickInput(Object? input, List<String> keys) {
    if (input is! Map) return null;
    for (final key in keys) {
      final value = input[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  /// Ringkasan input tool: perintah bash, path file, pola grep, URL, dsb.
  static String? _toolDetail(String? tool, Object? state) {
    final input = state is Map ? state['input'] : null;
    switch (tool) {
      case 'bash':
        return _pickInput(input, const ['command']);
      case 'read':
      case 'write':
      case 'edit':
      case 'patch':
        return _pickInput(input, const ['filePath', 'path', 'file']);
      case 'grep':
        final pattern = _pickInput(input, const ['pattern']);
        final path = _pickInput(input, const ['path', 'include']);
        return [
          if (pattern != null) 'pattern: $pattern',
          if (path != null) path,
        ].join('\n');
      case 'glob':
      case 'list':
        return _pickInput(input, const ['pattern', 'path']);
      case 'webfetch':
      case 'websearch':
        return _pickInput(input, const ['url', 'query']);
    }
    if (input is Map && input.isNotEmpty) return _short(jsonEncode(input), 400);
    final title = state is Map ? state['title'] : null;
    return title is String && title.trim().isNotEmpty ? title.trim() : null;
  }

  /// Menebak tahap kerja beserta detail dari part pada pesan asisten.
  static ({AiPhase phase, String? tool, String? detail}) _phaseOf(
    Map<String, dynamic> message,
  ) {
    final content = message['content'] as List<dynamic>? ?? const [];
    var hasText = false;
    var lastText = '';
    var hasReasoning = false;
    var reasoningText = '';
    AiPhase? toolPhase;
    String? toolName;
    String? toolDetail;
    for (final part in content) {
      if (part is! Map) continue;
      final type = part['type'];
      if (type == 'tool') {
        final state = part['state'];
        final status = state is Map ? state['status'] : null;
        // Tool yang masih berjalan menang atas teks lama.
        if (status == 'running' ||
            status == 'pending' ||
            status == 'in_progress' ||
            status == null) {
          toolName = part['tool'] as String?;
          toolPhase = _phaseForTool(toolName);
          toolDetail = _toolDetail(toolName, state);
        }
      } else if (type == 'text') {
        final text = part['text'] as String? ?? '';
        if (text.trim().isNotEmpty) {
          hasText = true;
          lastText = text;
        }
      } else if (type == 'reasoning') {
        final text = part['text'] as String? ?? '';
        if (text.trim().isNotEmpty) {
          hasReasoning = true;
          reasoningText = text;
        }
      }
    }
    if (toolPhase != null) {
      return (phase: toolPhase, tool: toolName, detail: toolDetail);
    }
    if (hasText) {
      return (phase: AiPhase.writing, tool: null, detail: _short(lastText));
    }
    if (hasReasoning) {
      return (
        phase: AiPhase.thinking,
        tool: null,
        detail: _short(reasoningText),
      );
    }
    return (phase: AiPhase.thinking, tool: null, detail: null);
  }

  /// Kirim prompt dan pantau balasan. [sessionId] diisi untuk melanjutkan
  /// percakapan yang sama. [onProgress] dipanggil berkala dengan teks parsial
  /// sehingga UI bisa menampilkan jawaban secara bertahap. [onPhase] dipanggil
  /// setiap tahap kerja berubah (berpikir, membaca, menulis, membangun).
  Future<AiReply> chat({
    required String text,
    required AiModel model,
    String? uploadedPath,
    String? sessionId,
    String analyzingText = 'Menganalisis file…',
    String effortInstruction = '',
    String copilotInstruction = '',
    void Function(String partial)? onProgress,
    void Function(AiPhaseEvent event)? onPhase,
  }) async {
    Future<String> createSession() async {
      final created = _decode(
        await _api('POST', '/api/session', body: {'model': model.ref}),
      );
      final createdId = created['data']?['id'] as String?;
      if (createdId == null)
        throw StateError('Gagal membuat session OpenCode.');
      return createdId;
    }

    _stopRequested = false;
    String? lastPhaseKey;
    void emit(AiPhase phase, {String? tool, String? detail}) {
      final key = '${phase.name}|${tool ?? ''}|${detail ?? ''}';
      if (key == lastPhaseKey) return;
      lastPhaseKey = key;
      onPhase?.call(AiPhaseEvent(phase, tool: tool, detail: detail));
    }

    emit(AiPhase.thinking);
    var id = sessionId;
    var existingMax = 0;
    if (id == null || id.isEmpty) {
      id = await createSession();
    } else {
      // Session lama: catat pesan terakhir supaya polling tidak mengambil
      // jawaban lama. Kalau session sudah tidak ada, buat session baru.
      try {
        final before = _decode(await _api('GET', '/api/session/$id/message'));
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

    var attachment = uploadedPath;
    if (attachment != null && attachment.isNotEmpty) {
      emit(AiPhase.reading, detail: analyzingText);
      onProgress?.call(analyzingText);
      final extracted = await extractText(attachment);
      if (extracted != null) attachment = extracted;
      emit(AiPhase.thinking, detail: 'File siap dianalisis.');
    }

    final fileNote = attachment != null && attachment != uploadedPath
        ? '\n\nFile terlampir sudah diekstrak sebagai teks. Gunakan isinya '
              'sebagai sumber utama analisis.'
        : '';
    final instructions = [
      if (effortInstruction.trim().isNotEmpty) effortInstruction.trim(),
      if (copilotInstruction.trim().isNotEmpty) copilotInstruction.trim(),
    ].join('\n\n');
    final instructionNote = instructions.isEmpty ? '' : '\n\n$instructions';
    final fullText =
        '$text$fileNote$instructionNote\n\nJika kamu membuat file sebagai '
        'hasil, simpan di /root/serversaku_outputs/ dan sebutkan namanya '
        'di jawaban.';
    final body = <String, dynamic>{'text': fullText};
    if (attachment != null && attachment.isNotEmpty) {
      final name = attachment.split('/').last;
      body['files'] = [
        {
          'uri': 'file://$attachment',
          'name': name,
          'description': 'Isi file yang dianalisis',
        },
      ];
    }
    try {
      await _api('POST', '/api/session/$id/prompt', body: body);
    } catch (_) {
      body.remove('files');
      body['text'] = '$fullText\n\nFile: $attachment';
      await _api('POST', '/api/session/$id/prompt', body: body);
    }

    // analisis dokumen besar bisa > 4 menit; beri ruang sampai 15 menit.
    const waitMinutes = 15;
    final deadline = DateTime.now().add(const Duration(minutes: waitMinutes));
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
      final messages = (result['data'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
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
        final info = message['finish'] != null
            ? (phase: AiPhase.writing, tool: null, detail: _short(current))
            : _phaseOf(message);
        emit(info.phase, tool: info.tool, detail: info.detail);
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
    throw TimeoutException(
      'OpenCode tidak merespons dalam $waitMinutes menit. '
      'Coba lagi atau periksa koneksi VPS.',
    );
  }

  /// Daftar sesi OpenCode di VPS untuk layar Supervisi Agen.
  Future<List<AiSessionInfo>> sessions() async {
    await prepare();
    final json = _decode(await _api('GET', '/api/session'));
    final raw = json['data'];
    if (raw is! List) return const [];
    final result = <AiSessionInfo>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final id = item['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final modelRaw = item['model'];
      var model = '';
      if (modelRaw is Map) {
        final provider = modelRaw['providerID']?.toString() ?? '';
        final modelId = modelRaw['id']?.toString() ?? modelRaw['modelID']?.toString() ?? '';
        model = provider.isEmpty ? modelId : '$provider/$modelId';
      } else if (modelRaw != null) {
        model = modelRaw.toString();
      } else if (item['modelID'] != null) {
        model = item['modelID'].toString();
      }
      final time = item['time'];
      var updated = 0;
      if (time is Map) {
        updated =
            (time['updated'] as num?)?.toInt() ??
            (time['created'] as num?)?.toInt() ??
            0;
      } else if (time is num) {
        updated = time.toInt();
      }
      result.add(
        AiSessionInfo(
          id: id,
          title: (item['title'] ?? item['slug'] ?? 'Sesi').toString(),
          model: model,
          updated: updated > 0
              ? DateTime.fromMillisecondsSinceEpoch(updated)
              : DateTime.fromMillisecondsSinceEpoch(0),
          parentId: item['parentID']?.toString(),
        ),
      );
    }
    result.sort((a, b) => b.updated.compareTo(a.updated));
    return result;
  }

  /// Hentikan pengerjaan satu sesi tanpa menutup sesi.
  Future<void> interruptSession(String sessionId) async {
    await _api('POST', '/api/session/$sessionId/interrupt');
  }

  /// Hapus satu sesi OpenCode di server.
  Future<void> deleteSession(String sessionId) async {
    await _api('DELETE', '/api/session/$sessionId');
  }

  /// Jalankan perintah yang diusulkan Copilot di VPS. Memakai runLong karena
  /// perintah seperti apt/journalctl bisa memakan waktu lebih dari 25 detik.
  Future<String> runCommand(String command) async {
    final clean = command.trim();
    if (clean.isEmpty) throw StateError('Perintah kosong.');
    final output = await ssh.runLong(
      clean,
      timeout: const Duration(minutes: 8),
    );
    return output.isEmpty ? '(perintah selesai, tanpa output)' : output;
  }

  void dispose() {}
}
