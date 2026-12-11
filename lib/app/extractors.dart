import 'package:animediabrah_extractors/animediabrah_extractors.dart';

/// Builds the extractor registry. Site-specific plugins register here; the
/// generic HTML parser remains the fallback inside the registry.
ExtractorRegistry createExtractorRegistry() {
  return ExtractorRegistry()..register(SampleSiteExtractor());
}
