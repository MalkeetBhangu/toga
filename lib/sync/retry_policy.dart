abstract final class SubmissionRetryPolicy {
  static const attempts = 3;
  static const budget = Duration(seconds: 10);
  static const timeout = Duration(seconds: 4);

  static Duration delay(int failedAttempt) =>
      Duration(milliseconds: 200 * failedAttempt);
}
