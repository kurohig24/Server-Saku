import 'dart:convert';

import '../data/ai_ops_models.dart';
import 'ssh_service.dart';

/// Tugas agen terjadwal disimpan lokal, lalu disinkronkan ke crontab VPS
/// memakai penanda `# serversaku-agent:<id>` supaya entri lain tidak tersentuh.
class AgentTasksService {
  final SshService ssh;

  AgentTasksService(this.ssh);

  static const marker = '# serversaku-agent:';
  static const _fields = ['menit', 'jam', 'tanggal', 'bulan', 'hari'];

  /// Validasi cron 5 kolom dan kembalikan bentuk rapi dipisah spasi.
  static String normalizeCron(String raw) {
    final parts = raw.trim().split(RegExp(r'\s+'));
    if (parts.length != 5) {
      throw const FormatException(
        'Cron harus 5 kolom: menit jam tanggal bulan hari.',
      );
    }
    for (var i = 0; i < parts.length; i++) {
      if (!RegExp(r'^[0-9A-Za-z*/,\-]+$').hasMatch(parts[i])) {
        throw FormatException('Kolom cron ${_fields[i]} tidak valid.');
      }
    }
    return parts.join(' ');
  }

  static String dailyCron(int hour, int minute) =>
      '${minute.clamp(0, 59)} ${hour.clamp(0, 23)} * * *';

  static String hourlyCron(int minute) => '${minute.clamp(0, 59)} * * * *';

  static String weeklyCron(int weekday, int hour, int minute) =>
      '${minute.clamp(0, 59)} ${hour.clamp(0, 23)} * * ${weekday.clamp(0, 6)}';

  static String safeId(String id) => id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');

  static String logPathFor(ScheduledAgentTask task, String home) =>
      '$home/.serversaku/agent-tasks/${safeId(task.id)}.log';

  static String escapeCronPercent(String command) =>
      command.replaceAll('%', r'\%');

  /// Perintah shell yang dijalankan cron untuk satu tugas.
  static String scriptFor(ScheduledAgentTask task, {required String home}) {
    final log = logPathFor(task, home);
    final dir = log.substring(0, log.lastIndexOf('/'));
    final prompt = task.prompt.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
    final quotedPrompt = SshService.quote(prompt);
    final String runner;
    if (task.agent == 'hermes') {
      runner =
          'BIN="\$(command -v hermes 2>/dev/null || true)"; '
          '[ -n "\$BIN" ] || BIN="\$HOME/.local/bin/hermes"; '
          '"\$BIN" chat --oneshot -q $quotedPrompt';
    } else {
      final model = task.model.trim();
      final modelArg = model.isEmpty ? '' : ' --model ${SshService.quote(model)}';
      runner =
          'BIN="\$(command -v opencode 2>/dev/null || true)"; '
          '[ -n "\$BIN" ] || BIN="\$HOME/.opencode/bin/opencode"; '
          '"\$BIN" run$modelArg $quotedPrompt';
    }
    return 'mkdir -p ${SshService.quote(dir)}; cd "\$HOME" && '
        '$runner >> ${SshService.quote(log)} 2>&1';
  }

  /// Baris crontab lengkap (dipakai juga oleh pengujian).
  static String cronLineFor(ScheduledAgentTask task, {required String home}) {
    final cron = normalizeCron(task.cron);
    final script = scriptFor(task, home: home);
    final pathPrefix =
        'PATH="\$HOME/.opencode/bin:\$HOME/.local/bin:/usr/local/bin:'
        '/usr/bin:/bin"; export PATH; ';
    return '${escapeCronPercent('$cron $pathPrefix$script')} '
        '$marker${safeId(task.id)}';
  }

  Future<String> homeDir() async {
    final out = (await ssh.run(r'echo "$HOME"')).trim();
    return out.isEmpty ? '/root' : out.split('\n').first.trim();
  }

  /// Tulis ulang seluruh entri milik ServerSaku di crontab.
  /// Mengembalikan jumlah tugas aktif yang terpasang.
  Future<int> sync(List<ScheduledAgentTask> tasks) async {
    final home = await homeDir();
    final current = await ssh.run(
      'crontab -l 2>/dev/null || true',
      includeStderr: false,
    );
    final kept = <String>[];
    for (final line in current.split('\n')) {
      if (line.trim().isEmpty) continue;
      if (line.contains(marker)) continue;
      kept.add(line);
    }
    var count = 0;
    for (final task in tasks) {
      if (!task.enabled || task.prompt.trim().isEmpty) continue;
      try {
        kept.add(cronLineFor(task, home: home));
        count++;
      } catch (_) {
        // Cron tidak valid: lewati, validasi sudah dilakukan di form.
      }
    }
    final content = kept.isEmpty ? '' : '${kept.join('\n')}\n';
    final payload = base64.encode(utf8.encode(content));
    await ssh.run(
      'if ! command -v crontab >/dev/null 2>&1; then '
      'echo "CRONTAB_MISSING"; exit 0; fi; '
      'echo ${SshService.quote(payload)} | base64 -d | crontab - '
      '2>&1 && echo OK',
      includeStderr: true,
    ).then((out) {
      if (out.contains('CRONTAB_MISSING')) {
        throw StateError('crontab tidak tersedia di VPS.');
      }
      if (!out.contains('OK')) {
        throw StateError(
          out.trim().isEmpty ? 'Gagal memperbarui crontab.' : out.trim(),
        );
      }
    });
    return count;
  }

  /// Jalankan tugas sekarang tanpa menunggu jadwal cron.
  Future<void> runNow(ScheduledAgentTask task) async {
    final home = await homeDir();
    final script = scriptFor(task, home: home);
    await ssh.run(
      'nohup sh -c ${SshService.quote(script)} >/dev/null 2>&1 </dev/null & '
      'echo started',
    );
  }

  /// Ambil beberapa baris terakhir log tugas (untuk pratinjau).
  Future<String> tailLog(ScheduledAgentTask task, {int lines = 80}) async {
    final home = await homeDir();
    final path = SshService.quote(logPathFor(task, home));
    final out = await ssh.run(
      'if [ -f $path ]; then tail -n $lines $path; '
      'else echo "__NO_LOG__"; fi',
    );
    return out.replaceAll('__NO_LOG__', '').trim();
  }

  Future<void> clearLog(ScheduledAgentTask task) async {
    final home = await homeDir();
    await ssh.run('rm -f ${SshService.quote(logPathFor(task, home))}');
  }
}
