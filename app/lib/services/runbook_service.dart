import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'ssh_service.dart';

/// Tingkat risiko sebuah perintah. Nilai `name` sama dengan yang dipakai
/// AuditService (`safe`, `warn`, `danger`).
enum RunbookRisk { safe, warn, danger }

class RunbookStep {
  const RunbookStep(this.command, {this.sudo = false});

  final String command;

  /// Jalankan lewat sudo (password dikirim via stdin oleh SshService).
  final bool sudo;

  Map<String, dynamic> toJson() => {'command': command, 'sudo': sudo};

  factory RunbookStep.fromJson(Map<String, dynamic> json) => RunbookStep(
        (json['command'] ?? '') as String,
        sudo: json['sudo'] == true,
      );
}

class Runbook {
  const Runbook({
    required this.id,
    required this.name,
    required this.steps,
    this.description = '',
    this.stopOnError = true,
    this.builtIn = false,
  });

  final String id;
  final String name;
  final String description;
  final List<RunbookStep> steps;
  final bool stopOnError;
  final bool builtIn;

  RunbookRisk get risk {
    var worst = RunbookRisk.safe;
    for (final step in steps) {
      final value = RunbookService.assess(step.command);
      if (value.index > worst.index) worst = value;
    }
    return worst;
  }

  Runbook copyWith({
    String? name,
    String? description,
    List<RunbookStep>? steps,
    bool? stopOnError,
  }) =>
      Runbook(
        id: id,
        name: name ?? this.name,
        description: description ?? this.description,
        steps: steps ?? this.steps,
        stopOnError: stopOnError ?? this.stopOnError,
        builtIn: builtIn,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'stopOnError': stopOnError,
        'steps': [for (final s in steps) s.toJson()],
      };

  factory Runbook.fromJson(Map<String, dynamic> json) => Runbook(
        id: (json['id'] ?? '') as String,
        name: (json['name'] ?? '') as String,
        description: (json['description'] ?? '') as String,
        stopOnError: json['stopOnError'] != false,
        steps: [
          for (final raw in (json['steps'] as List? ?? const []))
            RunbookStep.fromJson(Map<String, dynamic>.from(raw as Map)),
        ],
      );
}

class StepResult {
  const StepResult({
    required this.index,
    required this.output,
    required this.exitCode,
    required this.took,
  });

  final int index;
  final String output;

  /// Null kalau penanda exit code tidak ditemukan (mis. timeout).
  final int? exitCode;
  final Duration took;

  bool get ok => exitCode == 0;
}

/// Runbook: urutan perintah tersimpan yang dijalankan satu per satu lewat
/// koneksi SSH yang sudah ada. Tidak ada perintah yang jalan tanpa
/// konfirmasi di UI; penilaian risiko hanya membantu menandai.
class RunbookService {
  RunbookService(this._ssh);

  final SshService _ssh;

  static const _prefsKey = 'runbooks_v1';
  static const _marker = '__SS_EXIT:';
  static const maxOutput = 20000;
  static const stepTimeout = Duration(minutes: 10);

  static const builtIns = <Runbook>[
    Runbook(
      id: 'builtin-health',
      name: 'Cek kesehatan cepat',
      description: 'Uptime, memori, disk, dan service yang gagal.',
      builtIn: true,
      stopOnError: false,
      steps: [
        RunbookStep('uptime'),
        RunbookStep('free -h'),
        RunbookStep('df -h /'),
        RunbookStep('systemctl --failed --no-pager | head -n 20'),
      ],
    ),
    Runbook(
      id: 'builtin-update',
      name: 'Update sistem (Debian/Ubuntu)',
      description: 'apt update lalu upgrade semua paket.',
      builtIn: true,
      steps: [
        RunbookStep('apt-get update', sudo: true),
        RunbookStep('DEBIAN_FRONTEND=noninteractive apt-get -y upgrade',
            sudo: true),
      ],
    ),
    Runbook(
      id: 'builtin-clean',
      name: 'Bersihkan disk ringan',
      description: 'Hapus paket tak terpakai, cache apt, dan log lama.',
      builtIn: true,
      stopOnError: false,
      steps: [
        RunbookStep('apt-get -y autoremove', sudo: true),
        RunbookStep('apt-get clean', sudo: true),
        RunbookStep('journalctl --vacuum-time=7d', sudo: true),
        RunbookStep('df -h /'),
      ],
    ),
  ];

  static final _danger = <RegExp>[
    RegExp(r'\brm\s+(-\S+\s+)*-\S*[rR]'),
    RegExp(r'\bmkfs(\.\w+)?\b'),
    RegExp(r'\bdd\b[^\n]*\bof=/dev/'),
    RegExp(r'>\s*/dev/(sd|nvme|vd|xvd)'),
    RegExp(r'\b(shutdown|poweroff|halt)\b'),
    RegExp(r':\(\)\s*\{'),
    RegExp(r'\bchmod\s+-R\s+0?777\s+/(\s|$)'),
    RegExp(r'\b(wipefs|shred|fdisk|parted)\b'),
  ];

  static final _warn = <RegExp>[
    RegExp(r'\breboot\b'),
    RegExp(r'\bsystemctl\s+(stop|disable|mask|restart|reload)\b'),
    RegExp(
        r'\b(apt|apt-get|yum|dnf)\s+(\S+\s+)*(remove|purge|erase|autoremove)\b'),
    RegExp(r'\bdocker\s+(\S+\s+)*(rm|rmi|prune|down|kill|stop)\b'),
    RegExp(r'\b(kill|killall|pkill)\b'),
    RegExp(r'(curl|wget)[^\n|]*\|\s*(sudo\s+)?(ba)?sh\b'),
    RegExp(r'\b(ufw|iptables)\b'),
    RegExp(r'\bgit\s+(reset\s+--hard|clean)\b'),
  ];

  /// Penilaian sederhana berbasis pola. Bukan jaminan keamanan; user tetap
  /// harus membaca perintah di dialog konfirmasi.
  static RunbookRisk assess(String command) {
    for (final pattern in _danger) {
      if (pattern.hasMatch(command)) return RunbookRisk.danger;
    }
    for (final pattern in _warn) {
      if (pattern.hasMatch(command)) return RunbookRisk.warn;
    }
    return RunbookRisk.safe;
  }

  /// Ubah teks (satu perintah per baris) menjadi langkah. Baris kosong dan
  /// komentar (`#`) diabaikan; awalan `sudo ` diubah menjadi flag sudo.
  static List<RunbookStep> parseSteps(String text) {
    final steps = <RunbookStep>[];
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line.startsWith('sudo ')) {
        final rest = line.substring(5).trim();
        if (rest.isNotEmpty) steps.add(RunbookStep(rest, sudo: true));
      } else {
        steps.add(RunbookStep(line));
      }
    }
    return steps;
  }

  /// Kebalikan [parseSteps], dipakai saat mengedit.
  static String stepsToText(List<RunbookStep> steps) =>
      steps.map((s) => s.sudo ? 'sudo ${s.command}' : s.command).join('\n');

  static Future<List<Runbook>> loadCustom() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw) as List;
      return [
        for (final item in list)
          Runbook.fromJson(Map<String, dynamic>.from(item as Map)),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> saveCustom(List<Runbook> runbooks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode([for (final r in runbooks) r.toJson()]),
    );
  }

  static String newId() => 'rb-${DateTime.now().microsecondsSinceEpoch}';

  /// Jalankan satu langkah dan kembalikan hasilnya (tidak pernah melempar).
  Future<StepResult> runStep(int index, RunbookStep step) async {
    final watch = Stopwatch()..start();
    // Grup `{ ...; }` supaya stderr ikut tertangkap dan `$?` adalah exit code
    // perintah terakhir; baris baru sebelum `}` mengamankan komentar `#`.
    final script =
        '{\n${step.command}\n} 2>&1\nprintf "\\n$_marker%s" "\$?"';
    try {
      final raw = step.sudo
          ? await _ssh.runSudo(script, timeout: stepTimeout)
          : await _ssh.runLong(
              'bash -c ${SshService.quote(script)}',
              timeout: stepTimeout,
            );
      watch.stop();
      final at = raw.lastIndexOf(_marker);
      if (at < 0) {
        return StepResult(
          index: index,
          output: _clip(raw),
          exitCode: null,
          took: watch.elapsed,
        );
      }
      final code = int.tryParse(raw.substring(at + _marker.length).trim());
      return StepResult(
        index: index,
        output: _clip(raw.substring(0, at).trimRight()),
        exitCode: code,
        took: watch.elapsed,
      );
    } catch (error) {
      watch.stop();
      return StepResult(
        index: index,
        output: '$error',
        exitCode: null,
        took: watch.elapsed,
      );
    }
  }

  static String _clip(String text) => text.length <= maxOutput
      ? text
      : '… (dipotong)\n${text.substring(text.length - maxOutput)}';
}
