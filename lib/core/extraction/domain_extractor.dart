import 'url_match.dart';

/// Extracts bare domain names (no `http://`/`https://` scheme) from text.
///
/// Uses a heuristic public-suffix approach: a curated set of common multi-label
/// TLDs (e.g. `co.uk`, `com.au`) plus the standard single-label TLDs, and a
/// robust hostname label validator. This keeps the engine dependency-free while
/// covering the vast majority of real-world domains.
class DomainExtractor {
  DomainExtractor({List<String>? extraSecondLevelTlds})
    : _secondLevelTlds = <String>{
        ...(_defaultSecondLevelTlds),
        ...?extraSecondLevelTlds,
      };

  static const Set<String> _defaultSecondLevelTlds = <String>{
    // Common public suffixes with a "second-level" TLD (2+ dotted labels at the
    // end). This list is intentionally pragmatic, not exhaustive.
    'co.uk', 'org.uk', 'ac.uk', 'gov.uk', 'me.uk', 'net.uk', 'ltd.uk', 'plc.uk',
    'com.au', 'net.au', 'org.au', 'edu.au', 'gov.au', 'asn.au', 'id.au',
    'co.nz', 'org.nz', 'net.nz', 'ac.nz', 'govt.nz',
    'co.jp', 'ne.jp', 'or.jp', 'ac.jp', 'go.jp',
    'co.in', 'net.in', 'org.in', 'ac.in', 'firm.in', 'gen.in',
    'com.br', 'net.br', 'org.br', 'gov.br',
    'com.cn', 'net.cn', 'org.cn', 'gov.cn', 'edu.cn',
    'com.mx', 'net.mx', 'org.mx', 'gob.mx',
    'com.ar', 'net.ar', 'org.ar',
    'com.hk', 'org.hk', 'net.hk', 'edu.hk', 'gov.hk',
    'co.za', 'org.za', 'net.za', 'gov.za',
    'co.kr', 'or.kr', 'go.kr', 'ne.kr', 're.kr',
    'com.sg', 'net.sg', 'org.sg', 'edu.sg', 'gov.sg',
    'com.tr', 'net.tr', 'org.tr', 'gov.tr',
    'com.tw', 'net.tw', 'org.tw', 'edu.tw', 'gov.tw',
    'com.ua', 'net.ua', 'org.ua', 'gov.ua',
    'co.id', 'net.id', 'or.id', 'web.id', 'ac.id', 'go.id',
    'com.my', 'net.my', 'org.my', 'gov.my', 'edu.my',
    'com.ph', 'net.ph', 'org.ph', 'gov.ph',
    'com.pk', 'net.pk', 'org.pk', 'gov.pk', 'edu.pk',
    'com.vn', 'net.vn', 'org.vn', 'gov.vn', 'edu.vn',
    'com.eg', 'net.eg', 'org.eg', 'gov.eg',
    'co.il', 'org.il', 'net.il', 'gov.il', 'ac.il',
    'co.th', 'or.th', 'net.th', 'go.th', 'ac.th', 'in.th',
  };

  final Set<String> _secondLevelTlds;

  /// Generic (single-label) TLDs used to reject arbitrary dotted strings that
  /// are actually not domains. Kept broad.
  static const Set<String> _genericTlds = <String>{
    'com',
    'org',
    'net',
    'edu',
    'gov',
    'mil',
    'int',
    'info',
    'biz',
    'name',
    'pro',
    'io',
    'co',
    'me',
    'tv',
    'app',
    'dev',
    'online',
    'site',
    'xyz',
    'top',
    'club',
    'shop',
    'store',
    'tech',
    'ai',
    'cloud',
    'digital',
    'agency',
    'media',
    'news',
    'blog',
    'wiki',
    'us',
    'uk',
    'ca',
    'au',
    'nz',
    'jp',
    'in',
    'br',
    'cn',
    'mx',
    'ar',
    'hk',
    'za',
    'kr',
    'sg',
    'tr',
    'tw',
    'ua',
    'id',
    'my',
    'ph',
    'pk',
    'vn',
    'eg',
    'il',
    'th',
    'de',
    'fr',
    'es',
    'it',
    'nl',
    'ru',
    'ch',
    'se',
    'no',
    'fi',
    'pl',
    'be',
    'at',
    'dk',
    'ie',
    'pt',
    'gr',
    'cz',
  };

  /// A regex matching candidate "domain-like" tokens (labels separated by dots).
  static final RegExp _candidatePattern = RegExp(
    r'(?<![@\w.-])'
    r'(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?'
    r'\.)+'
    r'[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?',
  );

  /// Extracts bare domains from [text].
  ///
  /// [excludedHostSpans] should carry the exact hostname spans (from
  /// [UrlExtractor.extractWithSpans]) of URLs already found in [text]. Only
  /// domain candidates overlapping one of those hostname spans are excluded;
  /// identical text appearing elsewhere (e.g. a standalone mention, or inside a
  /// query string) is preserved.
  List<String> extract(
    String text, {
    List<UrlMatch> excludedUrlMatches = const <UrlMatch>[],
  }) {
    final List<String> results = <String>[];

    for (final Match match in _candidatePattern.allMatches(text)) {
      final String candidate = match.group(0)!;

      if (_overlapsAnyHost(match.start, match.end, excludedUrlMatches)) {
        continue;
      }

      if (_isValidDomain(candidate)) {
        results.add(candidate);
      }
    }

    return results;
  }

  /// Returns true when the [start, end) candidate range overlaps the hostname
  /// span of any of the provided URL matches.
  bool _overlapsAnyHost(int start, int end, List<UrlMatch> matches) {
    for (final UrlMatch m in matches) {
      if (start < m.hostEnd && end > m.hostStart) return true;
    }
    return false;
  }

  bool _isValidDomain(String candidate) {
    if (candidate.length < 3) return false;

    final List<String> labels = candidate.split('.');
    if (labels.length < 2) return false;

    for (final String label in labels) {
      if (!_isValidLabel(label)) return false;
    }

    final String last = labels.last;
    if (_isAllDigits(last)) return false;

    final String oneLabel = last.toLowerCase();
    final String twoLabels = labels.length >= 2
        ? '${labels[labels.length - 2].toLowerCase()}.$oneLabel'
        : oneLabel;

    if (_secondLevelTlds.contains(twoLabels)) return true;
    return _genericTlds.contains(oneLabel);
  }

  bool _isValidLabel(String label) {
    if (label.isEmpty || label.length > 63) return false;
    if (label.startsWith('-') || label.endsWith('-')) return false;
    final RegExp valid = RegExp(r'^[a-zA-Z0-9-]+$');
    return valid.hasMatch(label);
  }

  bool _isAllDigits(String s) {
    if (s.isEmpty) return false;
    for (final int unit in s.codeUnits) {
      if (unit < 0x30 || unit > 0x39) return false;
    }
    return true;
  }
}
