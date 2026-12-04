import 'url_match.dart';

/// Extracts `http://` and `https://` URLs from arbitrary text.
class UrlExtractor {
  /// Regex matching HTTP(S) URLs. The hostname is captured in named group
  /// `host` so its exact offsets can be recovered from a [Match].
  ///
  /// Matches:
  ///  - scheme (http/https)
  ///  - optional userinfo (`user:password@`)
  ///  - host (subdomains, IPv4, bracketed IPv6, localhost)
  ///  - optional port
  ///  - optional path, query, and fragment
  static final RegExp _urlPattern = RegExp(
    r"\bhttps?://"
    r"(?:[^\s/$.?#][^\s/]*@)?" // optional userinfo
    r"(?<host>"
    r"\[[0-9a-fA-F:.]+\]" // IPv6 literal
    r"|(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?" // hostname
    r"|localhost"
    r"|[0-9]{1,3}(?:\.[0-9]{1,3}){3}" // IPv4
    r")"
    r"(?::[0-9]{1,5})?" // port
    r"(?:[/?#][^\s<>()]*)?", // path/query/fragment
    caseSensitive: false,
  );

  /// Trailing characters that should never be considered part of a URL.
  static const Set<int> _trailingPunctuation = <int>{
    0x2E, // .
    0x2C, // ,
    0x3B, // ;
    0x3A, // :
    0x21, // !
    0x3F, // ?
    0x29, // )
    0x5D, // ]
    0x7D, // }
    0x27, // '
    0x22, // "
    0x3E, // >
  };

  /// Extracts all HTTP/HTTPS URLs from [text], trimming trailing punctuation.
  ///
  /// Convenience wrapper that returns just the URL strings. Use
  /// [extractWithSpans] when hostname offsets are also required.
  List<String> extract(String text) {
    return extractWithSpans(text)
        .map((UrlMatch m) => m.value)
        .toList(growable: false);
  }

  /// Extracts URLs from [text] along with their exact value and hostname spans.
  ///
  /// The returned [UrlMatch] instances expose [UrlMatch.start]/[UrlMatch.end]
  /// (the URL span) and [UrlMatch.hostStart]/[UrlMatch.hostEnd] (the hostname
  /// span), allowing precise exclusion of only the in-URL hostname occurrence.
  List<UrlMatch> extractWithSpans(String text) {
    final List<UrlMatch> results = <UrlMatch>[];

    for (final Match match in _urlPattern.allMatches(text)) {
      final String raw = match.group(0)!;

      final String host = match.group(1)!;

      // Compute the host's offset within the raw match (skipping userinfo).
      final int hostOffsetInMatch = _hostOffsetInRaw(raw);
      final bool isIpv6Host = host.startsWith('[') && host.endsWith(']');

      final String cleaned = _trimTrailingPunctuation(
        raw,
        protectHostBracket: isIpv6Host,
        hostEndOffsetInMatch: hostOffsetInMatch + host.length,
      );
      if (cleaned.isEmpty) continue;

      final int hostStart = match.start + hostOffsetInMatch;
      final int hostEnd = hostStart + host.length;

      final int trailingTrimmed = raw.length - cleaned.length;
      final int urlEnd = match.end - trailingTrimmed;

      results.add(
        UrlMatch(
          value: cleaned,
          start: match.start,
          end: urlEnd,
          hostStart: hostStart,
          hostEnd: hostEnd,
        ),
      );
    }

    return results;
  }

  /// Removes trailing punctuation characters that commonly follow URLs in text
  /// (closing brackets, commas, periods at sentence boundaries, etc.).
  ///
  /// When [protectHostBracket] is true, a `]` that is exactly the closing
  /// bracket of a bracketed IPv6 host (at [hostEndOffsetInMatch]) is preserved
  /// rather than trimmed.
  String _trimTrailingPunctuation(
    String url, {
    required bool protectHostBracket,
    required int hostEndOffsetInMatch,
  }) {
    int end = url.length;
    while (end > 0) {
      final int code = url.codeUnitAt(end - 1);
      final bool isProtectedBracket =
          protectHostBracket &&
          code == 0x5D /* ] */ &&
          end == hostEndOffsetInMatch;
      if (isProtectedBracket) {
        break; // The ']' is the IPv6 host's own closing bracket — keep it.
      }
      if (!_trailingPunctuation.contains(code)) {
        break;
      }
      end--;
    }
    return url.substring(0, end);
  }

  /// Computes the offset (within a raw matched URL string) where the hostname
  /// begins — immediately after `://`, skipping any optional userinfo that ends
  /// in `@`.
  int _hostOffsetInRaw(String raw) {
    final int schemeEnd = raw.indexOf('://') + 3;

    // Authority ends at the first '/', '?', or '#' after the scheme, or at the
    // end of the string.
    int authorityEnd = raw.length;
    for (final int code in <int>[0x2F /* / */, 0x3F /* ? */, 0x23 /* # */]) {
      final int idx = raw.indexOf(String.fromCharCode(code), schemeEnd);
      if (idx != -1 && idx < authorityEnd) {
        authorityEnd = idx;
      }
    }

    final String authority = raw.substring(schemeEnd, authorityEnd);
    final int at = authority.lastIndexOf('@');
    // If userinfo is present, the host starts after the last '@'; otherwise it
    // starts immediately after the scheme separator.
    return at == -1 ? schemeEnd : schemeEnd + at + 1;
  }
}
