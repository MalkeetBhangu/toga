import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography_flutter/cryptography_flutter.dart';

import 'token_store.dart';

/// Adds authenticated AES-GCM encryption to values held by secure storage.
///
/// The data-encryption key is generated once and stored in the same platform
/// secure-storage backend. Existing plaintext values are encrypted on first
/// read, so upgrading does not discard saved progress.
final class EncryptedPrivateStorage implements SecureCredentialStorage {
  EncryptedPrivateStorage(this._secureStorage, {Cipher? cipher})
    : _cipher = cipher ?? _platformCipher;

  static const _keyName = 'toga.study.encryption.key.v1';
  static const _envelopePrefix = 'toga.enc.v1:';
  static const _anyEnvelopePrefix = 'toga.enc.';
  static final _platformCipher = FlutterAesGcm.with256bits();

  final SecureCredentialStorage _secureStorage;
  final Cipher _cipher;
  Future<SecretKey>? _keyFuture;

  @override
  Future<String?> read(String key) async {
    final stored = await _secureStorage.read(key);
    if (stored == null) return null;
    if (stored.startsWith(_envelopePrefix)) {
      return _decrypt(key, stored.substring(_envelopePrefix.length));
    }
    if (stored.startsWith(_anyEnvelopePrefix)) {
      throw const FormatException('Unsupported encrypted storage version.');
    }

    // Upgrade a record written before encryption was introduced.
    await write(key, stored);
    return stored;
  }

  @override
  Future<void> write(String key, String value) async {
    final secretBox = await _cipher.encrypt(
      utf8.encode(value),
      secretKey: await _key(),
      nonce: _cipher.newNonce(),
      aad: utf8.encode(key),
    );
    final envelope = jsonEncode({
      'nonce': base64Encode(secretBox.nonce),
      'cipherText': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
    });
    await _secureStorage.write(key, '$_envelopePrefix$envelope');
  }

  @override
  Future<void> delete(String key) => _secureStorage.delete(key);

  Future<String> _decrypt(String storageKey, String encoded) async {
    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, Object?> ||
        decoded['nonce'] is! String ||
        decoded['cipherText'] is! String ||
        decoded['mac'] is! String) {
      throw const FormatException('Invalid encrypted storage record.');
    }
    try {
      final secretBox = SecretBox(
        base64Decode(decoded['cipherText'] as String),
        nonce: base64Decode(decoded['nonce'] as String),
        mac: Mac(base64Decode(decoded['mac'] as String)),
      );
      final clearText = await _cipher.decrypt(
        secretBox,
        secretKey: await _existingKey(),
        aad: utf8.encode(storageKey),
      );
      return utf8.decode(clearText);
    } on FormatException {
      rethrow;
    } on SecretBoxAuthenticationError {
      throw const FormatException('Encrypted storage authentication failed.');
    }
  }

  Future<SecretKey> _key() => _keyFuture ??= _loadOrCreateKey(create: true);

  Future<SecretKey> _loadOrCreateKey({required bool create}) async {
    final stored = await _secureStorage.read(_keyName);
    if (stored != null) {
      final bytes = base64Decode(stored);
      if (bytes.length != 32) {
        throw const FormatException('Invalid private-data encryption key.');
      }
      return SecretKey(bytes);
    }
    if (!create) {
      throw const FormatException('Private-data encryption key is missing.');
    }

    final key = await _cipher.newSecretKey();
    final bytes = await key.extractBytes();
    await _secureStorage.write(_keyName, base64Encode(bytes));
    return SecretKey(bytes);
  }

  Future<SecretKey> _existingKey() =>
      _keyFuture ??= _loadOrCreateKey(create: false);
}
