import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/data/dns_models.dart';
import 'package:serversaku/services/dns_check_service.dart';
import 'package:serversaku/services/x509_validity.dart';

List<int> _derLength(int length) {
  if (length < 0x80) return [length];
  final bytes = <int>[];
  var value = length;
  while (value > 0) {
    bytes.insert(0, value & 0xff);
    value >>= 8;
  }
  return [0x80 | bytes.length, ...bytes];
}

List<int> _tlv(int tag, List<int> value) => [
  tag,
  ..._derLength(value.length),
  ...value,
];

List<int> _syntheticCert({
  required String notBefore,
  required String notAfter,
  bool generalized = false,
  bool includeVersion = true,
}) {
  final timeTag = generalized ? 0x18 : 0x17;
  final validity = _tlv(0x30, [
    ..._tlv(timeTag, ascii.encode(notBefore)),
    ..._tlv(timeTag, ascii.encode(notAfter)),
  ]);
  final version = includeVersion ? _tlv(0xA0, _tlv(0x02, [2])) : <int>[];
  final serial = _tlv(0x02, [1]);
  final signature = _tlv(0x30, const []);
  final issuer = _tlv(0x30, const []);
  final tbs = _tlv(0x30, [
    ...version,
    ...serial,
    ...signature,
    ...issuer,
    ...validity,
  ]);
  return _tlv(0x30, [...tbs, ...signature]);
}

void main() {
  group('normalizeDomain', () {
    test('menerima URL dan hostname valid', () {
      expect(
        DnsCheckService.normalizeDomain('https://Example.COM/path?x=1'),
        'example.com',
      );
      expect(
        DnsCheckService.normalizeDomain('app.example.com:8080'),
        'app.example.com',
      );
      expect(
        DnsCheckService.normalizeDomain('  sub.domain.co.id. '),
        'sub.domain.co.id',
      );
    });

    test('menolak input tidak valid', () {
      for (final bad in [
        '',
        'localhost',
        'exa mple.com',
        '-bad.example.com',
        'bad-.example.com',
        '123.456',
        'contoh',
        'https://',
      ]) {
        expect(
          DnsCheckService.normalizeDomain(bad),
          isNull,
          reason: 'seharusnya ditolak: "$bad"',
        );
      }
    });
  });

  group('parser DoH dan rekor email', () {
    const body = '''
{"Status":0,"Answer":[
  {"name":"example.com.","type":1,"TTL":300,"data":"93.184.216.34"},
  {"name":"example.com.","type":16,"TTL":300,"data":"\\"v=spf1 include:_spf.example.com ~all\\""},
  {"name":"example.com.","type":5,"TTL":120,"data":"alias.example.com."}
]}
''';

    test('parseDoh membaca jawaban dan status', () {
      final parsed = DnsCheckService.parseDoh(body);
      expect(parsed.status, 0);
      expect(parsed.answers, hasLength(3));
      expect(parsed.answers.first.type, 1);
      expect(parsed.answers.first.data, '93.184.216.34');
      expect(parsed.answers[1].type, 16);
    });

    test('parseDoh menolak JSON bukan objek', () {
      expect(
        () => DnsCheckService.parseDoh('[]'),
        throwsA(isA<FormatException>()),
      );
    });

    test('decodeTxtData menggabungkan potongan string', () {
      expect(DnsCheckService.decodeTxtData('"hello" "world"'), 'helloworld');
      expect(
        DnsCheckService.decodeTxtData(r'"v=DKIM1; k=rsa; p=abc\"def"'),
        'v=DKIM1; k=rsa; p=abc"def',
      );
      expect(DnsCheckService.decodeTxtData('plain-text'), 'plain-text');
    });

    test('findSpf, findDkim, findDmarc menemukan rekaman yang tepat', () {
      final txts = [
        '"google-site-verification=abc"',
        '"v=spf1 include:_spf.google.com ~all"',
      ];
      expect(
        DnsCheckService.findSpf(txts),
        'v=spf1 include:_spf.google.com ~all',
      );
      expect(DnsCheckService.findSpf(txts.take(1)), isNull);

      final dkim = DnsCheckService.findDkim([
        '"v=DKIM1; k=rsa; p=MIIBIjANBgkqhkiG"',
      ]);
      expect(dkim, startsWith('v=DKIM1'));
      expect(DnsCheckService.findDkim(['"tidak terkait"']), isNull);

      expect(
        DnsCheckService.findDmarc([
          '"v=DMARC1; p=quarantine; rua=mailto:dmarc@example.com"',
        ]),
        startsWith('v=DMARC1'),
      );
      expect(DnsCheckService.findDmarc(['"v=spf1 -all"']), isNull);

      const auth = DnsEmailAuth(
        spf: 'v=spf1 -all',
        dmarc: 'v=DMARC1; p=reject',
        dkim: {'default': 'v=DKIM1; k=rsa; p=ABC'},
      );
      expect(auth.spfValid, isTrue);
      expect(auth.dmarcValid, isTrue);
      expect(auth.dkimValid, isTrue);
      const emptyDkim = DnsEmailAuth(dkim: {'default': 'v=DKIM1; k=rsa; p='});
      expect(emptyDkim.dkimFound, isTrue);
      expect(emptyDkim.dkimValid, isFalse);
      expect(const DnsEmailAuth().spfFound, isFalse);
      expect(
        const DnsEmailAuth(dmarc: 'v=DMARC1; rua=mailto:a@b.c').dmarcValid,
        isFalse,
      );
    });
  });

  group('parseRdap', () {
    test('membaca tanggal kedaluwarsa dan registrar', () {
      const body = '''
{
  "ldhName": "example.com",
  "events": [
    {"eventAction": "registration", "eventDate": "2020-01-01T00:00:00Z"},
    {"eventAction": "expiration", "eventDate": "2027-03-15T12:00:00Z"}
  ],
  "entities": [
    {
      "roles": ["registrar"],
      "vcardArray": ["vcard", [
        ["version", {}, "text", "4.0"],
        ["fn", {}, "text", "Example Registrar Inc."]
      ]]
    }
  ]
}
''';
      final info = DnsCheckService.parseRdap(body);
      expect(info.expiration, DateTime.parse('2027-03-15T12:00:00Z').toLocal());
      expect(info.registrar, 'Example Registrar Inc.');
    });

    test('mencari registrar bersarang dan menangani data kosong', () {
      const body = '''
{"events": [], "entities": [
  {"roles": ["abuse"], "entities": [
    {"roles": ["registrar"], "vcardArray": ["vcard", [["fn", {}, "text", "Nested Registrar"]]]}
  ]}
]}
''';
      final info = DnsCheckService.parseRdap(body);
      expect(info.expiration, isNull);
      expect(info.registrar, 'Nested Registrar');
    });
  });

  group('DnsPropagation', () {
    test('konsisten bila semua resolver yang berhasil sama', () {
      const prop = DnsPropagation(
        type: 'A',
        probes: [
          DnsResolverProbe(
            resolver: 'Cloudflare',
            records: ['1.1.1.1', '2.2.2.2'],
          ),
          DnsResolverProbe(resolver: 'Google', records: ['2.2.2.2', '1.1.1.1']),
          DnsResolverProbe(resolver: 'AdGuard', error: 'timeout'),
        ],
      );
      expect(prop.consistent, isTrue);
      expect(prop.anyFailed, isTrue);
      expect(prop.values, ['1.1.1.1', '2.2.2.2']);

      const inconsistent = DnsPropagation(
        type: 'A',
        probes: [
          DnsResolverProbe(resolver: 'Cloudflare', records: ['1.1.1.1']),
          DnsResolverProbe(resolver: 'Google', records: ['9.9.9.9']),
        ],
      );
      expect(inconsistent.consistent, isFalse);

      const failed = DnsPropagation(
        type: 'A',
        probes: [
          DnsResolverProbe(resolver: 'Cloudflare', error: 'x'),
          DnsResolverProbe(resolver: 'Google', error: 'y'),
        ],
      );
      expect(failed.consistent, isFalse);
      expect(failed.values, isEmpty);
    });
  });

  group('X509Validity', () {
    test('membaca UTCTime dari sertifikat v3', () {
      final der = _syntheticCert(
        notBefore: '260101000000Z',
        notAfter: '270215123045Z',
      );
      final validity = X509Validity.parse(der);
      expect(validity.notBefore, DateTime.utc(2026, 1, 1));
      expect(validity.notAfter, DateTime.utc(2027, 2, 15, 12, 30, 45));
    });

    test('membaca sertifikat tanpa version dan GeneralizedTime', () {
      final der = _syntheticCert(
        notBefore: '20260101000000Z',
        notAfter: '20550102030405Z',
        generalized: true,
        includeVersion: false,
      );
      final validity = X509Validity.parse(der);
      expect(validity.notBefore, DateTime.utc(2026, 1, 1));
      expect(validity.notAfter, DateTime.utc(2055, 1, 2, 3, 4, 5));
    });

    test('menolak DER rusak', () {
      expect(
        () => X509Validity.parse(const [0x30, 0x02, 0x05, 0x00]),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('model masa berlaku', () {
    test('daysLeft domain dan TLS', () {
      final now = DateTime.utc(2026, 12, 18);
      final domain = DomainExpiryInfo(
        expiration: DateTime.utc(2027, 1, 7),
        registrar: 'X',
      );
      expect(domain.daysLeft(now), 20);
      const tls = TlsCertInfo(notAfter: null, error: 'gagal');
      expect(tls.available, isFalse);
      expect(tls.daysLeft(now), isNull);
    });
  });
}
