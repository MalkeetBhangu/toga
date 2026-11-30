import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:toga/data/secure/encrypted_private_storage.dart';
import 'package:toga/data/secure/platform_credential_storage.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('platform storage persists encrypted private study data', (
    tester,
  ) async {
    final secureBackend = PlatformCredentialStorage.study();
    final storage = EncryptedPrivateStorage(secureBackend);
    final key =
        'toga.study.integration-test.${DateTime.now().microsecondsSinceEpoch}';
    const value = '{"answers":{"synthetic-question":2}}';

    await storage.write(key, value);

    final raw = await secureBackend.read(key);
    expect(raw, startsWith('toga.enc.v1:'));
    expect(raw, isNot(contains('synthetic-question')));
    expect(await storage.read(key), value);

    await storage.delete(key);
  });
}
