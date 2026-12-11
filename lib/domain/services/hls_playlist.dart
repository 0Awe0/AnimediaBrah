/// A media segment in an HLS playlist.
class HlsSegment {
  const HlsSegment({required this.uri, this.duration = 10});

  final Uri uri;
  final double duration;
}

/// A variant stream advertised by an HLS master playlist.
class HlsVariant {
  const HlsVariant({required this.uri, required this.bandwidth});

  final Uri uri;
  final int bandwidth;
}

/// Parsed HLS playlist. A master playlist has [variants], a media playlist has
/// [segments].
class HlsPlaylist {
  const HlsPlaylist({
    this.variants = const [],
    this.segments = const [],
    this.initSegments = const [],
    this.encrypted = false,
  });

  final List<HlsVariant> variants;
  final List<HlsSegment> segments;
  final List<Uri> initSegments;

  /// True when the playlist uses a non-`NONE` encryption method. The app does
  /// not attempt to bypass DRM or encryption.
  final bool encrypted;

  bool get isMaster => variants.isNotEmpty;

  HlsVariant? get bestVariant {
    if (variants.isEmpty) {
      return null;
    }
    return variants.reduce(
      (best, next) => next.bandwidth > best.bandwidth ? next : best,
    );
  }
}

/// Parses a master or media playlist relative to [baseUri].
HlsPlaylist parseHlsPlaylist(String source, Uri baseUri) {
  final variants = <HlsVariant>[];
  final segments = <HlsSegment>[];
  final initSegments = <Uri>[];
  var encrypted = false;

  var pendingBandwidth = 0;
  var awaitingVariant = false;
  var pendingDuration = 10.0;

  for (final rawLine in source.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty) {
      continue;
    }

    if (line.startsWith('#EXT-X-STREAM-INF:')) {
      pendingBandwidth = _attributeInt(line, 'BANDWIDTH') ?? 0;
      awaitingVariant = true;
      continue;
    }

    if (line.startsWith('#EXT-X-KEY:') ||
        line.startsWith('#EXT-X-SESSION-KEY:')) {
      final method = _attribute(line, 'METHOD')?.toUpperCase();
      if (method != null && method != 'NONE') {
        encrypted = true;
      }
      continue;
    }

    if (line.startsWith('#EXT-X-MAP:')) {
      final uri = _attribute(line, 'URI');
      if (uri != null && uri.isNotEmpty) {
        initSegments.add(baseUri.resolve(uri));
      }
      continue;
    }

    if (line.startsWith('#EXTINF:')) {
      pendingDuration = _parseDuration(line.substring(8)) ?? 10;
      continue;
    }

    if (line.startsWith('#')) {
      continue;
    }

    final resolved = baseUri.resolve(line);
    if (awaitingVariant) {
      variants.add(HlsVariant(uri: resolved, bandwidth: pendingBandwidth));
      awaitingVariant = false;
    } else {
      segments.add(HlsSegment(uri: resolved, duration: pendingDuration));
      pendingDuration = 10;
    }
  }

  return HlsPlaylist(
    variants: variants,
    segments: segments,
    initSegments: initSegments,
    encrypted: encrypted,
  );
}

String? _attribute(String line, String name) {
  final match = RegExp('$name="([^"]*)"').firstMatch(line);
  if (match != null) {
    return match.group(1);
  }
  final bare = RegExp('$name=([^,]+)').firstMatch(line);
  return bare?.group(1)?.trim();
}

int? _attributeInt(String line, String name) =>
    int.tryParse(_attribute(line, name) ?? '');

double? _parseDuration(String raw) {
  final comma = raw.indexOf(',');
  final value = comma >= 0 ? raw.substring(0, comma) : raw;
  return double.tryParse(value.trim());
}
