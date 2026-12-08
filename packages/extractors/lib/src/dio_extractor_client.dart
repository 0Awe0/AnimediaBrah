import 'package:dio/dio.dart';

import 'exception.dart';

/// A fetched HTML page. [uri] is the final URL after redirects, used to resolve
/// relative links and images.
class ExtractorResponse {
  const ExtractorResponse({
    required this.uri,
    required this.body,
    this.contentType,
  });

  final Uri uri;
  final String body;
  final String? contentType;
}

/// Small seam so extractors can be tested without the network.
abstract interface class ExtractorHttpClient {
  Future<ExtractorResponse> get(Uri uri);
}

/// Dio-backed client with friendly timeouts and a transparent user agent.
class DioExtractorHttpClient implements ExtractorHttpClient {
  DioExtractorHttpClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 20),
              followRedirects: true,
              maxRedirects: 5,
              responseType: ResponseType.plain,
              headers: const {
                'User-Agent':
                    'AnimediaBrah/0.2 (link importer; respects site terms)',
                'Accept': 'text/html,application/xhtml+xml',
              },
            ),
          );

  final Dio _dio;

  @override
  Future<ExtractorResponse> get(Uri uri) async {
    try {
      final response = await _dio.getUri<String>(uri);
      return ExtractorResponse(
        uri: response.realUri,
        body: response.data ?? '',
        contentType: response.headers.value(Headers.contentTypeHeader),
      );
    } on DioException catch (error) {
      throw ExtractorException(
        "Couldn't open that link. Check it and try again.",
        cause: error,
      );
    }
  }
}
