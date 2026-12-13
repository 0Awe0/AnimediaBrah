/// Turns whatever the user pasted into a safe http(s) [Uri], or null.
///
/// Accepts bare hosts such as `example.com/story` and trims surrounding
/// whitespace. Anything that is not a web address is rejected, so callers can
/// show one consistent message.
Uri? normalizeWebUri(String input) {
  final raw = input.trim();
  if (raw.isEmpty || raw.contains(RegExp(r'\s'))) {
    return null;
  }

  var uri = Uri.tryParse(raw);
  if (uri != null && !uri.hasScheme) {
    uri = Uri.tryParse('https://$raw');
  }

  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return null;
  }

  if (uri.host.isEmpty) {
    return null;
  }

  return uri;
}

/// Finds the first web address inside shared or copied text.
///
/// Sharing sheets and clipboards often include a title around the URL, so a
/// plain [normalizeWebUri] is tried first and then a small URL scan.
Uri? webUriFromText(String text) {
  final direct = normalizeWebUri(text);
  if (direct != null) {
    return direct;
  }

  final match = RegExp(r'https?://[^\s<>"]+').firstMatch(text);
  if (match == null) {
    return null;
  }

  var candidate = match.group(0)!;
  while (candidate.isNotEmpty &&
      '.,;:!?)]}\'"'.contains(candidate[candidate.length - 1])) {
    candidate = candidate.substring(0, candidate.length - 1);
  }

  return normalizeWebUri(candidate);
}

/// Route location for opening a link in Brave or reviewing it for import.
String browseLocationFor(Uri uri, {bool importOnly = false}) {
  return Uri(
    path: '/browse',
    queryParameters: {'url': uri.toString(), if (importOnly) 'import': '1'},
  ).toString();
}
