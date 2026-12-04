/// A structured HTTP(S) URL match, carrying both the URL value and its exact
/// character offsets within the source text.
///
/// [hostStart]/[hostEnd] delimit the hostname only (excluding scheme, userinfo,
/// port, path, query, and fragment), so downstream consumers can avoid
/// re-emitting a URL's host as a separate bare domain.
class UrlMatch {
  const UrlMatch({
    required this.value,
    required this.start,
    required this.end,
    required this.hostStart,
    required this.hostEnd,
  });

  /// The extracted URL (trailing punctuation trimmed).
  final String value;

  /// Inclusive start offset of the URL within the source text.
  final int start;

  /// Exclusive end offset of the URL within the source text.
  final int end;

  /// Inclusive start offset of the hostname within the source text.
  final int hostStart;

  /// Exclusive end offset of the hostname within the source text.
  final int hostEnd;

  /// The hostname text (e.g. `example.com`, or `[::1]` for IPv6 literals).
  String get host => value.substring(hostStart - start, hostEnd - start);
}
