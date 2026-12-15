/// A failure that can be shown to the user without leaking internals.
class ExtractorException implements Exception {
  const ExtractorException(
    this.message, {
    this.cause,
    this.statusCode,
    this.retryAfter,
  });

  final String message;
  final Object? cause;

  /// HTTP status code when the failure was an HTTP response.
  final int? statusCode;

  /// Server-requested delay from a `Retry-After` header, when present.
  final Duration? retryAfter;

  bool get isRateLimited => statusCode == 429 || statusCode == 503;

  @override
  String toString() => 'ExtractorException: $message';
}
