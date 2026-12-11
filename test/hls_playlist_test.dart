import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/domain/services/hls_playlist.dart';

void main() {
  final base = Uri.parse('https://cdn.example.com/show/master.m3u8');

  test('parses a master playlist and picks the highest bandwidth', () {
    final playlist = parseHlsPlaylist('''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=500000,RESOLUTION=640x360
low/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=2500000,RESOLUTION=1920x1080
high/index.m3u8
''', base);

    expect(playlist.isMaster, isTrue);
    expect(playlist.variants, hasLength(2));
    expect(
      playlist.bestVariant!.uri.toString(),
      'https://cdn.example.com/show/high/index.m3u8',
    );
    expect(playlist.segments, isEmpty);
  });

  test('parses segments, durations, and init sections', () {
    final playlist = parseHlsPlaylist('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:8
#EXT-X-MAP:URI="init.mp4"
#EXTINF:7.5,
seg_1.ts
#EXTINF:8.0,
seg_2.ts
#EXT-X-ENDLIST
''', base);

    expect(playlist.isMaster, isFalse);
    expect(
      playlist.initSegments.single.toString(),
      'https://cdn.example.com/show/init.mp4',
    );
    expect(playlist.segments.map((segment) => segment.uri.toString()), [
      'https://cdn.example.com/show/seg_1.ts',
      'https://cdn.example.com/show/seg_2.ts',
    ]);
    expect(playlist.segments.map((segment) => segment.duration), [7.5, 8.0]);
    expect(playlist.encrypted, isFalse);
  });

  test('detects encrypted playlists without trying to decrypt them', () {
    final playlist = parseHlsPlaylist('''
#EXTM3U
#EXT-X-KEY:METHOD=SAMPLE-AES,URI="skd://key"
#EXTINF:8.0,
seg_1.ts
''', base);

    expect(playlist.encrypted, isTrue);
  });

  test('absolute segment URLs are kept as-is', () {
    final playlist = parseHlsPlaylist('''
#EXTM3U
#EXTINF:4,
https://other.example.com/part.ts
''', base);

    expect(
      playlist.segments.single.uri.toString(),
      'https://other.example.com/part.ts',
    );
  });
}
