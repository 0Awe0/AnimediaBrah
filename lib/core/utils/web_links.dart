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
