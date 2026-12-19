/// Parser DER X.509 minimal untuk membaca masa berlaku sertifikat TLS.
/// Tidak butuh paket tambahan; dipakai sebagai cadangan dari `peerCertificate`.
class X509Validity {
  final DateTime notBefore;
  final DateTime notAfter;

  const X509Validity({required this.notBefore, required this.notAfter});

  static X509Validity parse(List<int> der) {
    final root = _DerReader(der).read();
    if (root.tag != 0x30) {
      throw const FormatException('Sertifikat DER tidak diawali SEQUENCE.');
    }
    final certFields = root.children();
    if (certFields.isEmpty || certFields.first.tag != 0x30) {
      throw const FormatException('tbsCertificate tidak ditemukan.');
    }
    final tbs = certFields.first.children();
    var index = 0;
    // [0] EXPLICIT version (opsional, default v1).
    if (tbs.isNotEmpty && tbs.first.tag == 0xA0) index = 1;
    // serialNumber, signature, issuer, validity, ...
    if (tbs.length < index + 4) {
      throw const FormatException('Struktur tbsCertificate terlalu pendek.');
    }
    final validity = tbs[index + 3];
    if (validity.tag != 0x30) {
      throw const FormatException('Validity bukan SEQUENCE.');
    }
    final times = validity.children();
    if (times.length < 2) {
      throw const FormatException('Validity tidak memiliki dua waktu.');
    }
    return X509Validity(
      notBefore: _parseTime(times[0]),
      notAfter: _parseTime(times[1]),
    );
  }

  static DateTime _parseTime(_DerTlv tlv) {
    final raw = String.fromCharCodes(tlv.value).trim();
    if (tlv.tag == 0x17) {
      // UTCTime: YYMMDDHHMMSSZ (tahun 1950–2049).
      final digits = RegExp(
        r'^(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})',
      ).firstMatch(raw);
      if (digits == null) {
        throw FormatException('UTCTime tidak valid: $raw');
      }
      final shortYear = int.parse(digits.group(1)!);
      final year = shortYear >= 50 ? 1900 + shortYear : 2000 + shortYear;
      return DateTime.utc(
        year,
        int.parse(digits.group(2)!),
        int.parse(digits.group(3)!),
        int.parse(digits.group(4)!),
        int.parse(digits.group(5)!),
        int.parse(digits.group(6)!),
      );
    }
    if (tlv.tag == 0x18) {
      // GeneralizedTime: YYYYMMDDHHMMSSZ.
      final digits = RegExp(
        r'^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})',
      ).firstMatch(raw);
      if (digits == null) {
        throw FormatException('GeneralizedTime tidak valid: $raw');
      }
      return DateTime.utc(
        int.parse(digits.group(1)!),
        int.parse(digits.group(2)!),
        int.parse(digits.group(3)!),
        int.parse(digits.group(4)!),
        int.parse(digits.group(5)!),
        int.parse(digits.group(6)!),
      );
    }
    throw FormatException('Tag waktu X.509 tidak dikenal: ${tlv.tag}');
  }
}

class _DerTlv {
  final int tag;
  final List<int> value;

  const _DerTlv(this.tag, this.value);

  List<_DerTlv> children() {
    final reader = _DerReader(value);
    final result = <_DerTlv>[];
    while (reader.hasBytes) {
      result.add(reader.read());
    }
    return result;
  }
}

class _DerReader {
  final List<int> bytes;
  int offset = 0;

  _DerReader(this.bytes);

  bool get hasBytes => offset < bytes.length;

  _DerTlv read() {
    if (offset + 2 > bytes.length) {
      throw const FormatException('Data DER terpotong.');
    }
    final tag = bytes[offset++];
    if ((tag & 0x1f) == 0x1f) {
      throw const FormatException('Tag DER multi-byte tidak didukung.');
    }
    var length = bytes[offset++];
    if ((length & 0x80) != 0) {
      final count = length & 0x7f;
      if (count == 0 || count > 4 || offset + count > bytes.length) {
        throw const FormatException('Panjang DER tidak valid.');
      }
      length = 0;
      for (var i = 0; i < count; i++) {
        length = (length << 8) | bytes[offset++];
      }
    }
    if (length < 0 || offset + length > bytes.length) {
      throw const FormatException('Panjang DER melebihi data.');
    }
    final value = List<int>.unmodifiable(
      bytes.sublist(offset, offset + length),
    );
    offset += length;
    return _DerTlv(tag, value);
  }
}
