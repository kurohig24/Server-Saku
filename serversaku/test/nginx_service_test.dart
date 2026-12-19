import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/services/database_service.dart';
import 'package:serversaku/services/nginx_service.dart';

void main() {
  group('NginxService.parseSites', () {
    test('membaca vhost proxy yang aktif beserta domain dan port', () {
      const output = '''
__SAKU_FILE__|1|/etc/nginx/sites-available/app
    listen 80;
    listen [::]:443 ssl;
    server_name app.example.com www.app.example.com;
    proxy_pass http://127.0.0.1:3000;
__SAKU_END__
''';
      final sites = NginxService.parseSites(output);
      expect(sites, hasLength(1));
      final site = sites.single;
      expect(site.name, 'app');
      expect(site.enabled, isTrue);
      expect(site.managed, isTrue);
      expect(site.isProxy, isTrue);
      expect(site.proxyTarget, 'http://127.0.0.1:3000');
      expect(site.displayName, 'app.example.com');
      expect(site.domains, contains('www.app.example.com'));
      expect(site.ports, containsAll([80, 443]));
    });

    test('menandai conf.d nonaktif dan root statis', () {
      const output = '''
__SAKU_FILE__|0|/etc/nginx/conf.d/site.conf.disabled
    server_name site.test;
    root /var/www/site;
__SAKU_END__
''';
      final site = NginxService.parseSites(output).single;
      expect(site.name, 'site');
      expect(site.enabled, isFalse);
      expect(site.isProxy, isFalse);
      expect(site.root, '/var/www/site');
      expect(site.managed, isTrue);
    });

    test('menandai vhost panel sebagai tidak terkelola', () {
      const output = '''
__SAKU_FILE__|1|/www/server/panel/vhost/nginx/panel.conf
    server_name panel.test;
    proxy_pass http://127.0.0.1:8888;
__SAKU_END__
''';
      final site = NginxService.parseSites(output).single;
      expect(site.managed, isFalse);
      expect(site.enabled, isTrue);
    });

    test('mengurutkan vhost aktif lebih dulu', () {
      const output = '''
__SAKU_FILE__|0|/etc/nginx/sites-available/off
    server_name off.test;
__SAKU_END__
__SAKU_FILE__|1|/etc/nginx/sites-available/on
    server_name on.test;
__SAKU_END__
''';
      final sites = NginxService.parseSites(output);
      expect(sites.map((site) => site.name), ['on', 'off']);
    });

    test('mengabaikan baris kosong dan output tanpa penanda', () {
      expect(NginxService.parseSites(''), isEmpty);
      expect(NginxService.parseSites('server_name ignored.test;'), isEmpty);
    });
  });

  group('NginxService validasi', () {
    test('menerima domain dan upstream yang wajar', () {
      expect(NginxService.isValidDomain('app.example.com'), isTrue);
      expect(NginxService.isValidUpstream('127.0.0.1:3000'), isTrue);
      expect(NginxService.isValidUpstream('http://localhost:8080/api'), isTrue);
    });

    test('menolak domain dan upstream yang tidak valid', () {
      expect(NginxService.isValidDomain('not a domain'), isFalse);
      expect(NginxService.isValidUpstream('127.0.0.1:99999'), isFalse);
      expect(NginxService.isValidUpstream('bad host'), isFalse);
    });
  });

  group('Nginx Service wizard situs', () {
    test('parseSites mendeteksi situs PHP-FPM', () {
      const output = '''
__SAKU_FILE__|1|/etc/nginx/sites-available/php.test
    server_name php.test;
    root /var/www/php.test;
    fastcgi_pass unix:/run/php/php8.3-fpm.sock;
__SAKU_END__
''';
      final site = NginxService.parseSites(output).single;
      expect(site.isProxy, isFalse);
      expect(site.isPhp, isTrue);
      expect(site.kind, 'php');
      expect(site.fastcgi, 'unix:/run/php/php8.3-fpm.sock');
      expect(site.root, '/var/www/php.test');
    });

    test('buildStaticConfig statis dan PHP', () {
      final staticConfig = NginxService.buildStaticConfig(
        domain: 'site.test',
        root: '/var/www/site.test',
      );
      expect(staticConfig, contains('server_name site.test www.site.test;'));
      expect(staticConfig, contains('root /var/www/site.test;'));
      expect(staticConfig, contains('index index.html index.htm;'));
      expect(staticConfig, contains(r'try_files $uri $uri/ =404;'));
      expect(staticConfig, isNot(contains('fastcgi_pass')));

      final phpConfig = NginxService.buildStaticConfig(
        domain: 'www.php.test',
        root: '/var/www/www.php.test',
        phpSocket: '/run/php/php8.3-fpm.sock',
      );
      expect(phpConfig, contains('server_name www.php.test;'));
      expect(
        phpConfig,
        contains('fastcgi_pass unix:/run/php/php8.3-fpm.sock;'),
      );
      expect(phpConfig, contains('index.php'));
      expect(phpConfig, contains(r'location ~ \.php$'));
    });

    test('parsePhpSockets menyaring path dan mengurutkan', () {
      const output = '''
/run/php/php8.3-fpm.sock
/run/php/php8.2-fpm.sock
/run/php/php8.3-fpm.sock
bukan-socket
/run/php/../evil.sock
/tmp/evil.sock
''';
      expect(NginxService.parsePhpSockets(output), [
        '/run/php/php8.2-fpm.sock',
        '/run/php/php8.3-fpm.sock',
      ]);
      expect(NginxService.phpLabel('/run/php/php8.3-fpm.sock'), 'PHP 8.3');
      expect(NginxService.phpLabel('/var/run/php-fpm/www.sock'), 'PHP-FPM');
    });

    test('parseSiteLogs memisahkan akses dan error', () {
      const output = '''
__SAKU_ACCESS__
GET / 200
GET /favicon.ico 404
__SAKU_ERROR__
[error] connect() failed
''';
      final logs = NginxService.parseSiteLogs(output);
      expect(logs.access, contains('GET / 200'));
      expect(logs.access, isNot(contains('__SAKU_ERROR__')));
      expect(logs.error, '[error] connect() failed');
    });

    test('siteLogsCommand menolak domain tidak aman', () {
      expect(
        () => NginxService.siteLogsCommand('bad;rm -rf /'),
        throwsA(isA<StateError>()),
      );
      final cmd = NginxService.siteLogsCommand('app.example.com');
      expect(cmd, contains('/var/log/nginx/app.example.com.access.log'));
      expect(cmd, contains('__SAKU_ERROR__'));
    });
  });

  group('DbQueryResult.parse', () {
    test('membaca tabel tab-separated', () {
      final result = DbQueryResult.parse('id\tname\n1\tbudi\n2\tsari');
      expect(result.columns, ['id', 'name']);
      expect(result.rows, [
        ['1', 'budi'],
        ['2', 'sari'],
      ]);
      expect(result.isEmpty, isFalse);
    });

    test('menyimpan output tanpa kolom sebagai pesan', () {
      final result = DbQueryResult.parse('Query OK, 1 row affected');
      expect(result.columns, isEmpty);
      expect(result.message, contains('Query OK'));
    });

    test('mengembalikan hasil kosong untuk output kosong', () {
      expect(DbQueryResult.parse('  \n ').isEmpty, isTrue);
    });
  });
}
