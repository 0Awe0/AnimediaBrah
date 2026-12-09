/// Public API for AnimediaBrah link extractors.
///
/// Create a new parser by implementing [ContentExtractor] and registering it
/// with [ExtractorRegistry]. See `packages/extractors/README.md` for a walk
/// through a complete example plugin.
library;

export 'src/dio_extractor_client.dart'
    show DioExtractorHttpClient, ExtractorHttpClient, ExtractorResponse;
export 'src/exception.dart' show ExtractorException;
export 'src/extractor.dart' show ContentExtractor;
export 'src/generic_extractor.dart' show GenericHtmlExtractor;
export 'src/models.dart'
    show ExtractedChapter, ExtractedKind, ExtractedPage, ExtractedVideo;
export 'src/registry.dart' show ExtractorRegistry;
export 'src/sample_extractor.dart' show SampleSiteExtractor;
