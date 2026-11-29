import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../data/store.dart';

/// Ekspor/impor konfigurasi dengan AES-256-GCM dan PBKDF2-SHA256.
class ConfigTransfer {
  static const _magic = 'SERVERSAKU-CONFIG-1';
  static const _iterations = 150000;

  final AppStore store;

  ConfigTransfer(this.store);

  Future<Uint8List> export(String passphrase) async {
    final data = await store.exportConfig();
    final plain = utf8.encode(jsonEncode(data));
    final salt = _randomBytes(16);
    final key = await _derive(passphrase, salt);
    final algorithm = AesGcm.with256bits();
    final nonce = algorithm.newNonce();
    final box = await algorithm.encrypt(plain, secretKey: key, nonce: nonce);
    final envelope = <String, dynamic>{
      'magic': _magic,
      'kdf': 'pbkdf2-hmac-sha256',
      'iterations': _iterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'cipher': base64Encode(box.cipherText),
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
  }

  /// Mengembalikan jumlah server yang dipulihkan.
  Future<int> import(Uint8List bytes, String passphrase) async {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic> || decoded['magic'] != _magic) {
      throw const FormatException('File ini bukan ekspor ServerSaku.');
    }
    final iterations = (decoded['iterations'] as num?)?.toInt() ?? _iterations;
    final salt = base64Decode(decoded['salt'] as String? ?? '');
    final key = await _derive(passphrase, salt, iterations: iterations);
    final algorithm = AesGcm.with256bits();
    final box = SecretBox(
      base64Decode(decoded['cipher'] as String? ?? ''),
      nonce: base64Decode(decoded['nonce'] as String? ?? ''),
      mac: Mac(base64Decode(decoded['mac'] as String? ?? '')),
    );
    final plain = await algorithm.decrypt(box, secretKey: key);
    final data = jsonDecode(utf8.decode(plain));
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Isi konfigurasi tidak valid.');
    }
    await store.importConfig(data);
    return (data['servers'] as List<dynamic>?)?.length ?? 0;
  }

  static Future<SecretKey> _derive(
    String passphrase,
    List<int> salt, {
    int iterations = _iterations,
  }) {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
  }

  static List<int> _randomBytes(int length) {
    final random = Random.secure();
    return List<int>.generate(length, (_) => random.nextInt(256));
  }
}
