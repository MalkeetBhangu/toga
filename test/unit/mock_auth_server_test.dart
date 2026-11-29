import 'package:flutter_test/flutter_test.dart';
import 'package:toga/core/errors.dart';
import 'package:toga/dev/mock/mock_auth_server.dart';
import 'package:toga/dev/mock/mock_learners.dart';

import '../support/auth_fakes.dart';

void main() {
  test(
    'issues the selected fixture pair and invalidates the old refresh token',
    () async {
      final account = mockFixtureAccounts.first;
      final server = MockAuthServer(
        TestClock(),
        InMemoryCredentialStorage(),
        offline: false,
      );

      final initial = await server.post('/auth/session', {
        'fixtureAccount': account.learner.id,
      });
      expect(initial['learnerId'], account.learner.id);
      expect(initial['accessToken'], account.accessToken);
      expect(initial['refreshToken'], account.refreshToken);

      final rotated = await server.post('/auth/refresh', {
        'refreshToken': account.refreshToken,
      });
      expect(rotated['accessToken'], account.rotatedAccessToken);
      expect(rotated['refreshToken'], account.rotatedRefreshToken);
      expect(server.ownerOfAccessToken(account.accessToken), isNull);
      expect(
        server.ownerOfAccessToken(account.rotatedAccessToken),
        account.learner.id,
      );

      await expectLater(
        server.post('/auth/refresh', {'refreshToken': account.refreshToken}),
        throwsA(
          isA<AuthException>().having(
            (error) => error.reason,
            'reason',
            AuthFailureReason.sessionExpired,
          ),
        ),
      );
    },
  );
}
