/// Model hasil pemeriksaan domain/DNS tanpa SSH.
class DnsAnswer {
  final int type;
  final int ttl;
  final String data;

  const DnsAnswer({required this.type, this.ttl = 0, required this.data});
}

class DohResponse {
  final int status;
  final List<DnsAnswer> answers;

  const DohResponse({required this.status, required this.answers});
}

class DnsResolverProbe {
  final String resolver;
  final List<String> records;
  final int latencyMs;
  final String? error;

  const DnsResolverProbe({
    required this.resolver,
    this.records = const [],
    this.latencyMs = 0,
    this.error,
  });

  bool get ok => error == null;
  bool get hasRecords => records.isNotEmpty;
}

class DnsPropagation {
  final String type;
  final List<DnsResolverProbe> probes;

  const DnsPropagation({required this.type, required this.probes});

  Iterable<DnsResolverProbe> get _successful => probes.where((p) => p.ok);

  List<String> get values {
    for (final probe in probes) {
      if (probe.ok) return probe.records;
    }
    return const [];
  }

  bool get consistent {
    final ok = _successful.toList();
    if (ok.isEmpty) return false;
    final first = _signature(ok.first.records);
    for (final probe in ok.skip(1)) {
      if (_signature(probe.records) != first) return false;
    }
    return true;
  }

  bool get anyFailed => probes.any((p) => !p.ok);

  static String _signature(List<String> records) {
    final sorted = [...records]..sort();
    return sorted.join('|');
  }
}

class DnsEmailAuth {
  final String? spf;
  final Map<String, String> dkim;
  final String? dmarc;

  const DnsEmailAuth({this.spf, this.dkim = const {}, this.dmarc});

  bool get spfFound => spf != null && spf!.isNotEmpty;
  bool get spfValid =>
      spfFound &&
      RegExp(r'^v=spf1(?:\s|$)', caseSensitive: false).hasMatch(spf!);

  bool get dmarcFound => dmarc != null && dmarc!.isNotEmpty;
  bool get dmarcValid =>
      dmarcFound &&
      RegExp(r'^v=DMARC1\s*;', caseSensitive: false).hasMatch(dmarc!) &&
      RegExp(r'(?:^|;)\s*p\s*=', caseSensitive: false).hasMatch(dmarc!);

  bool get dkimFound => dkim.isNotEmpty;

  bool get dkimValid {
    for (final record in dkim.values) {
      final match = RegExp(r'(?:^|;)\s*p\s*=\s*([^;]*)').firstMatch(record);
      if (match != null && match.group(1)!.trim().isNotEmpty) return true;
    }
    return false;
  }
}

class DomainExpiryInfo {
  final DateTime? expiration;
  final String? registrar;
  final String? error;

  const DomainExpiryInfo({this.expiration, this.registrar, this.error});

  int? daysLeft([DateTime? now]) {
    final exp = expiration;
    if (exp == null) return null;
    return exp.difference(now ?? DateTime.now()).inDays;
  }
}

class TlsCertInfo {
  final DateTime? notBefore;
  final DateTime? notAfter;
  final String? error;

  const TlsCertInfo({this.notBefore, this.notAfter, this.error});

  bool get available => notAfter != null;

  int? daysLeft([DateTime? now]) {
    final exp = notAfter;
    if (exp == null) return null;
    return exp.difference(now ?? DateTime.now()).inDays;
  }
}

class DnsCheckReport {
  final String domain;
  final DateTime checkedAt;
  final DnsPropagation a;
  final DnsPropagation aaaa;
  final DnsPropagation cname;
  final List<String> txt;
  final List<String> mx;
  final DnsEmailAuth email;
  final DomainExpiryInfo expiry;
  final TlsCertInfo tls;

  const DnsCheckReport({
    required this.domain,
    required this.checkedAt,
    required this.a,
    required this.aaaa,
    required this.cname,
    this.txt = const [],
    this.mx = const [],
    required this.email,
    required this.expiry,
    required this.tls,
  });

  List<DnsPropagation> get propagations => [a, aaaa, cname];

  bool get allConsistent => propagations.every((p) => p.consistent);
}
