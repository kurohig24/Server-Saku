import 'dart:math' as math;

import '../data/models.dart';

/// Helper format ringan supaya layar tidak menumpuk logika parsing.
/// Pesan error ramah pengguna: buang prefix internal Dart seperti
/// `Bad state: ` atau `FormatException: `.
String errText(Object error) {
  var text = error is StateError ? error.message : error.toString();
  text = text.replaceFirst(
    RegExp(r'^(Bad state|Exception|FormatException): '),
    '',
  );
  return text.trim();
}

abstract final class Fmt {
  static const _daysId = [
    'SENIN',
    'SELASA',
    'RABU',
    'KAMIS',
    'JUMAT',
    'SABTU',
    'MINGGU',
  ];
  static const _daysEn = [
    'MONDAY',
    'TUESDAY',
    'WEDNESDAY',
    'THURSDAY',
    'FRIDAY',
    'SATURDAY',
    'SUNDAY',
  ];
  static const _monthsId = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MEI',
    'JUN',
    'JUL',
    'AGU',
    'SEP',
    'OKT',
    'NOV',
    'DES',
  ];
  static const _monthsEn = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  /// "SABTU · 16 DES 2026"
  static String headerDate(DateTime now, {bool english = false}) {
    final days = english ? _daysEn : _daysId;
    final months = english ? _monthsEn : _monthsId;
    final day = days[(now.weekday - 1) % 7];
    return '$day · ${now.day} ${months[now.month - 1]} ${now.year}';
  }

  /// Baca uptime dari `/proc/uptime` (detik), `uptime -p`, atau `uptime`.
  static int? uptimeSeconds(String raw) {
    final text = raw.trim();
    if (text.isEmpty || text == '—') return null;
    // "/proc/uptime" berisi dua angka: "<uptime detik> <idle detik>".
    final proc = RegExp(
      r'^(\d+(?:\.\d+)?)(?:\s+\d+(?:\.\d+)?)?$',
    ).firstMatch(text);
    if (proc != null) {
      final seconds = double.tryParse(proc.group(1)!);
      return seconds == null ? null : seconds.floor();
    }
    const units = <String, int>{
      'week': 604800,
      'weeks': 604800,
      'minggu': 604800,
      'day': 86400,
      'days': 86400,
      'hari': 86400,
      'hour': 3600,
      'hours': 3600,
      'jam': 3600,
      'minute': 60,
      'minutes': 60,
      'menit': 60,
      'min': 60,
      'mins': 60,
      'second': 1,
      'seconds': 1,
      'detik': 1,
    };
    var total = 0;
    var found = false;
    for (final match in RegExp(
      r'(\d+)\s*(weeks?|minggu|days?|hari|hours?|jam|minutes?|menit|mins?|seconds?|detik)\b',
      caseSensitive: false,
    ).allMatches(text)) {
      final value = int.tryParse(match.group(1)!) ?? 0;
      final unit = match.group(2)!.toLowerCase();
      final multiplier = units[unit];
      if (multiplier == null) continue;
      total += value * multiplier;
      found = true;
    }
    if (found) return total;
    final plain = int.tryParse(text.split(RegExp(r'\s+')).first);
    return plain;
  }

  /// Format uptime dari angka detik, dipakai untuk uptime live di dashboard.
  static String formatUptime(int seconds, {bool english = false}) {
    final safe = seconds < 0 ? 0 : seconds;
    final days = safe ~/ 86400;
    final hours = (safe % 86400) ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    if (days > 0) {
      if (hours > 0) {
        return english ? '${days}d ${hours}h' : '$days hari $hours jam';
      }
      return english ? '${days}d' : '$days hari';
    }
    if (hours > 0) {
      if (minutes > 0) {
        return english ? '${hours}h ${minutes}m' : '$hours jam $minutes mnt';
      }
      return english ? '${hours}h' : '$hours jam';
    }
    if (minutes > 0) return english ? '${minutes}m' : '$minutes mnt';
    return english ? '<1m' : '<1 mnt';
  }

  /// "up 41 days, 3 hours" / "123456.78 900.00" → "41 hari 3 jam".
  static String uptime(String raw, {bool english = false}) {
    final text = raw.trim();
    if (text.isEmpty || text == '—') return '—';
    final seconds = uptimeSeconds(text);
    if (seconds == null) return text;
    return formatUptime(seconds, english: english);
  }

  /// Ambil angka load 1 menit pertama dari "0.42, 0.38, 0.31".
  static String load(String raw) {
    final text = raw.trim();
    if (text.isEmpty || text == '—') return '—';
    final clean = text.replaceAll(',', ' ').trim();
    final first = clean.split(RegExp(r'\s+')).first;
    final value = double.tryParse(first);
    return value == null ? first : value.toStringAsFixed(2);
  }

  /// df -h: "… 96G 68G 24G 71% /" → ("96G", "68G").
  static (String, String)? disk(String raw) {
    final match = RegExp(
      r'(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\d+)%',
    ).firstMatch(raw);
    if (match == null) return null;
    return (match.group(2)!, match.group(3)!);
  }

  /// Skor 0–100 dari metrik dan layanan yang aktif.
  static int health(ServerMetrics m, int active, int total) {
    var score = 100.0;
    if (m.cpuPercent > 90) {
      score -= 15;
    } else if (m.cpuPercent > 75) {
      score -= 8;
    }
    if (m.memPercent > 90) {
      score -= 12;
    } else if (m.memPercent > 80) {
      score -= 6;
    }
    if (m.diskPercent > 90) {
      score -= 15;
    } else if (m.diskPercent > 80) {
      score -= 8;
    }
    final down = math.max(0, total - active);
    score -= down * 12;
    return score.round().clamp(25, 100);
  }
}
