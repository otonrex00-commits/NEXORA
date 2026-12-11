import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores only a salted password verifier in OS-protected local storage.
/// Wallet passwords and recovery phrases are never sent to Supabase.
class WalletAccessService {
  WalletAccessService._();

  static const _storage = FlutterSecureStorage();
  static String _saltKey(String userId) => 'nexora.wallet.password.salt.$userId';
  static String _hashKey(String userId) => 'nexora.wallet.password.hash.$userId';
  static String _biometricKey(String userId) => 'nexora.wallet.biometric.enabled.$userId';
  static final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 210000,
    bits: 256,
  );

  static Future<bool> isConfigured({required String userId}) async =>
      (await _storage.read(key: _saltKey(userId))) != null &&
      (await _storage.read(key: _hashKey(userId))) != null;

  static Future<bool> biometricEnabled({required String userId}) async =>
      (await _storage.read(key: _biometricKey(userId))) == 'true';

  static Future<void> setBiometricEnabled({required String userId, required bool enabled}) =>
      _storage.write(key: _biometricKey(userId), value: enabled ? 'true' : 'false');

  static Future<void> configurePassword({required String userId, required String password}) async {
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final key = await _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    await _storage.write(key: _saltKey(userId), value: base64Encode(salt));
    await _storage.write(key: _hashKey(userId), value: base64Encode(await key.extractBytes()));
  }

  static Future<bool> verifyPassword({required String userId, required String password}) async {
    final saltValue = await _storage.read(key: _saltKey(userId));
    final hashValue = await _storage.read(key: _hashKey(userId));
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
