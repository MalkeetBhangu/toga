import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toga/data/secure/encrypted_private_storage.dart';

import '../support/auth_fakes.dart';

void main() {
  test(
    'encrypts private values and decrypts them with the stored key',
    () async {
      final backend = InMemoryCredentialStorage();
      final storage = EncryptedPrivateStorage(
        backend,
        cipher: AesGcm.with256bits(),
      );
      const value = '{"answers":{"question-1":2}}';

      await storage.write('toga.study.drafts.v1.learner_a', value);

      final raw = backend.values['toga.study.drafts.v1.learner_a']!;
      expect(raw, startsWith('toga.enc.v1:'));
      expect(raw, isNot(contains('question-1')));
      expect(raw, isNot(contains('"answers"')));
      expect(await storage.read('toga.study.drafts.v1.learner_a'), value);
      expect(backend.values, contains('toga.study.encryption.key.v1'));
    },
  );

  test('encrypts an existing plaintext record on first read', () async {
    final backend = InMemoryCredentialStorage();
    const key = 'toga.study.outbox.v1.learner_a';
    const value = '{"answers":{"question-1":1}}';
    backend.values[key] = value;
    final storage = EncryptedPrivateStorage(
      backend,
      cipher: AesGcm.with256bits(),
    );

    expect(await storage.read(key), value);
    expect(backend.values[key], startsWith('toga.enc.v1:'));
    expect(backend.values[key], isNot(contains('question-1')));
  });

  test('rejects a record moved to another owner namespace', () async {
    final backend = InMemoryCredentialStorage();
    final storage = EncryptedPrivateStorage(
      backend,
      cipher: AesGcm.with256bits(),
    );
    await storage.write('toga.study.drafts.v1.learner_a', 'private');
    backend.values['toga.study.drafts.v1.learner_b'] = backend.values.remove(
      'toga.study.drafts.v1.learner_a',
    )!;

    await expectLater(
      storage.read('toga.study.drafts.v1.learner_b'),
      throwsFormatException,
    );
  });

  test('does not replace a missing key when encrypted data exists', () async {
    final backend = InMemoryCredentialStorage();
    final original = EncryptedPrivateStorage(
      backend,
      cipher: AesGcm.with256bits(),
    );
    await original.write('toga.study.drafts.v1.learner_a', 'private');
    backend.values.remove('toga.study.encryption.key.v1');
    final restored = EncryptedPrivateStorage(
      backend,
      cipher: AesGcm.with256bits(),
    );

    await expectLater(
      restored.read('toga.study.drafts.v1.learner_a'),
      throwsFormatException,
    );
    expect(backend.values, isNot(contains('toga.study.encryption.key.v1')));
  });
}
