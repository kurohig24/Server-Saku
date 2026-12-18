import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n.dart';
import '../data/renewal_models.dart';

typedef RenewalNotifier =
    Future<void> Function(RenewalItem item, String title, String body);

/// Logika pengingat perpanjangan: menentukan item yang jatuh tempo dan
/// memastikan notifikasi hanya muncul sekali per hari per item.
class RenewalService {
  static const _notifiedPrefix = 'renewal_notified_';

  static String _dayStamp(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  static String formatDate(DateTime value) => _dayStamp(value);

  static String notificationTitle(RenewalItem item, DateTime now) {
    if (item.isExpired(now)) {
      return L10n.t('renewals.notifExpiredTitle', {'name': item.name});
    }
    return L10n.t('renewals.notifTitle', {'name': item.name});
  }

  static String notificationBody(RenewalItem item, DateTime now) {
    final days = item.daysLeft(now);
    final date = formatDate(item.dueDate);
    if (days < 0) {
      return L10n.t('renewals.notifExpiredBody', {
        'date': date,
        'days': '${-days}',
      });
    }
    if (days == 0) {
      return L10n.t('renewals.notifDueTodayBody', {'date': date});
    }
    return L10n.t('renewals.notifBody', {
      'date': date,
      'when': L10n.t('renewals.left', {'days': '$days'}),
    });
  }

  /// Tampilkan notifikasi untuk item yang sudah masuk masa pengingat.
  /// Mengembalikan jumlah notifikasi yang benar-benar dikirim.
  static Future<int> notifyDue({
    required List<RenewalItem> items,
    required RenewalNotifier notify,
    DateTime? now,
  }) async {
    if (items.isEmpty) return 0;
    final current = now ?? DateTime.now();
    final stamp = _dayStamp(current);
    final prefs = await SharedPreferences.getInstance();
    var sent = 0;
    for (final item in items) {
      if (!item.shouldNotify(current)) continue;
      final key = '$_notifiedPrefix${item.id}';
      if (prefs.getString(key) == stamp) continue;
      final title = notificationTitle(item, current);
      final body = notificationBody(item, current);
      try {
        await notify(item, title, body);
      } catch (_) {
        // Jangan tandai terkirim jika platform notifikasi gagal, supaya
        // percobaan berikutnya masih mengingatkan.
        continue;
      }
      await prefs.setString(key, stamp);
      sent++;
    }
    return sent;
  }

  /// Bersihkan penanda harian untuk item yang sudah dihapus.
  static Future<void> purgeStale(Iterable<String> activeIds) async {
    final ids = activeIds.toSet();
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().toList()) {
      if (!key.startsWith(_notifiedPrefix)) continue;
      final id = key.substring(_notifiedPrefix.length);
      if (!ids.contains(id)) await prefs.remove(key);
    }
  }
}
