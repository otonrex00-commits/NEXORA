import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores only a salted password verifier in OS-protected local storage.
/// Wallet passwords and recovery phrases are never sent to Supabase.
class WalletAccessService {
  WalletAccessService._();

  static const _storage = FlutterSecureStorage();
  static const _saltKey = 'nexora.wallet.password.salt';
  static const _hashKey = 'nexora.wallet.password.hash';
  static const _biometricKey = 'nexora.wallet.biometric.enabled';
  static final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 210000,
    bits: 256,
  );

  static Future<bool> isConfigured() async =>
      (await _storage.read(key: _saltKey)) != null &&
      (await _storage.read(key: _hashKey)) != null;

  static Future<bool> biometricEnabled() async =>
      (await _storage.read(key: _biometricKey)) == 'true';

  static Future<void> setBiometricEnabled(bool enabled) =>
      _storage.write(key: _biometricKey, value: enabled ? 'true' : 'false');

  static Future<void> configurePassword(String password) async {
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final key = await _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    await _storage.write(key: _saltKey, value: base64Encode(salt));
    await _storage.write(key: _hashKey, value: base64Encode(await key.extractBytes()));
  }

  static Future<bool> verifyPassword(String password) async {
    final saltValue = await _storage.read(key: _saltKey);
    final hashValue = await _storage.read(key: _hashKey);
    if (saltValue == null || hashValue == null) return false;
    final salt = base64Decode(saltValue);
    final expected = base64Decode(hashValue);
    final key = await _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    final actual = await key.extractBytes();
    if (actual.length != expected.length) return false;
    var difference = 0;
    for (var i = 0; i < actual.length; i++) {
      difference |= actual[i] ^ expected[i];
    }
    return difference == 0;
  }
}
