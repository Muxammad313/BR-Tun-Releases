import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

/// Password-protected backup: PBKDF2-HMAC-SHA256 + authenticated AES-256-GCM.
class BackupCipher {
  static const iterations = 210000;
  static const _aad = 'BRTun encrypted backup v1';
  static Future<SecretKey> _key(String password, List<int> salt) => Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: 256,
  ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
  static Future<String> encrypt(String text, String password) async {
    if (password.length < 10) throw const FormatException('password_short');
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    final box = await AesGcm.with256bits().encrypt(
      utf8.encode(text),
      secretKey: await _key(password, salt),
      aad: utf8.encode(_aad),
    );
    return jsonEncode({
      'brtun_encrypted': 1,
      'kdf': 'PBKDF2-SHA256',
      'iterations': iterations,
      'salt': base64Encode(salt),
      'box': base64Encode(box.concatenation()),
    });
  }

  static Future<String> decrypt(String text, String password) async {
    if (text.length > 8 * 1024 * 1024)
      throw const FormatException('backup_invalid');
    final value = jsonDecode(text) as Map;
    if (value['brtun_encrypted'] != 1 ||
        value['iterations'] != iterations ||
        value['kdf'] != 'PBKDF2-SHA256')
      throw const FormatException('backup_invalid');
    final salt = base64Decode(value['salt'] as String);
    if (salt.length != 16) throw const FormatException('backup_invalid');
    final box = SecretBox.fromConcatenation(
      base64Decode(value['box'] as String),
      nonceLength: 12,
      macLength: 16,
    );
    return utf8.decode(
      await AesGcm.with256bits().decrypt(
        box,
        secretKey: await _key(password, salt),
        aad: utf8.encode(_aad),
      ),
    );
  }
}
