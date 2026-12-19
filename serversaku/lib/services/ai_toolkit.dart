import 'dart:convert';

/// Aturan keamanan lokal untuk perintah yang diusulkan AI. Berbeda dari
/// klasifikasi model: daftar ini deterministik dan tidak bisa "dibujuk".
abstract final class AiCommandGuard {
  static const highRiskPatterns = [
    'rm -rf /',
    'rm -fr /',
    'mkfs',
    'dd if=',
    'reboot',
    'shutdown',
    'halt',
    'init 0',
    'chmod -r 777 /',
    'chmod -r 777 /etc',
    'iptables -f',
    'ufw disable',
    'passwd',
    'userdel',
    'deluser',
    'curl ',
    'wget ',
    ':(){',
    'fork bomb',
  ];

  static const mediumRiskPatterns = [
    'rm ',
    'mv ',
    'cp ',
    'systemctl stop',
    'systemctl restart',
    'systemctl disable',
    'service restart',
    'service stop',
    'apt remove',
    'apt purge',
    'apt-get remove',
    'apt-get purge',
    'yum remove',
    'dnf remove',
    'kill ',
    'pkill',
    'killall',
    'chown',
    'chmod',
    'docker rm',
    'docker stop',
    'docker system prune',
    'truncate',
    '> /',
    'tee /',
    'crontab -r',
  ];

  /// Pola yang selalu diblokir sebelum konfirmasi apa pun.
  static const forbiddenPatterns = [
    'rm -rf /',
    'rm -fr /',
    'mkfs',
    'dd if=',
    ':(){',
    'fork bomb',
    '> /dev/sd',
    'mv / /dev/null',
  ];

  static String detectRisk(String command) {
    final lower = command.toLowerCase();
    final piped =
        lower.contains('| sh') ||
        lower.contains('| bash') ||
        lower.contains('|sh') ||
        lower.contains('|bash');
    for (final pattern in highRiskPatterns) {
      if ((pattern == 'curl ' || pattern == 'wget ') && !piped) continue;
      if (lower.contains(pattern)) return 'high';
    }
    for (final pattern in mediumRiskPatterns) {
      if (lower.contains(pattern)) return 'medium';
    }
    return 'low';
  }

  static int riskRank(String risk) => switch (risk) {
    'high' => 3,
    'medium' => 2,
    _ => 1,
  };

  /// Mengembalikan pola yang memblokir, atau null bila perintah boleh
  /// dilanjutkan ke tahap konfirmasi.
  static String? blockReason(
    String command, {
    Iterable<String> extraPatterns = const [],
  }) {
    final lower = command.toLowerCase().trim();
    for (final pattern in [...forbiddenPatterns, ...extraPatterns]) {
      final needle = pattern.trim().toLowerCase();
      if (needle.isEmpty) continue;
      if (lower.contains(needle)) return needle;
    }
    return null;
  }

  static bool isBlocked(
    String command, {
    Iterable<String> extraPatterns = const [],
  }) => blockReason(command, extraPatterns: extraPatterns) != null;

  /// Perintah verifikasi yang masuk akal setelah aksi selesai. Null berarti
  /// tidak ada verifikasi otomatis yang aman untuk ditebak.
  static String? verificationCommand(String command) {
    var cmd = command.trim();
    cmd = cmd.replaceFirst(RegExp(r'^(sudo|doas)\s+'), '');
    final first = cmd.split(RegExp(r'\s*(?:&&|\|\||;)\s*')).first.trim();
    if (first.isEmpty) return null;

    final sys = RegExp(
      r'^(?:systemctl|service)\s+(?:restart|start|reload|stop|enable|disable|try-restart)\s+([A-Za-z0-9_.@:\-]+)',
    ).firstMatch(first);
    if (sys != null) {
      final unit = sys.group(1)!;
      return 'systemctl is-active $unit';
    }

    if (RegExp(r'\bnginx\s+-t\b').hasMatch(first)) return 'nginx -t';

    final docker = RegExp(
      r'^docker\s+(?:restart|start|stop|kill)\s+([A-Za-z0-9_.\-]+)',
    ).firstMatch(first);
    if (docker != null) {
      final name = docker.group(1)!;
      return "docker inspect -f '{{.State.Status}}' $name";
    }
    if (RegExp(
      r'^docker\s+compose\b.*\b(?:up|restart|start|stop)\b',
    ).hasMatch(first)) {
      return 'docker compose ps';
    }

    final mkdir = RegExp(r'^mkdir\s+(?:-p\s+)?(.+)$').firstMatch(first);
    if (mkdir != null) {
      final path = mkdir
          .group(1)!
          .trim()
          .replaceAll(RegExp(r'''^["']|["']$'''), '');
      if (path.isNotEmpty && !path.contains(' ')) {
        return 'test -d "$path" && echo ok';
      }
    }

    final chmod = RegExp(r'^(?:chmod|chown)\s+.+\s+(\S+)$').firstMatch(first);
    if (chmod != null) {
      final path = chmod.group(1)!.trim();
      if (path.startsWith('/') && !path.contains(' ')) {
        return 'ls -ld "$path"';
      }
    }

    if (RegExp(
      r'^ufw\s+(?:allow|deny|delete|enable|disable)\b',
    ).hasMatch(first)) {
      return 'ufw status';
    }

    if (RegExp(
      r'^(?:apt|apt-get|dnf|yum)\s+(?:install|reinstall)\s+',
    ).hasMatch(first)) {
      final packages = first
          .replaceFirst(RegExp(r'^(?:apt|apt-get|dnf|yum)\s+\S+\s+'), '')
          .split(RegExp(r'\s+'))
          .where((e) => !e.startsWith('-'))
          .toList();
      if (packages.length == 1) return 'command -v ${packages.first}';
    }

    return null;
  }

  static bool verificationPassed(String verifyCommand, String output) {
    final text = output.trim();
    final lower = text.toLowerCase();
    if (verifyCommand.contains('is-active')) {
      return text.split('\n').first.trim() == 'active';
    }
    if (verifyCommand.contains('test -d')) return lower.contains('ok');
    if (verifyCommand.contains('docker inspect')) {
      return lower.contains('running') || lower.contains('healthy');
    }
    if (verifyCommand.contains('nginx -t')) {
      return lower.contains('successful');
    }
    if (verifyCommand.contains('ufw status')) return lower.contains('active');
    if (lower.contains('not found') ||
        lower.contains('failed') ||
        lower.contains('error') ||
        lower.contains('denied')) {
      return false;
    }
    return text.isNotEmpty;
  }
}

class AiRedaction {
  final String text;
  final int count;

  const AiRedaction(this.text, this.count);
}

/// Menyamarkan rahasia umum sebelum prompt dikirim ke agen AI.
abstract final class AiRedactor {
  static final _rules = <(RegExp, String)>[
    (
      RegExp(r'\bbearer\s+[A-Za-z0-9._\-]{12,}', caseSensitive: false),
      'Bearer •••',
    ),
    (
      RegExp(
        r'\b(password|passwd|pwd|token|secret|api[_-]?key|authorization)'
        r'\s*[:=]\s*([^\s,;]+)',
        caseSensitive: false,
      ),
      r'$1=•••',
    ),
    (
      RegExp(
        r'-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?'
        r'-----END [A-Z ]*PRIVATE KEY-----',
      ),
      '[private key disamarkan]',
    ),
    (RegExp(r'\bssh-(rsa|ed25519|dss)\s+[A-Za-z0-9+/=]{20,}'), r'ssh-$1 •••'),
    (RegExp(r'://[^/\s:@]+:[^@\s]+@'), '://•••:•••@'),
  ];

  static AiRedaction redact(String input) {
    if (input.isEmpty) return const AiRedaction('', 0);
    var text = input;
    var count = 0;
    for (final rule in _rules) {
      final matches = rule.$1.allMatches(text).toList();
      if (matches.isEmpty) continue;
      final buffer = StringBuffer();
      var last = 0;
      for (final match in matches) {
        buffer.write(text.substring(last, match.start));
        buffer.write(_expand(rule.$2, match));
        last = match.end;
        count++;
      }
      buffer.write(text.substring(last));
      text = buffer.toString();
    }
    return AiRedaction(text, count);
  }

  static String _expand(String replacement, Match match) {
    return replacement.replaceAllMapped(RegExp(r'\$(\d)'), (part) {
      final index = int.tryParse(part.group(1) ?? '') ?? 0;
      return match.group(index) ?? '';
    });
  }
}

abstract final class AiTemplatePrompt {
  static final _variable = RegExp(r'\{\{\s*([A-Za-z0-9_]+)\s*\}\}');

  static List<String> variables(String body) {
    final found = <String>[];
    for (final match in _variable.allMatches(body)) {
      final name = match.group(1)!;
      if (!found.contains(name)) found.add(name);
    }
    return found;
  }

  static String render(String body, Map<String, String> values) {
    return body.replaceAllMapped(_variable, (match) {
      final name = match.group(1)!;
      final value = values[name]?.trim() ?? '';
      return value.isEmpty ? match.group(0)! : value;
    });
  }
}

/// Ringkasan lokal untuk kompaksi sesi dan handoff antar agen.
abstract final class AiCompaction {
  static String summarize(
    List<({bool isUser, String text})> messages, {
    int keepRecent = 8,
    int maxAsks = 8,
  }) {
    if (messages.length <= keepRecent) return '';
    final old = messages.sublist(0, messages.length - keepRecent);
    final asks = <String>[];
    for (final message in old) {
      if (!message.isUser) continue;
      final text = message.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (text.isEmpty) continue;
      final clipped = text.length > 180 ? '${text.substring(0, 180)}…' : text;
      if (!asks.contains(clipped)) asks.add(clipped);
    }
    final lastAssistant = messages.reversed
        .where((m) => !m.isUser)
        .map((m) => m.text.trim())
        .firstWhere((text) => text.isNotEmpty, orElse: () => '');
    final buffer = StringBuffer('Ringkasan sesi sebelumnya:');
    if (asks.isNotEmpty) {
      buffer.writeln();
      for (final ask in asks.take(maxAsks)) {
        buffer.writeln('- $ask');
      }
    }
    if (lastAssistant.isNotEmpty) {
      final clipped = lastAssistant.length > 500
          ? '${lastAssistant.substring(0, 500)}…'
          : lastAssistant;
      buffer.writeln();
      buffer.writeln('Hasil terakhir: $clipped');
    }
    return buffer.toString().trim();
  }

  static String handoff(
    List<({bool isUser, String text})> messages, {
    int maxMessages = 10,
    int maxChars = 3600,
  }) {
    final tail = messages.length > maxMessages
        ? messages.sublist(messages.length - maxMessages)
        : messages;
    final buffer = StringBuffer(
      'Konteks percakapan dari agen sebelumnya. Lanjutkan tanpa mengulang '
      'pertanyaan yang sudah terjawab.\n',
    );
    for (final message in tail) {
      final text = message.text.trim();
      if (text.isEmpty) continue;
      final clipped = text.length > 420 ? '${text.substring(0, 420)}…' : text;
      buffer.writeln('${message.isUser ? 'User' : 'Asisten'}: $clipped');
    }
    final result = buffer.toString().trim();
    return result.length > maxChars
        ? '${result.substring(0, maxChars)}…'
        : result;
  }
}

/// Parser blok terstruktur dari jawaban AI. Semua format memakai JSON satu
/// blok agar tidak bergantung pada teks bebas.
class AiPlanStep {
  final String label;
  final String command;
  final String risk;
  final String note;

  const AiPlanStep({
    required this.label,
    required this.command,
    this.risk = 'low',
    this.note = '',
  });
}

class AiPlan {
  final String title;
  final List<AiPlanStep> steps;

  const AiPlan({required this.title, required this.steps});
}

class AiStructuredAction {
  final String kind;
  final String label;
  final String target;

  const AiStructuredAction({
    required this.kind,
    required this.label,
    this.target = '',
  });
}

class AiTableData {
  final List<String> columns;
  final List<List<String>> rows;

  const AiTableData({required this.columns, required this.rows});
}

AiPlan? parseAiPlan(String raw) {
  try {
    final decoded = jsonDecode(raw.trim());
    if (decoded is! Map<String, dynamic>) return null;
    final rawSteps = decoded['steps'];
    if (rawSteps is! List || rawSteps.isEmpty) return null;
    final steps = <AiPlanStep>[];
    for (final item in rawSteps.take(10)) {
      if (item is! Map<String, dynamic>) continue;
      final command = (item['command'] as String? ?? '').trim();
      if (command.isEmpty) continue;
      final claimed = (item['risk'] as String? ?? 'low').toLowerCase();
      final detected = AiCommandGuard.detectRisk(command);
      steps.add(
        AiPlanStep(
          label: (item['label'] as String? ?? command).trim(),
          command: command,
          risk:
              AiCommandGuard.riskRank(claimed) >
                  AiCommandGuard.riskRank(detected)
              ? claimed
              : detected,
          note: (item['note'] as String? ?? '').trim(),
        ),
      );
    }
    if (steps.isEmpty) return null;
    return AiPlan(
      title: (decoded['title'] as String? ?? 'Rencana').trim(),
      steps: steps,
    );
  } catch (_) {
    return null;
  }
}

AiStructuredAction? parseAiAction(String raw) {
  try {
    final decoded = jsonDecode(raw.trim());
    if (decoded is! Map<String, dynamic>) return null;
    final kind = (decoded['action'] as String? ?? '').toLowerCase().trim();
    if (kind.isEmpty) return null;
    final label = (decoded['label'] as String? ?? kind).trim();
    return AiStructuredAction(
      kind: kind,
      label: label,
      target: (decoded['target'] as String? ?? '').trim(),
    );
  } catch (_) {
    return null;
  }
}

AiTableData? parseAiTable(String raw) {
  try {
    final decoded = jsonDecode(raw.trim());
    if (decoded is! Map<String, dynamic>) return null;
    final rawColumns = decoded['columns'];
    final rawRows = decoded['rows'];
    if (rawColumns is! List || rawRows is! List) return null;
    final columns = rawColumns.map((e) => '$e').toList();
    if (columns.isEmpty) return null;
    final rows = <List<String>>[];
    for (final row in rawRows.take(80)) {
      if (row is! List) continue;
      rows.add(row.map((e) => '$e').toList());
    }
    return AiTableData(columns: columns, rows: rows);
  } catch (_) {
    return null;
  }
}
