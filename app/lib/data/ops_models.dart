enum LogLevel { error, warning, info, debug }

extension LogLevelX on LogLevel {
  String get label => switch (this) {
        LogLevel.error => 'ERROR',
        LogLevel.warning => 'WARN',
        LogLevel.info => 'INFO',
        LogLevel.debug => 'DEBUG',
      };
}

/// Satu baris log yang sudah dibersihkan dari ANSI dan diklasifikasi.
class LogLine {
  final String raw;
  final String? timestamp;
  final LogLevel level;
  final String message;

  const LogLine({
    required this.raw,
    required this.level,
    required this.message,
    this.timestamp,
  });

  static final _ansi = RegExp(r'\x1B\[[0-9;?]*[ -/]*[@-~]');
  static final _iso = RegExp(r'^(\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}\S*)');
  static final _syslog = RegExp(r'^([A-Z][a-z]{2}\s+\d{1,2}\s+\d{2}:\d{2}:\d{2})');
  static final _error = RegExp(
    r'\b(error|err|fail(ed|ure)?|fatal|critical|panic|exception|traceback|denied|refused|timeout)\b',
    caseSensitive: false,
  );
  static final _warn = RegExp(
    r'\b(warn(ing)?|deprecated|retry|slow|degraded)\b',
    caseSensitive: false,
  );
  static final _debug = RegExp(
    r'\b(debug|trace|verbose)\b',
    caseSensitive: false,
  );

  factory LogLine.parse(String raw) {
    final clean = raw.replaceAll(_ansi, '').replaceAll('\r', '');
    final iso = _iso.firstMatch(clean);
    final syslog = iso == null ? _syslog.firstMatch(clean) : null;
    final stamp = iso?.group(1) ?? syslog?.group(1);
    var body = clean;
    if (stamp != null) {
      body = clean.substring(clean.indexOf(stamp) + stamp.length).trimLeft();
    }
    // journalctl menambahkan "hostname unit[pid]:" di depan pesan.
    final colon = body.indexOf(': ');
    if (colon > 0 && colon < 90 && body.substring(0, colon).contains(' ')) {
      body = body.substring(colon + 2);
    }
    final level = _error.hasMatch(body)
        ? LogLevel.error
        : _warn.hasMatch(body)
            ? LogLevel.warning
            : _debug.hasMatch(body)
                ? LogLevel.debug
                : LogLevel.info;
    return LogLine(
      raw: clean,
      timestamp: stamp,
      level: level,
      message: body.trim().isEmpty ? clean : body.trim(),
    );
  }
}

class DockerContainer {
  final String id;
  final String name;
  final String image;
  final String state;
  final String status;
  final String ports;
  final String runningFor;
  final String command;
  final String project;

  /// Statistik opsional dari `docker stats --no-stream`.
  final double? cpuPercent;
  final double? memPercent;
  final String memUsage;
  final String netIO;
  final String blockIO;
  final int? pids;

  const DockerContainer({
    required this.id,
    required this.name,
    required this.image,
    required this.state,
    required this.status,
    required this.ports,
    this.runningFor = '',
    this.command = '',
    this.project = '',
    this.cpuPercent,
    this.memPercent,
    this.memUsage = '',
    this.netIO = '',
    this.blockIO = '',
    this.pids,
  });

  bool get running => state.toLowerCase() == 'running';
  bool get paused => state.toLowerCase() == 'paused';

  DockerContainer withStats({
    double? cpu,
    double? mem,
    String? memUsage,
    String? netIO,
    String? blockIO,
    int? pids,
  }) =>
      DockerContainer(
        id: id,
        name: name,
        image: image,
        state: state,
        status: status,
        ports: ports,
        runningFor: runningFor,
        command: command,
        project: project,
        cpuPercent: cpu,
        memPercent: mem,
        memUsage: memUsage ?? this.memUsage,
        netIO: netIO ?? this.netIO,
        blockIO: blockIO ?? this.blockIO,
        pids: pids,
      );
}

class DockerImage {
  final String repository;
  final String tag;
  final String id;
  final String size;
  final String createdSince;

  const DockerImage({
    required this.repository,
    required this.tag,
    required this.id,
    required this.size,
    this.createdSince = '',
  });

  String get reference =>
      repository == '<none>' && tag == '<none>' ? id : '$repository:$tag';
  bool get dangling => repository == '<none>' || tag == '<none>';
}

class DockerComposeProject {
  final String name;
  final String status;
  final String configFiles;

  const DockerComposeProject({
    required this.name,
    required this.status,
    this.configFiles = '',
  });

  bool get running => status.toLowerCase().contains('running');
}

class DockerOverview {
  final bool available;
  final String? error;
  final List<DockerContainer> containers;
  final List<DockerImage> images;
  final List<DockerComposeProject> compose;

  const DockerOverview({
    required this.available,
    this.error,
    this.containers = const [],
    this.images = const [],
    this.compose = const [],
  });

  int get runningCount => containers.where((c) => c.running).length;

  bool get composeSupported => compose.isNotEmpty;
}

class ProcessInfo {
  final int pid;
  final int ppid;
  final String user;
  final double cpu;
  final double mem;
  final int rssKb;
  final String elapsed;
  final String command;

  const ProcessInfo({
    required this.pid,
    required this.ppid,
    required this.user,
    required this.cpu,
    required this.mem,
    required this.rssKb,
    required this.elapsed,
    required this.command,
  });

  String get name {
    final first = command.trim().split(RegExp(r'\s+')).first;
    final slash = first.lastIndexOf('/');
    return slash >= 0 ? first.substring(slash + 1) : first;
  }

  String get memoryText {
    final mb = rssKb / 1024;
    return mb >= 1024
        ? '${(mb / 1024).toStringAsFixed(1)} GB'
        : '${mb.toStringAsFixed(0)} MB';
  }
}

class ProcessSnapshot {
  final List<ProcessInfo> processes;
  final Set<int> protectedPids;
  final int? total;
  final String? error;

  const ProcessSnapshot({
    this.processes = const [],
    this.protectedPids = const {},
    this.total,
    this.error,
  });
}
