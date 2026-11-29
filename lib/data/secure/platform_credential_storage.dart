import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/errors.dart';
import 'token_store.dart';

final class PlatformCredentialStorage implements SecureCredentialStorage {
  PlatformCredentialStorage({required String namespace})
    : this._(namespace, commitStudyWrites: false);

  PlatformCredentialStorage.study()
    : this._('toga.study', commitStudyWrites: true);

  PlatformCredentialStorage._(
    String namespace, {
    required bool commitStudyWrites,
  }) : _storage = FlutterSecureStorage(
         aOptions: AndroidOptions(
           storageNamespace: namespace,
           resetOnError: false,
         ),
         iOptions: IOSOptions(
           accountName: namespace,
           accessibility: KeychainAccessibility.unlocked_this_device,
         ),
       ),
       _commitStudyWrites = commitStudyWrites;

  final FlutterSecureStorage _storage;
  final bool _commitStudyWrites;
  static const _studyStorageChannel = MethodChannel('toga/study_storage');

  @override
  Future<String?> read(String key) => _run(() => _storage.read(key: key));

  @override
  Future<void> write(String key, String value) =>
      _mutate(() => _storage.write(key: key, value: value));

  @override
  Future<void> delete(String key) => _mutate(() => _storage.delete(key: key));

  Future<void> _mutate(Future<void> Function() operation) => _run(() async {
    await operation();
    if (_commitStudyWrites &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      await _studyStorageChannel.invokeMethod<void>('flush');
    }
  });

  Future<T> _run<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on PlatformException {
      throw _unavailable;
    } on MissingPluginException {
      throw _unavailable;
    }
  }

  static const _unavailable = AuthException(
    AuthFailureReason.secureStorageUnavailable,
    'Secure storage is unavailable. Unlock this device and try again.',
  );
}
