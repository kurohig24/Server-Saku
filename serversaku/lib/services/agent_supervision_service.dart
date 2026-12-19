import '../data/ai_ops_models.dart';
import 'opencode_api.dart';
import 'ssh_service.dart';

/// Pengawasan agen di VPS: proses yang sedang berjalan dan sesi OpenCode.
class AgentSupervisionService {
  final SshService ssh;
  final OpenCodeApi openCode;

  AgentSupervisionService(this.ssh, this.openCode);

  /// Daftar proses `opencode` / `hermes` yang sedang hidup.
  Future<List<AgentProcessInfo>> processes() async {
    const command = r'''
ps -eo pid=,etimes=,pcpu=,pmem=,args= 2>/dev/null | \
grep -Ei '[o]pencode|[h]ermes' | grep -v '[g]rep' || true
''';
    final out = await ssh.run(command);
    final result = <AgentProcessInfo>[];
    final pattern = RegExp(r'^\s*(\d+)\s+(\d+)\s+([\d.]+)\s+([\d.]+)\s+(.*)$');
    for (final line in out.split('\n')) {
      final match = pattern.firstMatch(line);
      if (match == null) continue;
      final commandText = match.group(5)?.trim() ?? '';
      // Abaikan shell pembungkus perintah ini sendiri.
      if (commandText.contains('ps -eo pid=')) continue;
      result.add(
        AgentProcessInfo(
          pid: int.tryParse(match.group(1) ?? '') ?? 0,
          elapsedSeconds: int.tryParse(match.group(2) ?? '') ?? 0,
          cpuPercent: double.tryParse(match.group(3) ?? '') ?? 0,
          memPercent: double.tryParse(match.group(4) ?? '') ?? 0,
          command: commandText,
        ),
      );
    }
    result.sort((a, b) => b.cpuPercent.compareTo(a.cpuPercent));
    return result;
  }

  /// Hentikan proses agen. Default SIGTERM, [force] memakai SIGKILL.
  Future<void> killProcess(int pid, {bool force = false}) async {
    if (pid <= 1) throw StateError('PID tidak valid.');
    final signal = force ? '-9' : '-15';
    final out = await ssh.run(
      'kill $signal $pid 2>&1 || true; sleep 0.3; '
      'if kill -0 $pid 2>/dev/null; then echo AKTIF; else echo BERHENTI; fi',
      includeStderr: true,
    );
    if (out.contains('AKTIF') && !force) {
      throw StateError('Proses $pid masih hidup. Coba hentikan paksa.');
    }
  }

  Future<List<AiSessionInfo>> sessions() => openCode.sessions();

  Future<void> interruptSession(String id) => openCode.interruptSession(id);

  Future<void> deleteSession(String id) => openCode.deleteSession(id);

  /// Format detik menjadi ringkasan umur proses, mis. `2j 15m`.
  static String formatElapsed(int seconds) {
    if (seconds < 60) return '${seconds}dtk';
    final minutes = seconds ~/ 60;
    if (minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final remMinutes = minutes % 60;
    if (hours < 24) {
      return remMinutes == 0 ? '${hours}j' : '${hours}j ${remMinutes}m';
    }
    final days = hours ~/ 24;
    final remHours = hours % 24;
    return remHours == 0 ? '${days}h' : '${days}h ${remHours}j';
  }
}
