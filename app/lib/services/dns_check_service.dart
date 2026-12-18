import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../data/dns_models.dart';
import 'x509_validity.dart';

class _Resolver {
  final String name;
  final Uri endpoint;

  const _Resolver(this.name, this.endpoint);
}

/// Pemeriksa domain & DNS langsung dari perangkat (DoH + RDAP + TLS),
/// tanpa membutuhkan koneksi SSH ke VPS.
class DnsCheckService {
  static const _timeout = Duration(seconds: 9);
  static const dkimSelectors = [
    'default',
    'google',
    'selector1',
    'selector2',
    'k1',
    's1',
    'mail',
    'dkim',
  ];

  static final _resolvers = [
    _Resolver('Cloudflare', Uri.parse('https://cloudflare-dns.com/dns-query')),
    _Resolver('Google', Uri.parse('https://dns.google/resolve')),
    _Resolver('AdGuard', Uri.parse('https://dns.adguard-dns.com/resolve')),
  ];

  /// Normalisasi input domain/URL menjadi hostname valid, atau null jika tidak valid.
  static String? normalizeDomain(String input) {
    var raw = input.trim().toLowerCase();
    if (raw.isEmpty) return null;
    if (raw.contains('://')) {
      final uri = Uri.tryParse(raw);
      if (uri == null || uri.host.isEmpty) return null;
      raw = uri.host;
    } else {
      raw = raw.split('/').first;
      if (raw.contains('@')) raw = raw.split('@').last;
      final colon = raw.lastIndexOf(':');
      if (colon > 0 && int.tryParse(raw.substring(colon + 1)) != null) {
        raw = raw.substring(0, colon);
      }
    }
    while (raw.endsWith('.')) {
      raw = raw.substring(0, raw.length - 1);
    }
    if (raw.isEmpty || raw.length > 253) return null;
    final labels = raw.split('.');
    if (labels.length < 2) return null;
    if (labels.any((l) => l.isEmpty || l.length > 63)) return null;
    if (!RegExp(r'^[a-z0-9.-]+$').hasMatch(raw)) return null;
    if (labels.any((l) => l.startsWith('-') || l.endsWith('-'))) return null;
    final tld = labels.last;
    if (tld.length < 2 || RegExp(r'^\d+$').hasMatch(tld)) return null;
    return raw;
  }

  /// Parse balasan JSON DNS-over-HTTPS (format Google/Cloudflare/AdGuard).
  static DohResponse parseDoh(String body) {
    final map = jsonDecode(body);
    if (map is! Map<String, dynamic>) {
      throw const FormatException('Balasan DNS bukan objek JSON.');
    }
    final status = (map['Status'] as num?)?.toInt() ?? 0;
    final rawAnswers = map['Answer'];
    final answers = <DnsAnswer>[];
    if (rawAnswers is List) {
      for (final item in rawAnswers) {
        if (item is! Map) continue;
        final data = '${item['data'] ?? ''}'.trim();
        if (data.isEmpty) continue;
        answers.add(
          DnsAnswer(
            type: (item['type'] as num?)?.toInt() ?? 0,
            ttl: (item['TTL'] as num?)?.toInt() ?? 0,
            data: data,
          ),
        );
      }
    }
    return DohResponse(status: status, answers: answers);
  }

  /// Gabungkan potongan string TXT yang dikutip (`"a" "b"`).
  static String decodeTxtData(String raw) {
    final text = raw.trim();
    if (!text.startsWith('"')) return text;
    final buffer = StringBuffer();
    for (final match in RegExp(r'"((?:\\.|[^"\\])*)"').allMatches(text)) {
      final chunk = match
          .group(1)!
          .replaceAll(r'\"', '"')
          .replaceAll(r'\\', r'\');
      buffer.write(chunk);
    }
    return buffer.isEmpty ? text : buffer.toString();
  }

  static String? findSpf(Iterable<String> txtRecords) {
    for (final raw in txtRecords) {
      final record = decodeTxtData(raw).trim();
      if (RegExp(r'^v=spf1(?:\s|$)', caseSensitive: false).hasMatch(record)) {
        return record;
      }
    }
    return null;
  }

  static String? findDmarc(Iterable<String> txtRecords) {
    for (final raw in txtRecords) {
      final record = decodeTxtData(raw).trim();
      if (RegExp(
        r'^v=DMARC1(?:\s|;|$)',
        caseSensitive: false,
      ).hasMatch(record)) {
        return record;
      }
    }
    return null;
  }

  static String? findDkim(Iterable<String> txtRecords) {
    for (final raw in txtRecords) {
      final record = decodeTxtData(raw).trim();
      if (RegExp(r'^v=DKIM1\s*;', caseSensitive: false).hasMatch(record) ||
          RegExp(r'(?:^|;)\s*p\s*=', caseSensitive: false).hasMatch(record)) {
        return record;
      }
    }
    return null;
  }

  /// Parse data RDAP: tanggal kedaluwarsa & registrar.
  static DomainExpiryInfo parseRdap(String body) {
    final map = jsonDecode(body);
    if (map is! Map<String, dynamic>) {
      throw const FormatException('Balasan RDAP bukan objek JSON.');
    }
    DateTime? expiration;
    final events = map['events'];
    if (events is List) {
      for (final event in events) {
        if (event is! Map) continue;
        final action = '${event['eventAction'] ?? ''}'.toLowerCase().trim();
        if (action != 'expiration') continue;
        final rawDate = '${event['eventDate'] ?? ''}'.trim();
        final parsed = DateTime.tryParse(rawDate);
        if (parsed != null) {
          expiration = parsed.toLocal();
          break;
        }
      }
    }
    final registrar = _findRegistrar(map['entities']);
    return DomainExpiryInfo(
      expiration: expiration,
      registrar: registrar == null || registrar.isEmpty ? null : registrar,
    );
  }

  static String? _findRegistrar(Object? entities) {
    if (entities is! List) return null;
    for (final entity in entities) {
      if (entity is! Map) continue;
      final roles = entity['roles'];
      final isRegistrar =
          roles is List &&
          roles.any((r) => '$r'.toLowerCase().trim() == 'registrar');
      if (isRegistrar) {
        final name = _vcardFn(entity['vcardArray']);
        if (name != null && name.trim().isNotEmpty) return name.trim();
      }
      final nested = _findRegistrar(entity['entities']);
      if (nested != null) return nested;
    }
    return null;
  }

  static String? _vcardFn(Object? vcard) {
    if (vcard is! List || vcard.length < 2) return null;
    final properties = vcard[1];
    if (properties is! List) return null;
    for (final prop in properties) {
      if (prop is! List || prop.length < 4) continue;
      if ('${prop[0]}'.toLowerCase() == 'fn') {
        final value = prop[3];
        if (value is String) return value;
        if (value is List && value.isNotEmpty) return '${value.first}';
      }
    }
    return null;
  }

  Future<DnsCheckReport> check(String rawDomain) async {
    final domain = normalizeDomain(rawDomain);
    if (domain == null) {
      throw StateError('Domain tidak valid.');
    }
    final client = HttpClient()
      ..connectionTimeout = _timeout
      ..userAgent = 'ServerSaku-DNS/1.0';
    try {
      final rdapFuture = _fetchRdap(client, domain);
      final tlsFuture = _fetchTls(domain);

      const propagationTypes = [('A', 1), ('AAAA', 28), ('CNAME', 5)];
      final propagationResults = await Future.wait([
        for (final spec in propagationTypes)
          Future.wait([
            for (final resolver in _resolvers)
              _probeOn(client, resolver, domain, spec.$1, spec.$2),
          ]),
      ]);
      final propagation = <String, DnsPropagation>{
        for (var i = 0; i < propagationTypes.length; i++)
          propagationTypes[i].$1: DnsPropagation(
            type: propagationTypes[i].$1,
            probes: propagationResults[i],
          ),
      };

      final txtProbe = await _probeWithFallback(
        client,
        domain,
        'TXT',
        16,
        propagationResults,
      );
      final mxProbe = await _probeWithFallback(
        client,
        domain,
        'MX',
        15,
        propagationResults,
      );
      final dmarcProbe = await _probeWithFallback(
        client,
        '_dmarc.$domain',
        'TXT',
        16,
        propagationResults,
      );
      final dkimProbes = await Future.wait([
        for (final selector in dkimSelectors)
          _probeWithFallback(
            client,
            '$selector._domainkey.$domain',
            'TXT',
            16,
            propagationResults,
          ),
      ]);

      final dkim = <String, String>{};
      for (var i = 0; i < dkimSelectors.length; i++) {
        final probe = dkimProbes[i];
        if (!probe.ok || probe.records.isEmpty) continue;
        final record = findDkim(probe.records);
        if (record != null) dkim[dkimSelectors[i]] = record;
      }

      final txtRecords = txtProbe.ok ? txtProbe.records : const <String>[];
      final dmarcRecords = dmarcProbe.ok
          ? dmarcProbe.records
          : const <String>[];
      final email = DnsEmailAuth(
        spf: findSpf(txtRecords),
        dkim: dkim,
        dmarc: findDmarc(dmarcRecords),
      );

      final expiry = await rdapFuture;
      final tls = await tlsFuture;

      return DnsCheckReport(
        domain: domain,
        checkedAt: DateTime.now(),
        a: propagation['A']!,
        aaaa: propagation['AAAA']!,
        cname: propagation['CNAME']!,
        txt: txtRecords,
        mx: mxProbe.ok ? mxProbe.records : const <String>[],
        email: email,
        expiry: expiry,
        tls: tls,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<DnsResolverProbe> _probeWithFallback(
    HttpClient client,
    String name,
    String type,
    int filterType,
    List<List<DnsResolverProbe>> propagationResults,
  ) async {
    // Coba resolver yang berhasil pada pemeriksaan propagasi lebih dulu.
    final order = <int>[];
    for (var r = 0; r < _resolvers.length; r++) {
      final succeeded = propagationResults.any((perType) => perType[r].ok);
      if (succeeded) order.add(r);
    }
    for (var r = 0; r < _resolvers.length; r++) {
      if (!order.contains(r)) order.add(r);
    }
    DnsResolverProbe? last;
    for (final index in order) {
      final probe = await _probeOn(
        client,
        _resolvers[index],
        name,
        type,
        filterType,
      );
      last = probe;
      if (probe.ok) return probe;
    }
    return last ??
        DnsResolverProbe(
          resolver: _resolvers.first.name,
          error: 'Resolver tidak tersedia',
        );
  }

  Future<DnsResolverProbe> _probeOn(
    HttpClient client,
    _Resolver resolver,
    String name,
    String type,
    int filterType,
  ) async {
    final watch = Stopwatch()..start();
    try {
      final uri = resolver.endpoint.replace(
        queryParameters: {'name': name, 'type': type},
      );
      final request = await client.getUrl(uri).timeout(_timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/dns-json');
      final response = await request.close().timeout(_timeout);
      final body = await utf8.decodeStream(response).timeout(_timeout);
      watch.stop();
      if (response.statusCode != 200) {
        return DnsResolverProbe(
          resolver: resolver.name,
          latencyMs: watch.elapsedMilliseconds,
          error: 'HTTP ${response.statusCode}',
        );
      }
      final parsed = parseDoh(body);
      if (parsed.status != 0 && parsed.status != 3) {
        return DnsResolverProbe(
          resolver: resolver.name,
          latencyMs: watch.elapsedMilliseconds,
          error: 'DNS status ${parsed.status}',
        );
      }
      final values = <String>{};
      for (final answer in parsed.answers) {
        if (answer.type != filterType) continue;
        var value = filterType == 16
            ? decodeTxtData(answer.data)
            : answer.data.trim();
        if (filterType == 5) {
          value = value.toLowerCase();
          while (value.endsWith('.')) {
            value = value.substring(0, value.length - 1);
          }
        }
        if (value.isNotEmpty) values.add(value);
      }
      final sorted = values.toList()..sort();
      return DnsResolverProbe(
        resolver: resolver.name,
        records: sorted,
        latencyMs: watch.elapsedMilliseconds,
      );
    } catch (error) {
      watch.stop();
      return DnsResolverProbe(
        resolver: resolver.name,
        latencyMs: watch.elapsedMilliseconds,
        error: _friendly(error),
      );
    }
  }

  Future<DomainExpiryInfo> _fetchRdap(HttpClient client, String domain) async {
    try {
      final uri = Uri.parse('https://rdap.org/domain/$domain');
      final request = await client.getUrl(uri).timeout(_timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/rdap+json');
      request.followRedirects = true;
      request.maxRedirects = 5;
      final response = await request.close().timeout(_timeout);
      final body = await utf8.decodeStream(response).timeout(_timeout);
      if (response.statusCode != 200) {
        return DomainExpiryInfo(error: 'RDAP HTTP ${response.statusCode}');
      }
      final parsed = parseRdap(body);
      if (parsed.expiration == null && parsed.registrar == null) {
        return const DomainExpiryInfo(
          error: 'Tanggal kedaluwarsa tidak tersedia di RDAP.',
        );
      }
      return parsed;
    } catch (error) {
      return DomainExpiryInfo(error: _friendly(error));
    }
  }

  Future<TlsCertInfo> _fetchTls(String domain) async {
    try {
      final socket = await SecureSocket.connect(
        domain,
        443,
        timeout: _timeout,
        onBadCertificate: (_) => true,
      );
      try {
        final cert = socket.peerCertificate;
        if (cert == null) {
          return const TlsCertInfo(error: 'Sertifikat TLS tidak tersedia.');
        }
        final validity = X509Validity.parse(cert.der);
        return TlsCertInfo(
          notBefore: validity.notBefore,
          notAfter: validity.notAfter,
        );
      } finally {
        socket.destroy();
      }
    } catch (error) {
      return TlsCertInfo(error: _friendly(error));
    }
  }

  static String _friendly(Object error) {
    if (error is TimeoutException) return 'Waktu habis';
    if (error is SocketException) {
      final message = error.message.trim();
      return message.isEmpty ? 'Koneksi gagal' : message;
    }
    if (error is HandshakeException) return 'TLS gagal: ${error.message}';
    if (error is HttpException) return error.message;
    if (error is FormatException) {
      return 'Balasan tidak valid: ${error.message}';
    }
    return error.toString().replaceFirst(RegExp(r'^[A-Za-z]+Exception: '), '');
  }
}
