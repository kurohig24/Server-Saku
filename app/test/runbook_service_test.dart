import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/services/runbook_service.dart';

void main() {
  group('RunbookService.parseSteps', () {
    test('mengabaikan baris kosong dan komentar', () {
      final steps = RunbookService.parseSteps('# catatan\n\nuptime\n  df -h  \n');
      expect(steps.map((s) => s.command), ['uptime', 'df -h']);
      expect(steps.every((s) => !s.sudo), isTrue);
    });

    test('awalan sudo menjadi flag', () {
      final steps = RunbookService.parseSteps('sudo systemctl restart app');
      expect(steps.single.sudo, isTrue);
      expect(steps.single.command, 'systemctl restart app');
    });

    test('stepsToText membalik parseSteps', () {
      const text = 'uptime\nsudo apt-get update';
      expect(
        RunbookService.stepsToText(RunbookService.parseSteps(text)),
        text,
      );
    });
  });

  group('RunbookService.assess', () {
    test('perintah baca saja dianggap aman', () {
      expect(RunbookService.assess('df -h /'), RunbookRisk.safe);
      expect(RunbookService.assess('git pull --ff-only'), RunbookRisk.safe);
    });

    test('restart dan hapus paket diberi peringatan', () {
      expect(RunbookService.assess('systemctl restart nginx'),
          RunbookRisk.warn);
      expect(RunbookService.assess('apt-get -y autoremove'), RunbookRisk.warn);
      expect(RunbookService.assess('docker system prune -f'), RunbookRisk.warn);
    });

    test('perintah merusak ditandai berbahaya', () {
      expect(RunbookService.assess('rm -rf /var/www/old'), RunbookRisk.danger);
      expect(RunbookService.assess('mkfs.ext4 /dev/sdb1'), RunbookRisk.danger);
      expect(RunbookService.assess('shutdown -h now'), RunbookRisk.danger);
    });
  });

  test('risiko runbook mengikuti langkah terburuk', () {
    final rb = Runbook(
      id: 'x',
      name: 'x',
      steps: RunbookService.parseSteps('uptime\nrm -rf /tmp/build'),
    );
    expect(rb.risk, RunbookRisk.danger);
  });
}
