import 'models.dart';

/// The contract every site parser implements.
///
/// Add a new site by implementing this interface in your own package or app
/// plugin, then register it with an [ExtractorRegistry]. Core app code never
/// needs to change.
abstract interface class ContentExtractor {
  /// Stable id used in logs and library rows, for example `generic-html`.
  String get id;

  /// Friendly name shown in settings.
  String get displayName;

  /// Short description of what the parser understands.
  String get description;

  /// Whether this parser should handle [uri]. Return true only for hosts the
  /// parser actually supports; the registry falls back to the generic parser.
  bool canHandle(Uri uri);

  /// Fetches and parses [uri].
  ///
  /// Implementations must only read public pages. They must not bypass DRM,
  /// paywalls, logins, or rate limits.
  Future<ExtractedPage> extract(Uri uri);
}
