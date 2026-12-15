import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/data/models.dart';
import 'package:serversaku/services/ai_toolkit.dart';

void main() {
  group('AiCommandGuard', () {
    test('klasifikasi risiko dasar', () {
      expect(AiCommandGuard.detectRisk('ls -la /var/log'), 'low');
      expect(AiCommandGuard.detectRisk('systemctl restart nginx'), 'medium');
      expect(AiCommandGuard.detectRisk('rm -rf /'), 'high');
      expect(AiCommandGuard.detectRisk('shutdown -h now'), 'high');
    });

    test('curl hanya berisiko saat dipipe ke shell', () {
      expect(AiCommandGuard.detectRisk('curl -s https://example.com'), 'low');
      expect(
        AiCommandGuard.detectRisk('curl -s https://example.com | bash'),
        'high',
      );
    });

    test('pola wajib dan pola tambahan memblokir perintah', () {
      expect(AiCommandGuard.blockReason('rm -rf /var/www'), 'rm -rf /');
      expect(
        AiCommandGuard.blockReason(
          'hapus semua',
          extraPatterns: ['hapus semua'],
        ),
        'hapus semua',
      );
      expect(AiCommandGuard.isBlocked('ls -la'), isFalse);
    });

    test('verifikasi otomatis dipilih sesuai perintah', () {
      expect(
        AiCommandGuard.verificationCommand('sudo systemctl restart nginx'),
        'systemctl is-active nginx',
      );
      expect(
        AiCommandGuard.verificationCommand('mkdir -p /srv/app'),
        'test -d "/srv/app" && echo ok',
      );
      expect(
        AiCommandGuard.verificationCommand('docker restart api'),
        "docker inspect -f '{{.State.Status}}' api",
      );
      expect(AiCommandGuard.verificationCommand('ls -la'), isNull);
    });

    test('membaca hasil verifikasi', () {
      expect(
        AiCommandGuard.verificationPassed(
          'systemctl is-active nginx',
          'active\n',
        ),
        isTrue,
      );
      expect(
        AiCommandGuard.verificationPassed(
          'systemctl is-active nginx',
          'failed\n',
        ),
        isFalse,
      );
      expect(
        AiCommandGuard.verificationPassed('nginx -t', 'syntax is ok'),
        isFalse,
      );
      expect(
        AiCommandGuard.verificationPassed('nginx -t', 'test is successful'),
        isTrue,
      );
    });
  });

  group('AiRedactor', () {
    test('menyamarkan password, token, dan bearer', () {
      final result = AiRedactor.redact(
        'password=hunter2\nTOKEN: abcdef123456\n'
        'Authorization: Bearer abcdefghijklmnop',
      );
      expect(result.count, greaterThanOrEqualTo(3));
      expect(result.text, isNot(contains('hunter2')));
      expect(result.text, isNot(contains('abcdef123456')));
      expect(result.text, isNot(contains('abcdefghijklmnop')));
      expect(result.text, contains('•••'));
    });

    test('menyamarkan private key dan kredensial URL', () {
      const key = '-----BEGIN OPENSSH PRIVATE KEY-----\n'
          'AAAAsecret\n'
          '-----END OPENSSH PRIVATE KEY-----';
      final result = AiRedactor.redact(
        '$key\nhttps://admin:rahasia@example.com/path',
      );
      expect(result.text, isNot(contains('AAAAsecret')));
      expect(result.text, isNot(contains('rahasia')));
      expect(result.count, 2);
    });

    test('teks biasa tidak berubah', () {
      final result = AiRedactor.redact('restart nginx lalu cek log');
      expect(result.text, 'restart nginx lalu cek log');
      expect(result.count, 0);
    });
  });

  group('AiTemplatePrompt', () {
    test('mendaftar variabel unik sesuai urutan', () {
      expect(
        AiTemplatePrompt.variables(
          'Cek {{server}} lalu {{ unit }} di {{server}}',
        ),
        ['server', 'unit'],
      );
    });

    test('mengganti variabel dan membiarkan yang kosong', () {
      expect(
        AiTemplatePrompt.render(
          'Cek {{server}} unit {{unit}} {{path}}',
          {'server': 'prod-1', 'unit': 'nginx'},
        ),
        'Cek prod-1 unit nginx {{path}}',
      );
    });
  });

  group('AiCompaction', () {
    test('tidak meringkas sesi pendek', () {
      expect(
        AiCompaction.summarize([
          (isUser: true, text: 'halo'),
          (isUser: false, text: 'hai'),
        ]),
        isEmpty,
      );
    });

    test('meringkas pertanyaan lama dan hasil terakhir', () {
      final messages = <({bool isUser, String text})>[
        for (var i = 0; i < 12; i++) (isUser: true, text: 'pertanyaan $i'),
        (isUser: false, text: 'jawaban terakhir'),
      ];
      final summary = AiCompaction.summarize(messages, keepRecent: 3);
      expect(summary, contains('Ringkasan sesi sebelumnya'));
      expect(summary, contains('pertanyaan 0'));
      expect(summary, contains('Hasil terakhir'));
    });

    test('handoff membatasi panjang dan menyertakan peran', () {
      final messages = [
        for (var i = 0; i < 8; i++)
          (isUser: i.isEven, text: 'pesan $i'),
      ];
      final handoff = AiCompaction.handoff(messages);
      expect(handoff, contains('Konteks percakapan'));
      expect(handoff, contains('User:'));
      expect(handoff, contains('Asisten:'));

      final long = [
        for (var i = 0; i < 20; i++)
          (isUser: i.isEven, text: 'x' * 600),
      ];
      expect(
        AiCompaction.handoff(long, maxChars: 300).length,
        lessThanOrEqualTo(301),
      );
    });
  });

  group('Parser blok terstruktur', () {
    test('rencana menaikkan risiko yang diremehkan model', () {
      final plan = parseAiPlan('''
{"title":"Perbaiki nginx","steps":[
  {"label":"Cek konfigurasi","command":"nginx -t","risk":"low"},
  {"label":"Hapus log","command":"rm -rf /var/log/nginx","risk":"low"}
]}
''');
      expect(plan, isNotNull);
      expect(plan!.steps, hasLength(2));
      expect(plan.steps.first.risk, 'low');
      expect(plan.steps.last.risk, 'high');
    });

    test('rencana tanpa perintah diabaikan', () {
      expect(parseAiPlan('{"steps":[{"label":"kosong"}]}'), isNull);
      expect(parseAiPlan('bukan json'), isNull);
    });

    test('aksi terstruktur dan tabel', () {
      final action = parseAiAction(
        '{"action":"logs","label":"Lihat log nginx","target":"nginx"}',
      );
      expect(action?.kind, 'logs');
      expect(action?.target, 'nginx');

      final table = parseAiTable(
        '{"columns":["server","disk"],"rows":[["a","80"],["b","45"]]}',
      );
      expect(table?.columns, ['server', 'disk']);
      expect(table?.rows, hasLength(2));
      expect(parseAiTable('{"rows":[]}'), isNull);
    });
  });

  group('ChatSession', () {
    test('ringkasan sesi bertahan setelah serialisasi', () {
      final session = ChatSession(
        id: '1',
        title: 'Disk penuh',
        modelKey: 'google/gemini',
        updated: DateTime(2026, 12, 10),
        summary: 'Ringkasan lama',
      );
      final restored = ChatSession.fromJson(session.toJson());
      expect(restored.summary, 'Ringkasan lama');
      expect(restored.copyWith(summary: 'Baru').summary, 'Baru');
    });
  });
}
