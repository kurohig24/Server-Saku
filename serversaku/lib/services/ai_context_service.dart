import 'dart:async';

import '../core/format.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'ai_toolkit.dart';

/// Masa berlaku sertifikat SSL yang terbaca dari server.
class AiCertExpiry {
  final String domain;
  final DateTime? expiry;
  final int? daysLeft;

  const AiCertExpiry({required this.domain, this.expiry, this.daysLeft});
}

class _LiveFacts {
  final DateTime at;
  final ServerMetrics? metrics;
  final Map<String, String> statuses;
  final List<AiCertExpiry> certs;
  final String logs;

  const _LiveFacts({
    required this.at,
    this.metrics,
    this.statuses = const {},
    this.certs = const [],
    this.logs = '',
  });
}

/// Membangun ringkasan konteks server untuk disisipkan ke prompt AI.
/// Sengaja ringkas: fakta yang tersedia lokal + probe live read-only
/// (metrik, status layanan, masa berlaku SSL, log terakhir) dengan cache
/// singkat supaya chat tidak lambat.
abstract final class AiServerContext {
  static const _cacheTtl = Duration(seconds: 20);
  static final Map<String, _LiveFacts> _cache = {};

  static const _certCommand = r'''
for d in /etc/letsencrypt/live/*; do
  [ -d "$d" ] || continue
  [ -f "$d/cert.pem" ] || continue
  name=$(basename "$d")
  end=$(openssl x509 -enddate -noout -in "$d/cert.pem" 2>/dev/null | cut -d= -f2-)
  [ -n "$end" ] && printf '%s|%s\n' "$name" "$end"
done
''';

  static Future<String> build(AppState state, {String note = ''}) async {
    final profile = state.profile;
    if (profile == null) return '';
    final facts = await _facts(state, note: note);
    final lines = <String>[
      'Konteks server (otomatis, data lokal & live read-only; '
          'jangan tampilkan ulang kecuali perlu):',
      ...facts,
      'Gunakan konteks ini untuk menjawab, tetapi jangan mengarang metrik, '
          'status, atau log yang tidak tercantum.',
    ];
    return AiRedactor.redact(lines.join('\n')).text;
  }

  static Future<String> buildReport(AppState state) async {
    if (state.profile == null) {
      return 'Belum terhubung ke server.';
    }
    final note = await _loadNote(state);
    final facts = await _facts(state, note: note);
    final now = DateTime.now();
    final stamp =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';
    final lines = <String>['## Laporan server', '- Dibuat: $stamp', ...facts];
    return AiRedactor.redact(lines.join('\n')).text;
  }

  static Future<String> _loadNote(AppState state) async {
    final key = state.serverKey;
    if (key == null) return '';
    try {
      return (await state.store.loadServerNote(key)).trim();
    } catch (_) {
      return '';
    }
  }

  static Future<List<String>> _facts(
    AppState state, {
    required String note,
  }) async {
    final profile = state.profile!;
    final key = state.serverKey ?? '${profile.host}:${profile.port}';
    final lines = <String>[
      '- Nama: ${profile.name}',
      '- Alamat: ${profile.host}:${profile.port} sebagai ${profile.username}',
      '- Status koneksi: ${state.isConnected ? 'terhubung' : 'terputus'}',
    ];

    final live = await _live(state, key);
    if (live.metrics != null) {
      final m = live.metrics!;
      lines.add(
        '- Metrik live (${_clock(live.at)}): '
        'CPU ${m.cpuPercent.toStringAsFixed(0)}%, '
        'RAM ${m.memPercent.toStringAsFixed(0)}% '
        '(${m.memUsedMb}/${m.memTotalMb} MB), '
        'disk ${m.diskPercent.toStringAsFixed(0)}% '
        '(${m.diskSummary}), '
        'uptime ${Fmt.uptime(m.uptime)}, '
        'load ${Fmt.load(m.load)}, '
        'IP ${m.ip}, OS ${m.os}, host ${m.hostname}.',
      );
    } else {
      try {
        final health = await state.store.loadHealth(key);
        if (health.isNotEmpty) {
          final latest = health.last;
          lines.add(
            '- Metrik terakhir tersimpan (${_time(latest.time)}): '
            'CPU ${latest.cpu.toStringAsFixed(0)}%, '
            'RAM ${latest.mem.toStringAsFixed(0)}%, '
            'disk ${latest.disk.toStringAsFixed(0)}%.',
          );
        }
      } catch (_) {
        // Konteks metrik opsional; jangan gagalkan prompt.
      }
    }

    if (state.services.isNotEmpty) {
      final statuses = <String>[];
      for (final service in state.services.take(12)) {
        final status = live.statuses[service.unit];
        statuses.add(
          status == null
              ? '${service.name} (${service.unit})'
              : '${service.name} (${service.unit})=$status',
        );
      }
      if (statuses.isNotEmpty) {
        lines.add('- Layanan: ${statuses.join(', ')}.');
      }
    } else if (live.statuses.isNotEmpty) {
      final all = live.statuses.entries
          .take(12)
          .map((entry) => '${entry.key}=${entry.value}')
          .join(', ');
      lines.add('- Layanan: $all.');
    }

    final sslLines = <String>[];
    for (final cert in live.certs.take(8)) {
      final days = cert.daysLeft;
      final until = cert.expiry == null ? '' : ' (${_date(cert.expiry!)})';
      sslLines.add(
        '- SSL ${cert.domain}: '
        '${days == null ? 'masa berlaku tidak terbaca' : 'berlaku $days hari lagi'}'
        '$until.',
      );
    }
    if (sslLines.isEmpty) {
      try {
        final domains = await state.store.loadDomains(key);
        if (domains.isNotEmpty) {
          lines.add(
            '- Domain dipantau (SSL belum terbaca live): '
            '${domains.take(10).map((d) => d.label).join(', ')}.',
          );
        }
      } catch (_) {
        // Domain opsional.
      }
    } else {
      lines.addAll(sslLines);
    }

    if (live.logs.trim().isNotEmpty) {
      lines.add('- Log server terakhir (ringkas, read-only):');
      for (final raw in live.logs.split('\n')) {
        final text = raw.trim();
        if (text.isEmpty) continue;
        lines.add('  - ${_clip(text, 180)}');
      }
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
      final events = await state.store.loadAudit();
      if (events.isNotEmpty) {
        final recent = [...events]..sort((a, b) => b.time.compareTo(a.time));
        lines.add(
          '- Audit terakhir: '
          '${recent.take(5).map((event) => '${event.action} (${_time(event.time)})').join('; ')}.',
        );
      }
    } catch (_) {
      // Audit opsional.
    }

    try {
      final alerts = await state.store.loadAlerts();
      if (alerts.isNotEmpty) {
        final recent = [...alerts]..sort((a, b) => b.time.compareTo(a.time));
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
    return lines;
  }

  static Future<_LiveFacts> _live(AppState state, String key) async {
    final cached = _cache[key];
    if (cached != null && DateTime.now().difference(cached.at) < _cacheTtl) {
      return cached;
    }
    ServerMetrics? metrics;
    Map<String, String> statuses = const {};
    var certs = const <AiCertExpiry>[];
    var logs = '';
    if (state.isConnected && state.ssh.isConnected) {
      try {
        metrics = await state.probe.metrics().timeout(
          const Duration(seconds: 8),
        );
      } catch (_) {
        metrics = null;
      }
      if (state.services.isNotEmpty) {
        try {
          statuses = await state.probe
              .serviceStatuses(state.services.take(12).toList())
              .timeout(const Duration(seconds: 6));
        } catch (_) {
          statuses = const {};
        }
      }
      try {
        String raw;
        if (state.profile?.username == 'root') {
          raw = await state.ssh
              .run(_certCommand)
              .timeout(const Duration(seconds: 6));
        } else {
          raw = await state.ssh.runSudo(
            _certCommand,
            timeout: const Duration(seconds: 6),
          );
        }
        certs = parseCertExpiries(raw);
      } catch (_) {
        certs = const [];
      }
      try {
        final rawLogs = await state.ssh
            .run(
              'journalctl -n 12 --no-pager -q 2>/dev/null '
              '|| tail -n 12 /var/log/syslog 2>/dev/null || true',
              includeStderr: true,
            )
            .timeout(const Duration(seconds: 6));
        logs = rawLogs;
      } catch (_) {
        logs = '';
      }
    }
    final facts = _LiveFacts(
      at: DateTime.now(),
      metrics: metrics,
      statuses: statuses,
      certs: certs,
      logs: logs,
    );
    _cache[key] = facts;
    return facts;
  }

  /// Parser keluaran `name|enddate` dari sertifikat Let's Encrypt.
  static List<AiCertExpiry> parseCertExpiries(String raw, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final result = <AiCertExpiry>[];
    for (final line in raw.split('\n')) {
      final text = line.trim();
      if (text.isEmpty || !text.contains('|')) continue;
      final index = text.indexOf('|');
      final domain = text.substring(0, index).trim();
      final dateText = text.substring(index + 1).trim();
      if (domain.isEmpty) continue;
      final expiry = _parseOpenSslDate(dateText);
      result.add(
        AiCertExpiry(
          domain: domain,
          expiry: expiry,
          daysLeft: expiry?.difference(reference).inDays,
        ),
      );
    }
    return result;
  }

  static DateTime? _parseOpenSslDate(String raw) {
    final match = RegExp(
      r'^([A-Za-z]{3})\s+(\d{1,2})\s+(\d{2}):(\d{2}):(\d{2})\s+(\d{4})',
    ).firstMatch(raw.trim());
    if (match == null) return null;
    const months = {
      'jan': 1,
      'feb': 2,
      'mar': 3,
      'apr': 4,
      'may': 5,
      'jun': 6,
      'jul': 7,
      'aug': 8,
      'sep': 9,
      'oct': 10,
      'nov': 11,
      'dec': 12,
    };
    final month = months[match.group(1)!.toLowerCase()];
    if (month == null) return null;
    return DateTime.utc(
      int.parse(match.group(6)!),
      month,
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      int.parse(match.group(4)!),
      int.parse(match.group(5)!),
    );
  }

  static String _clip(String text, int max) =>
      text.length > max ? '${text.substring(0, max)}…' : text;

  static String _clock(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  static String _date(DateTime value) {
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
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
          metrics =
              'CPU ${latest.cpu.toStringAsFixed(0)}%, '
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
