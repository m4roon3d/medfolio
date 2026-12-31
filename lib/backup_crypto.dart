// Passphrase protection for backup files: PBKDF2-SHA256 key, AES-256-GCM.
// The passphrase never leaves the device and isn't stored.
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

const kBackupIterations = 210000;

class WrongPassphrase implements Exception {
  @override
  String toString() => 'That passphrase doesn\'t open this backup.';
}

/// True when [text] is a passphrase-protected medfolio backup.
bool isEncryptedBackup(String text) {
  try {
    final d = jsonDecode(text);
    return d is Map && d['app'] == 'medfolio' && d['encrypted'] == true;
  } catch (_) {
    return false;
  }
}

List<int> _random(int n) {
  final r = Random.secure();
  return List<int>.generate(n, (_) => r.nextInt(256));
}

Future<SecretKey> _key(String pass, List<int> salt, int iterations) =>
    Pbkdf2.hmacSha256(iterations: iterations, bits: 256)
        .deriveKeyFromPassword(password: pass, nonce: salt);

/// Wraps a plain backup in an encrypted envelope.
Future<String> encryptBackup(String plain, String pass, {int iterations = kBackupIterations}) async {
  final salt = _random(16);
  final key = await _key(pass, salt, iterations);
  final box = await AesGcm.with256bits().encrypt(utf8.encode(plain), secretKey: key, nonce: _random(12));
  return const JsonEncoder.withIndent(' ').convert({
    'app': 'medfolio',
    'encrypted': true,
    'v': 1,
    'kdf': {'name': 'pbkdf2-sha256', 'iterations': iterations, 'salt': base64Encode(salt)},
    'cipher': 'aes-256-gcm',
    'nonce': base64Encode(box.nonce),
    'data': base64Encode(box.cipherText),
    'mac': base64Encode(box.mac.bytes),
    'exported': DateTime.now().toIso8601String(),
  });
}

/// Opens an encrypted envelope. Throws [WrongPassphrase] when the passphrase is wrong.
Future<String> decryptBackup(String text, String pass) async {
  final d = jsonDecode(text) as Map;
  final kdf = d['kdf'] as Map;
  if (kdf['name'] != 'pbkdf2-sha256' || d['cipher'] != 'aes-256-gcm') {
    throw const FormatException('This backup was made by a newer version of medfolio.');
  }
  final key = await _key(pass, base64Decode(kdf['salt'] as String), (kdf['iterations'] as num).toInt());
  final box = SecretBox(base64Decode(d['data'] as String),
      nonce: base64Decode(d['nonce'] as String), mac: Mac(base64Decode(d['mac'] as String)));
  try {
    return utf8.decode(await AesGcm.with256bits().decrypt(box, secretKey: key));
  } on SecretBoxAuthenticationError {
    throw WrongPassphrase();
  }
}
