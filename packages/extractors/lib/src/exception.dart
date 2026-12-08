/// A failure that can be shown to the user without leaking internals.
class ExtractorException implements Exception {
  const ExtractorException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'ExtractorException: $message';
}
