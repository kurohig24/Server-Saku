/// Model data untuk paket AI Ops: MCP, pemakaian model, supervisi agen,
/// skill/AGENTS.md, dan tugas agen terjadwal.
library;

enum McpTransport { local, remote }

String mcpTransportId(McpTransport transport) =>
    transport == McpTransport.remote ? 'remote' : 'local';

McpTransport mcpTransportFrom(String? value) =>
    value == 'remote' ? McpTransport.remote : McpTransport.local;

/// Satu server MCP yang terbaca dari konfigurasi OpenCode atau Hermes.
class McpServerConfig {
  final String name;
  final String source;

  /// `opencode` atau `hermes`.
  final McpTransport transport;
  final String command;
  final List<String> args;
  final Map<String, String> env;
  final String url;
  final Map<String, String> headers;
  final bool enabled;
  final List<String> includeTools;
  final List<String> excludeTools;

  const McpServerConfig({
    required this.name,
    required this.source,
    required this.transport,
    this.command = '',
    this.args = const [],
    this.env = const {},
    this.url = '',
    this.headers = const {},
    this.enabled = true,
    this.includeTools = const [],
    this.excludeTools = const [],
  });

  String get key => '$source:$name';

  bool get isRemote => transport == McpTransport.remote;

  String get summary {
    if (isRemote) return url;
    if (args.isEmpty) return command;
    return '$command ${args.join(' ')}';
  }

  McpServerConfig copyWith({
    String? name,
    String? source,
    McpTransport? transport,
    String? command,
    List<String>? args,
    Map<String, String>? env,
    String? url,
    Map<String, String>? headers,
    bool? enabled,
    List<String>? includeTools,
    List<String>? excludeTools,
  }) => McpServerConfig(
    name: name ?? this.name,
    source: source ?? this.source,
    transport: transport ?? this.transport,
    command: command ?? this.command,
    args: args ?? this.args,
    env: env ?? this.env,
    url: url ?? this.url,
    headers: headers ?? this.headers,
    enabled: enabled ?? this.enabled,
    includeTools: includeTools ?? this.includeTools,
    excludeTools: excludeTools ?? this.excludeTools,
  );
}

class McpConfigSnapshot {
  final List<McpServerConfig> servers;
  final String? opencodePath;
  final String? hermesPath;
  final bool hermesAvailable;
  final String? note;

  const McpConfigSnapshot({
    required this.servers,
    this.opencodePath,
    this.hermesPath,
    this.hermesAvailable = false,
    this.note,
  });

  List<McpServerConfig> get opencode =>
      servers.where((s) => s.source == 'opencode').toList();

  List<McpServerConfig> get hermes =>
      servers.where((s) => s.source == 'hermes').toList();
}

class McpToolInfo {
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;

  const McpToolInfo({
    required this.name,
    this.description = '',
    this.inputSchema = const {},
  });

  factory McpToolInfo.fromJson(Map<String, dynamic> json) => McpToolInfo(
    name: json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    inputSchema: json['inputSchema'] is Map<String, dynamic>
        ? json['inputSchema'] as Map<String, dynamic>
        : const {},
  );
}

class McpCallResult {
  final bool isError;
  final String text;
  final List<McpToolInfo> tools;

  const McpCallResult({
    required this.text,
    this.isError = false,
    this.tools = const [],
  });
}

/// Satu catatan pemakaian model. Token dihitung dari perkiraan karakter
/// karena API agen tidak selalu mengirim usage per pesan.
class AiUsageRecord {
  final String id;
  final DateTime time;
  final String agent;
  final String model;
  final int inputTokens;
  final int outputTokens;
  final double costUsd;
  final String? sessionId;

  const AiUsageRecord({
    required this.id,
    required this.time,
    required this.agent,
    required this.model,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.costUsd = 0,
    this.sessionId,
  });

  int get totalTokens => inputTokens + outputTokens;

  Map<String, dynamic> toJson() => {
    'id': id,
    'time': time.toIso8601String(),
    'agent': agent,
    'model': model,
    'inputTokens': inputTokens,
    'outputTokens': outputTokens,
    'costUsd': costUsd,
    'sessionId': sessionId,
  };

  factory AiUsageRecord.fromJson(Map<String, dynamic> json) => AiUsageRecord(
    id: json['id'] as String? ?? '',
    time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
    agent: json['agent'] as String? ?? 'opencode',
    model: json['model'] as String? ?? '',
    inputTokens: (json['inputTokens'] as num?)?.toInt() ?? 0,
    outputTokens: (json['outputTokens'] as num?)?.toInt() ?? 0,
    costUsd: (json['costUsd'] as num?)?.toDouble() ?? 0,
    sessionId: json['sessionId'] as String?,
  );
}

class AiUsageSummary {
  final int calls;
  final int inputTokens;
  final int outputTokens;
  final double costUsd;

  const AiUsageSummary({
    this.calls = 0,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.costUsd = 0,
  });

  int get totalTokens => inputTokens + outputTokens;

  AiUsageSummary add(AiUsageRecord record) => AiUsageSummary(
    calls: calls + 1,
    inputTokens: inputTokens + record.inputTokens,
    outputTokens: outputTokens + record.outputTokens,
    costUsd: costUsd + record.costUsd,
  );
}

/// Sesi agen yang sedang hidup di server (OpenCode API).
class AiSessionInfo {
  final String id;
  final String title;
  final String model;
  final DateTime updated;
  final String? parentId;

  const AiSessionInfo({
    required this.id,
    required this.title,
    this.model = '',
    required this.updated,
    this.parentId,
  });

  bool get isChild => parentId != null && parentId!.isNotEmpty;
}

/// Proses agen yang berjalan di VPS.
class AgentProcessInfo {
  final int pid;
  final int elapsedSeconds;
  final double cpuPercent;
  final double memPercent;
  final String command;

  const AgentProcessInfo({
    required this.pid,
    required this.elapsedSeconds,
    required this.cpuPercent,
    required this.memPercent,
    required this.command,
  });

  String get agent {
    final lower = command.toLowerCase();
    if (lower.contains('hermes')) return 'hermes';
    return 'opencode';
  }

  String get shortCommand {
    final value = command.trim();
    if (value.length <= 120) return value;
    return '${value.substring(0, 117)}…';
  }
}

class AgentSkillInfo {
  final String path;
  final String name;
  final String description;
  final String agent;
  final bool isDoc;
  final int? size;
  final DateTime? updated;

  const AgentSkillInfo({
    required this.path,
    required this.name,
    required this.agent,
    this.description = '',
    this.isDoc = false,
    this.size,
    this.updated,
  });
}

class AgentDocFile {
  final String path;
  final String label;
  final String agent;
  final String content;
  final bool exists;

  const AgentDocFile({
    required this.path,
    required this.label,
    required this.agent,
    this.content = '',
    this.exists = false,
  });
}

class ScheduledAgentTask {
  final String id;
  final String name;
  final String prompt;
  final String agent;
  final String model;
  final String cron;
  final bool enabled;
  final DateTime createdAt;
  final DateTime? lastRun;

  const ScheduledAgentTask({
    required this.id,
    required this.name,
    required this.prompt,
    required this.agent,
    required this.cron,
    this.model = '',
    this.enabled = true,
    required this.createdAt,
    this.lastRun,
  });

  ScheduledAgentTask copyWith({
    String? name,
    String? prompt,
    String? agent,
    String? model,
    String? cron,
    bool? enabled,
    DateTime? lastRun,
  }) => ScheduledAgentTask(
    id: id,
    name: name ?? this.name,
    prompt: prompt ?? this.prompt,
    agent: agent ?? this.agent,
    model: model ?? this.model,
    cron: cron ?? this.cron,
    enabled: enabled ?? this.enabled,
    createdAt: createdAt,
    lastRun: lastRun ?? this.lastRun,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'prompt': prompt,
    'agent': agent,
    'model': model,
    'cron': cron,
    'enabled': enabled,
    'createdAt': createdAt.toIso8601String(),
    'lastRun': lastRun?.toIso8601String(),
  };

  factory ScheduledAgentTask.fromJson(Map<String, dynamic> json) =>
      ScheduledAgentTask(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? 'Tugas agen',
        prompt: json['prompt'] as String? ?? '',
        agent: json['agent'] as String? ?? 'opencode',
        model: json['model'] as String? ?? '',
        cron: json['cron'] as String? ?? '0 3 * * *',
        enabled: json['enabled'] as bool? ?? true,
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        lastRun: DateTime.tryParse(json['lastRun'] as String? ?? ''),
      );
}

/// Perkiraan token dari teks. Rata-rata 4 karakter per token.
int estimateTokens(String text) {
  if (text.trim().isEmpty) return 0;
  return (text.length / 4).ceil();
}
