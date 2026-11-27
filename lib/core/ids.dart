/// Helpers for normalizing and validating learner identifiers.
abstract final class Ids {
  /// Normalizes user-entered learner identifiers for lookup and namespacing.
  static String normalizeLearnerId(String raw) => raw.trim().toLowerCase();

  /// Builds a storage key scoped to a specific learner ID.
  static String namespacedKey(String learnerId, String key) {
    final normalized = normalizeLearnerId(learnerId);
    assert(normalized.isNotEmpty, 'learnerId must not be empty');
    return 'learner::$normalized::$key';
  }
}
