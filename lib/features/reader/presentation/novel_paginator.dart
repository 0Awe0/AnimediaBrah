/// Splits chapter text into page-sized chunks at paragraph and word edges.
///
/// This is deliberately approximate: exact pagination depends on the device
/// font, so the reader keeps pages a little shorter than the viewport. The
/// result is stable across builds, which keeps resume positions meaningful.
List<String> paginateNovelText(String text, {int targetLength = 1500}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) {
    return const [''];
  }
  if (trimmed.length <= targetLength) {
    return [trimmed];
  }

  final pages = <String>[];
  final buffer = StringBuffer();

  void flush() {
    final page = buffer.toString().trim();
    if (page.isNotEmpty) {
      pages.add(page);
    }
    buffer.clear();
  }

  for (final raw in trimmed.split(RegExp(r'\n\s*\n'))) {
    final paragraph = raw.trim();
    if (paragraph.isEmpty) {
      continue;
    }

    if (buffer.isEmpty) {
      if (paragraph.length <= targetLength) {
        buffer.write(paragraph);
        continue;
      }
      final chunks = _splitLong(paragraph, targetLength);
      for (var index = 0; index < chunks.length - 1; index++) {
        pages.add(chunks[index]);
      }
      buffer.write(chunks.last);
      continue;
    }

    final combinedLength = buffer.length + 2 + paragraph.length;
    if (combinedLength <= targetLength) {
      buffer
        ..write('\n\n')
        ..write(paragraph);
      continue;
    }

    flush();
    if (paragraph.length <= targetLength) {
      buffer.write(paragraph);
      continue;
    }
    final chunks = _splitLong(paragraph, targetLength);
    for (var index = 0; index < chunks.length - 1; index++) {
      pages.add(chunks[index]);
    }
    buffer.write(chunks.last);
  }

  flush();
  return pages.isEmpty ? [trimmed] : pages;
}

/// Splits a long paragraph near word boundaries.
List<String> _splitLong(String paragraph, int targetLength) {
  final chunks = <String>[];
  var start = 0;
  while (start < paragraph.length) {
    var end = (start + targetLength).clamp(0, paragraph.length);
    if (end < paragraph.length) {
      final space = paragraph.lastIndexOf(' ', end);
      if (space > start + targetLength ~/ 2) {
        end = space;
      }
    }
    final chunk = paragraph.substring(start, end).trim();
    if (chunk.isNotEmpty) {
      chunks.add(chunk);
    }
    start = end;
    while (start < paragraph.length && paragraph[start] == ' ') {
      start++;
    }
  }
  return chunks.isEmpty ? [paragraph] : chunks;
}
