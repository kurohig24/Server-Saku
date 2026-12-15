import '../state/app_state.dart';
import 'ai_toolkit.dart';

/// Membangun ringkasan konteks server untuk disisipkan ke prompt AI.
/// Sengaja ringkas: hanya fakta yang tersedia lokal, tanpa perintah baru.
abstract final class AiServerContext {
  static Future<String> build(AppState state, {String note = ''}) async {
    final profile = state.profile;
    if (profile == null) return '';
    final key = state.serverKey ?? '${profile.host}:${profile.port}';
    final lines = <String>[
      'Konteks server (otomatis, jangan tampilkan ulang kecuali perlu):',
      '- Nama: ${profile.name}',
      '- Alamat: ${profile.host}:${profile.port} sebagai ${profile.username}',
      '- Status koneksi: ${state.isConnected ? 'terhubung' : 'terputus'}',
    ];

    try {
      final health = await state.store.loadHealth(key);
      if (health.isNotEmpty) {
        final latest = health.last;
        lines.add(
          '- Metrik terakhir (${_time(latest.time)}): '
          'CPU ${latest.cpu.toStringAsFixed(0)}%, '
          'RAM ${latest.mem.toStringAsFixed(0)}%, '
          'disk ${latest.disk.toStringAsFixed(0)}%.',
        );
      }
    } catch (_) {
      // Konteks metrik opsional; jangan gagalkan prompt.
    }

    final services = state.services
        .take(12)
        .map((service) => '${service.name} (${service.unit})')
        .toList();
    if (services.isNotEmpty) {
      lines.add('- Layanan terdeteksi: ${services.join(', ')}.');
    }

    final webApps = state.webApps
        .take(10)
        .map((app) => app.url)
        .where((url) => url.trim().isNotEmpty)
        .toList();
    if (webApps.isNotEmpty) {
      lines.add('- Web app/domain: ${webApps.join(', ')}.');
    }

    try {
      final alerts = await state.store.loadAlerts();
      if (alerts.isNotEmpty) {
        final recent = [...alerts]
          ..sort((a, b) => b.time.compareTo(a.time));
        lines.add(
          '- Alert terakhir: '
          '${recent.take(5).map((alert) => alert.title).join('; ')}.',
        );
      }
    } catch (_) {
      // Riwayat alert opsional.
    }

    final muted = state.mutedServices;
    if (muted.isNotEmpty) {
      lines.add('- Layanan dibisukan: ${muted.join(', ')}.');
    }
    lines.add(
      '- Ambang alert: CPU ≥ ${state.cpuThreshold}%, '
      'disk ≥ ${state.diskThreshold}%, '
      'RAM ≥ ${state.memThreshold}%.',
    );
    final trimmedNote = note.trim();
    if (trimmedNote.isNotEmpty) {
      lines.add('- Catatan server: $trimmedNote');
    }
    lines.add(
      'Gunakan konteks ini untuk menjawab, tetapi jangan mengarang metrik '
      'atau status yang tidak tercantum.',
    );
    return AiRedactor.redact(lines.join('\n')).text;
  }

  static String _time(DateTime value) {
    final now = DateTime.now();
    final diff = now.difference(value);
    if (diff.inMinutes < 2) return 'baru saja';
    if (diff.inHours < 1) return '${diff.inMinutes} menit lalu';
    if (diff.inDays < 1) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }
}

/// Ringkasan semua VPS tersimpan untuk pertanyaan lintas server. Hanya memakai
/// data lokal, jadi tidak membuka koneksi SSH tambahan.
abstract final class AiCrossServerContext {
  static Future<String> build(AppState state) async {
    final profiles = await state.store.loadProfiles();
    if (profiles.isEmpty) return '';
    final current = state.serverKey;
    final lines = <String>[
      'Perbandingan semua VPS (data lokal, bukan real-time):',
    ];
    for (final profile in profiles.take(14)) {
      final key = '${profile.host}:${profile.port}';
      var metrics = 'belum ada metrik tersimpan';
      try {
        final health = await state.store.loadHealth(key);
        if (health.isNotEmpty) {
          final latest = health.last;
          metrics = 'CPU ${latest.cpu.toStringAsFixed(0)}%, '
              'RAM ${latest.mem.toStringAsFixed(0)}%, '
              'disk ${latest.disk.toStringAsFixed(0)}% '
              '(${AiServerContext._time(latest.time)})';
        }
      } catch (_) {
        // Metrik opsional.
      }
      lines.add(
        '- ${profile.name}${key == current ? ' (aktif)' : ''} • '
        '${profile.host}:${profile.port} • grup ${profile.group}: $metrics',
      );
    }
    lines.add(
      'Bandingkan kondisi server di atas, tandai server yang perlu perhatian, '
      'dan beri langkah aman. Jangan mengarang metrik yang tidak ada.',
    );
    return AiRedactor.redact(lines.join('\n')).text;
  }
}
