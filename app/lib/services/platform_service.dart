import 'package:flutter/services.dart';

import '../data/models.dart';

/// Jembatan ke kode Android native: foreground service dan home-screen widget.
class PlatformService {
  static const _channel = MethodChannel('id.apps.serversaku/platform');

  /// Warna aksen sistem (Material You, Android 12+) sebagai ARGB int.
  static Future<int?> systemAccentColor() async {
    try {
      return await _channel.invokeMethod<int>('systemAccent');
    } catch (_) {
      return null;
    }
  }

  static Future<void> startBackground() async {
    try {
      await _channel.invokeMethod<void>('startForeground');
    } catch (_) {}
  }

  static Future<void> stopBackground() async {
    try {
      await _channel.invokeMethod<void>('stopForeground');
    } catch (_) {}
  }

  /// Kirim ringkasan terakhir ke widget. Widget tetap menampilkan data ini
  /// walau aplikasi sedang tertutup.
  static Future<void> updateWidget({
    required String name,
    required String host,
    required bool online,
    ServerMetrics? metrics,
    String? updatedAt,
    int? updatedAtEpoch,
    int backupHour = 2,
    int backupMinute = 30,
  }) async {
    try {
      await _channel.invokeMethod<void>('updateWidget', {
        'name': name,
        'host': host,
        'online': online,
        'cpu': metrics?.cpuPercent.round() ?? 0,
        'mem': metrics?.memPercent.round() ?? 0,
        'disk': metrics?.diskPercent.round() ?? 0,
        'uptime': metrics?.uptime ?? '—',
        'updatedAt': updatedAt ?? '',
        'updatedAtEpoch': updatedAtEpoch ?? DateTime.now().millisecondsSinceEpoch,
        'nextBackup': _nextBackupMillis(backupHour, backupMinute),
      });
    } catch (_) {}
  }

  /// Backup harian memakai jam yang dipilih di Setelan (default 02:30).
  static int _nextBackupMillis(int hour, int minute) {
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, now.day, hour, minute);
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    return next.millisecondsSinceEpoch;
  }
}
