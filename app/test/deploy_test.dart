import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/data/deploy_models.dart';
import 'package:serversaku/services/deploy_service.dart';

void main() {
  group('deployCatalog', () {
    test('menyediakan 10–15 aplikasi unik dengan template valid', () {
      expect(deployCatalog.length, inInclusiveRange(10, 15));
      final ids = deployCatalog.map((e) => e.id).toSet();
      expect(ids.length, deployCatalog.length);
      final ports = deployCatalog.map((e) => e.defaultPort).toSet();
      expect(ports.length, deployCatalog.length);
      for (final app in deployCatalog) {
        expect(app.id, matches(RegExp(r'^[a-z0-9][a-z0-9-]*$')));
        expect(app.name, isNotEmpty);
        expect(app.descriptionId, isNotEmpty);
        expect(app.descriptionEn, isNotEmpty);
        expect(app.defaultPort, inInclusiveRange(1, 65535));
        expect(app.composeTemplate, contains('services:'));
        expect(app.composeTemplate, contains('__PORT__:'));
        expect(app.composeTemplate, contains('restart: unless-stopped'));
        expect(
          app.composeTemplate,
          anyOf(contains('./data:'), contains('./data/')),
        );
        expect(deployAppById(app.id), same(app));
      }
      expect(deployAppById('tidak-ada'), isNull);
    });

    test('renderCompose mengganti seluruh placeholder', () {
      final secrets = DeploySecrets(
        dbPassword: 'DBPASS123',
        dbRootPassword: 'ROOTPASS456',
        adminPassword: 'ADMINPASS789',
      );
      for (final app in deployCatalog) {
        final yaml = app.renderCompose(
          port: 15432,
          domain: 'app.example.com',
          secrets: secrets,
        );
        for (final marker in [
          '__PORT__',
          '__DOMAIN__',
          '__DB_PASSWORD__',
          '__DB_ROOT_PASSWORD__',
          '__ADMIN_PASSWORD__',
        ]) {
          expect(yaml, isNot(contains(marker)));
        }
        expect(yaml, contains('15432:'));
        if (app.composeTemplate.contains('__DOMAIN__')) {
          expect(yaml, contains('app.example.com'));
        }
        if (app.usesDbPassword) {
          expect(yaml, contains('DBPASS123'));
        }
        if (app.usesAdminPassword) {
          expect(yaml, contains('ADMINPASS789'));
        }
        if (app.composeTemplate.contains('__DB_ROOT_PASSWORD__')) {
          expect(yaml, contains('ROOTPASS456'));
        }
      }
      final wordpress = deployAppById('wordpress')!;
      expect(wordpress.usesDbPassword, isTrue);
      final n8n = deployAppById('n8n')!;
      expect(n8n.usesDbPassword, isFalse);
      final local = n8n.renderCompose(port: 5678, secrets: secrets);
      expect(local, contains('localhost:5678'));
    });
  });

  group('DeployService helpers', () {
    test('generateSecrets menghasilkan sandi acak aman', () {
      final secrets = DeployService.generateSecrets(random: Random(7));
      expect(secrets.dbPassword, hasLength(20));
      expect(secrets.dbRootPassword, hasLength(20));
      expect(secrets.adminPassword, hasLength(16));
      expect(secrets.dbPassword, isNot(secrets.dbRootPassword));
      final charset = RegExp(r'^[A-Za-z0-9]+$');
      expect(charset.hasMatch(secrets.dbPassword), isTrue);
      expect(charset.hasMatch(secrets.adminPassword), isTrue);
    });

    test('parsePorts membaca daftar port unik', () {
      const output = '22\n80\n443\n443\n8080\ninvalid\n70000\n';
      expect(DeployService.parsePorts(output), {22, 80, 443, 8080});
    });

    test('parseInstalled membaca status container', () {
      const output = '''
__SAKU_APP__|n8n|1|1
__SAKU_APP__|wordpress|0|2
__SAKU_APP__|bad id!|1|1
''';
      final installed = DeployService.parseInstalled(output);
      expect(installed, hasLength(2));
      expect(installed[0].id, 'n8n');
      expect(installed[0].runningNow, isTrue);
      expect(installed[1].id, 'wordpress');
      expect(installed[1].runningNow, isFalse);
      expect(installed[1].total, 2);
      expect(installed[0].app?.name, 'n8n');
    });

    test('paths dan project name aman', () {
      expect(DeployService.appDir('n8n'), '/opt/serversaku/apps/n8n');
      expect(
        DeployService.composeFilePath('n8n'),
        '/opt/serversaku/apps/n8n/docker-compose.yml',
      );
      expect(DeployService.projectName('n8n'), 'saku-n8n');
      expect(DeployService.dataDirFor('n8n'), '/opt/serversaku/apps/n8n/data');
      expect(() => DeployService.appDir('../evil'), throwsA(isA<StateError>()));
    });

    test('suggestPort melewati port terpakai', () {
      const env = DeployEnvironment(
        dockerAvailable: true,
        composeAvailable: true,
        usedPorts: {3000, 3001, 3002},
      );
      expect(env.suggestPort(3000), 3003);
      expect(env.suggestPort(5678), 5678);
    });
  });
}
