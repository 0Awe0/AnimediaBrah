import 'dio_extractor_client.dart';
import 'extractor.dart';
import 'generic_extractor.dart';
import 'models.dart';

/// Chooses the first registered extractor that claims a URL, with a generic
/// HTML fallback for everything else.
class ExtractorRegistry {
  ExtractorRegistry({ContentExtractor? fallback})
    : _fallback = fallback ?? GenericHtmlExtractor();

  final ContentExtractor _fallback;
  final List<ContentExtractor> _extractors = [];

  List<ContentExtractor> get extractors => List.unmodifiable(_extractors);

  ContentExtractor get fallback => _fallback;

  /// Registers a parser. Ids are unique; registering the same id again
  /// replaces the earlier parser, which makes hot reload and user plugins
  /// predictable.
  void register(ContentExtractor extractor) {
    _extractors.removeWhere((existing) => existing.id == extractor.id);
    _extractors.add(extractor);
  }

  ContentExtractor extractorFor(Uri uri) {
    for (final extractor in _extractors) {
      if (extractor.canHandle(uri)) {
        return extractor;
      }
    }
    return _fallback;
  }

  Future<ExtractedPage> extract(Uri uri) => extractorFor(uri).extract(uri);

  /// Convenience for apps that want the generic parser explicitly.
  static ContentExtractor generic() => GenericHtmlExtractor();
}

/// The default client used by [GenericHtmlExtractor].
ContentExtractor defaultGenericExtractor() =>
    GenericHtmlExtractor(client: DioExtractorHttpClient());
