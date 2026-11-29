import 'dart:convert';

import '../../domain/learner.dart';
import 'mock_account_seed.g.dart';

final List<MockFixtureAccount> mockFixtureAccounts = List.unmodifiable(
  _decodeFixtureAccounts(),
);

final List<Learner> mockLearners = List.unmodifiable(
  mockFixtureAccounts.map((account) => account.learner),
);

final class MockFixtureAccount {
  const MockFixtureAccount({
    required this.learner,
    required this.accessToken,
    required this.refreshToken,
    required this.rotatedAccessToken,
    required this.rotatedRefreshToken,
  });

  final Learner learner;
  final String accessToken;
  final String refreshToken;
  final String rotatedAccessToken;
  final String rotatedRefreshToken;
}

List<MockFixtureAccount> _decodeFixtureAccounts() {
  final decoded = jsonDecode(embeddedMockAccountSeed);
  if (decoded is! Map<String, Object?> || decoded['accounts'] is! List) {
    throw const FormatException('Invalid embedded mock-account fixture.');
  }

  return (decoded['accounts'] as List<Object?>)
      .map((item) {
        if (item is! Map<String, Object?>) {
          throw const FormatException('Invalid mock account record.');
        }
        final id = _requiredString(item, 'user_id');
        return MockFixtureAccount(
          learner: Learner(id: id, name: _displayName(id)),
          accessToken: _requiredString(item, 'access_token'),
          refreshToken: _requiredString(item, 'refresh_token'),
          rotatedAccessToken: _requiredString(item, 'rotated_access_token'),
          rotatedRefreshToken: _requiredString(item, 'rotated_refresh_token'),
        );
      })
      .toList(growable: false);
}

String _requiredString(Map<String, Object?> value, String field) {
  final text = value[field];
  if (text is! String || text.isEmpty) {
    throw FormatException('Mock account is missing $field.');
  }
  return text;
}

String _displayName(String id) => switch (id) {
  'learner_a' => 'Learner A',
  'learner_b' => 'Learner B',
  _ => id.replaceAll('_', ' '),
};
