import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/core/format.dart';
import 'package:serversaku/services/ai_context_service.dart';
import 'package:serversaku/services/ai_slash_commands.dart';

void main() {
  group('Fmt uptime', () {
    test('membaca /proc/uptime dalam detik', () {
      expect(Fmt.uptimeSeconds('123456.78 900.00'), 123456);
      expect(Fmt.uptime('123456.78 900.00'), '1 hari 10 jam');
      expect(Fmt.uptime('123456.78 900.00', english: true), '1d 10h');
    });

    test('membaca uptime -p dalam bahasa Inggris dan Indonesia', () {
      final expected = (41 * 86400) + (3 * 3600);
      expect(Fmt.uptimeSeconds('up 41 days, 3 hours'), expected);
      expect(Fmt.uptimeSeconds('up 3 hours, 15 minutes'), 11700);
      expect(Fmt.uptimeSeconds('up 2 weeks, 1 day'), 15 * 86400);
      expect(Fmt.uptimeSeconds('41 hari 3 jam'), expected);
      expect(Fmt.uptime('up 41 days, 3 hours'), '41 hari 3 jam');
    });

    test('format durasi tetap ramah untuk nilai kecil dan negatif', () {
      expect(Fmt.formatUptime(0), '<1 mnt');
      expect(Fmt.formatUptime(0, english: true), '<1m');
      expect(Fmt.formatUptime(45), '<1 mnt');
      expect(Fmt.formatUptime(60), '1 mnt');
      expect(Fmt.formatUptime(3660), '1 jam 1 mnt');
      expect(Fmt.formatUptime(90000, english: true), '1d 1h');
      expect(Fmt.formatUptime(-5), '<1 mnt');
      expect(Fmt.uptime('—'), '—');
      expect(Fmt.uptime(''), '—');
    });

    test('teks tak dikenal dikembalikan apa adanya', () {
      expect(Fmt.uptime('tidak diketahui'), 'tidak diketahui');
    });
  });

  group('AiSlashCommands', () {
    test('mengurai perintah dan argumen', () {
      final disk = AiSlashCommands.parse('/cek-disk');
      expect(disk?.name, AiSlashCommands.cekDisk);
      expect(disk?.trimmedArg, isEmpty);

      final log = AiSlashCommands.parse('/lihat-log  nginx ');
      expect(log?.name, AiSlashCommands.lihatLog);
      expect(log?.trimmedArg, 'nginx');
      expect(log?.raw, '/lihat-log  nginx');

      expect(AiSlashCommands.parse('/restart-nginx')?.name, 'restart-nginx');
      expect(AiSlashCommands.parse('/laporan')?.name, 'laporan');
    });

    test('alias dan pencarian definisi', () {
      expect(AiSlashCommands.parse('/help')?.name, AiSlashCommands.bantuan);
      expect(AiSlashCommands.parse('/reload-nginx')?.name, 'restart-nginx');
      expect(AiSlashCommands.find('NGAKADA'), isNull);
      expect(AiSlashCommands.isKnown('log'), isTrue);
      expect(AiSlashCommands.isKnown('tidak-tahu'), isFalse);
    });

    test('membedakan slash command dari path file', () {
      expect(AiSlashCommands.looksLikeSlash('/cek-disk'), isTrue);
      expect(AiSlashCommands.looksLikeSlash('/lihat-log nginx'), isTrue);
      expect(AiSlashCommands.parse('/etc/nginx/nginx.conf'), isNull);
      expect(AiSlashCommands.looksLikeSlash('/etc/nginx'), isFalse);
      expect(AiSlashCommands.looksLikeSlash('cek-disk'), isFalse);
      expect(AiSlashCommands.parse('/'), isNull);
    });

    test('saran autocomplete mengikuti prefix', () {
      expect(
        AiSlashCommands.suggest('/c').map((c) => c.name),
        contains(AiSlashCommands.cekDisk),
      );
      expect(
        AiSlashCommands.suggest('/li').map((c) => c.name),
        contains(AiSlashCommands.lihatLog),
      );
      expect(
        AiSlashCommands.suggest('/').map((c) => c.name),
        containsAll([
          AiSlashCommands.cekDisk,
          AiSlashCommands.restartNginx,
          AiSlashCommands.lihatLog,
          AiSlashCommands.laporan,
          AiSlashCommands.bantuan,
        ]),
      );
      expect(AiSlashCommands.suggest('/lihat-log nginx'), isEmpty);
      expect(AiSlashCommands.suggest('halo'), isEmpty);
    });

    test('validasi unit layanan dan perintah aman', () {
      expect(AiSlashCommands.safeUnit('nginx'), 'nginx');
      expect(AiSlashCommands.safeUnit('my-app@1.service'), 'my-app@1.service');
      expect(AiSlashCommands.safeUnit('nginx; rm -rf /'), isNull);
      expect(AiSlashCommands.safeUnit('  '), isNull);

      expect(AiSlashCommands.diskCommand, contains('df -h'));
      expect(AiSlashCommands.diskCommand, contains('du -xh'));
      final log = AiSlashCommands.logCommand('nginx.service');
      expect(log, contains('journalctl -u nginx.service -n 80'));
      expect(log, contains('/var/log/nginx/error.log'));
      expect(log, contains('/var/log/syslog'));

      final hostile = AiSlashCommands.logCommand("bad'; rm -rf /");
      expect(hostile, isNot(contains('; rm -rf /;')));
      expect(hostile, contains("'bad'\\''; rm -rf /'"));
    });
  });

  group('AiServerContext.parseCertExpiries', () {
    test('membaca domain dan tanggal OpenSSL', () {
      final now = DateTime.utc(2026, 12, 1, 12, 34, 56);
      final parsed = AiServerContext.parseCertExpiries(
        'example.com|Dec  5 12:34:56 2027 GMT\n'
        'api.example.com|not a date\n'
        'tanpa-pemisah\n',
        now: now,
      );
      expect(parsed, hasLength(2));
      expect(parsed[0].domain, 'example.com');
      expect(parsed[0].expiry, DateTime.utc(2027, 12, 5, 12, 34, 56));
      expect(parsed[0].daysLeft, 369);
      expect(parsed[1].domain, 'api.example.com');
      expect(parsed[1].expiry, isNull);
      expect(parsed[1].daysLeft, isNull);
    });

    test('mengabaikan baris kosong dan domain kosong', () {
      final parsed = AiServerContext.parseCertExpiries(
        '\n  \n|Jan  1 00:00:00 2027 GMT\nvalid.test|Jan  1 00:00:00 2027 GMT\n',
        now: DateTime.utc(2026, 1, 1),
      );
      expect(parsed, hasLength(1));
      expect(parsed.single.domain, 'valid.test');
      expect(parsed.single.daysLeft, 365);
    });
  });
}
