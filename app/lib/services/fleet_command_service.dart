import 'dart:math' as math;

import '../data/models.dart';
import 'runbook_service.dart';
import 'ssh_service.dart';

/// Hasil satu perintah di satu server.
class FleetResult {
  const FleetResult({required this.profile, this.step, this.error});

  final ServerProfile profile;

  /// Hasil eksekusi; null kalau koneksi gagal (lihat [error]).
  final StepResult? step;

  /// Pesan ramah kalau gagal terhubung.
  final String? error;

  bool get connected => error == null;
  bool get ok => step?.ok == true;
  String get output => step?.output ?? '';
  int? get exitCode => step?.exitCode;
}

/// Menjalankan satu perintah di banyak server. Setiap server memakai koneksi
/// SSH sendiri yang ditutup setelah selesai. Host key harus sudah dipercaya
/// (buka server itu sekali dari layar login); host key baru ditolak otomatis.
class FleetCommandService {
  const FleetCommandService();

  Future<FleetResult> runOn(
    ServerProfile profile,
    String command, {
    bool sudo = false,
  }) async {
    final ssh = SshService();
    try {
      await ssh.connect(profile, verifyHost: (_, __) async => false);
    } catch (error) {
      ssh.disconnect();
      return FleetResult(profile: profile, error: _friendly(error));
    }
    try {
      final step = await RunbookService(ssh)
          .runStep(0, RunbookStep(command, sudo: sudo));
      return FleetResult(profile: profile, step: step);
    } finally {
      ssh.disconnect();
    }
  }

  /// Jalankan di semua [profiles] dengan paling banyak [concurrency] koneksi
  /// bersamaan. [isCancelled] diperiksa sebelum tiap server dimulai; server
  /// yang sudah berjalan dibiarkan selesai.
  Future<void> runAll(
    List<ServerProfile> profiles,
    String command, {
    bool sudo = false,
    int concurrency = 3,
    bool Function()? isCancelled,
    void Function(int index)? onStart,
    void Function(int index, FleetResult result)? onDone,
  }) async {
    if (profiles.isEmpty) return;
    var next = 0;

    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() == true) return;
        final index = next++;
        if (index >= profiles.length) return;
        onStart?.call(index);
        final result = await runOn(profiles[index], command, sudo: sudo);
        onDone?.call(index, result);
      }
    }

    final workers = math.max(1, math.min(concurrency, profiles.length));
    await Future.wait([for (var i = 0; i < workers; i++) worker()]);
  }

  /// Ringkasan teks seluruh hasil, untuk disalin.
  static String report(String command, List<FleetResult?> results) {
    final buffer = StringBuffer('\$ $command\n');
    for (final result in results) {
      if (result == null) continue;
      final status = !result.connected
          ? 'GAGAL TERHUBUNG: ${result.error}'
          : result.ok
              ? 'OK'
              : 'GAGAL (exit ${result.exitCode ?? '?'})';
      buffer
        ..writeln()
        ..writeln('== ${result.profile.name} (${result.profile.address}) — $status')
        ..writeln(result.output.isEmpty ? '(tanpa output)' : result.output);
    }
    return buffer.toString().trimRight();
  }

  static String _friendly(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('host key') ||
        text.contains('hostkey') ||
        text.contains('verification')) {
      return 'Host key belum dipercaya. Buka server ini sekali dari layar login.';
    }
    if (text.contains('auth') || text.contains('password')) {
      return 'Login ditolak. Periksa kredensial.';
    }
    if (text.contains('socket') ||
        text.contains('connection') ||
        text.contains('timeout') ||
        text.contains('refused')) {
      return 'Tidak bisa terhubung.';
    }
    return '$error';
  }
}
