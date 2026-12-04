import 'scan_models.dart';
import 'unique_result.dart';

/// De-duplicates raw extracted items into unique results.
///
/// Responsibilities:
///  - Normalize URLs (case-insensitive scheme/host, default-port removal)
///    and domains (case-insensitive) into a stable identity key.
///  - Preserve the original display value from the first occurrence.
///  - Preserve every source file in which a result was found.
///  - Keep deterministic, first-occurrence ordering.
///
/// URLs and domains are kept strictly separate (never merged across types).
class DedupService {
  const DedupService();

  /// Matches the scheme + authority portion of a URL for targeted normalization.
  /// Groups: 1 = scheme, 2 = optional userinfo, 3 = host (name/IPv4/[IPv6]),
  /// 4 = optional port, 5 = the remainder (path/query/fragment) verbatim.
  static final RegExp _urlParts = RegExp(
    r'^([a-zA-Z][a-zA-Z0-9+.-]*)://'
    r'(?:([^@/?#]*)@)?'
    r'(\[[^\]]+\]|[a-zA-Z0-9.-]+|[0-9.]+)'
    r'(:[0-9]{1,5})?'
    r'(.*)$',
  );

  /// De-duplicates [items] into a deterministic list of [UniqueResult]s.
  List<UniqueResult> deduplicate(List<ExtractedItem> items) {
    // A LinkedHashMap preserves first-insertion order, giving deterministic
    // first-occurrence ordering.
    final Map<String, _Accumulator> byKey = <String, _Accumulator>{};

    for (final ExtractedItem item in items) {
      final String key = normalize(item);
      final _Accumulator acc = byKey.putIfAbsent(
        key,
        () => _Accumulator(first: item),
      );
      acc.addSource(item.sourceFile);
    }

    return byKey.values
        .map((_Accumulator acc) {
          return UniqueResult(
            value: acc.first.value,
            type: acc.first.type,
            primarySource: acc.first.sourceFile,
            allSources: acc.sources.toList(growable: false),
          );
        })
        .toList(growable: false);
  }

  /// Produces a stable, normalized key for an [ExtractedItem].
  ///
  /// The key distinguishes URL vs domain (via type) and normalizes casing and
  /// default ports so that semantically-equivalent values collapse together.
  String normalize(ExtractedItem item) {
    switch (item.type) {
      case ExtractedItemType.url:
        return 'url:${_normalizeUrl(item.value)}';
      case ExtractedItemType.domain:
        return 'domain:${_normalizeDomain(item.value)}';
    }
  }

  /// Normalizes a domain to a stable, case-insensitive key.
  String _normalizeDomain(String domain) {
    return domain.trim().toLowerCase();
  }

  /// Normalizes a URL to a stable key without changing its meaning.
  ///
  /// - Lowercases the scheme and hostname only.
  /// - Removes default ports (`:80` for http, `:443` for https).
  /// - Preserves userinfo, path, query, and fragment verbatim.
  /// - Falls back to the trimmed original (no lowercasing) when it can't be
  ///   parsed, so meaningful path/query/fragment casing is never altered.
  String _normalizeUrl(String url) {
    final String trimmed = url.trim();
    final Match? m = _urlParts.firstMatch(trimmed);
    if (m == null) {
      // Not structured as scheme://authority/... — use the value as-is to
      // avoid unsafe normalization of an unparseable string.
      return trimmed;
    }

    final String scheme = m.group(1)!.toLowerCase();
    final String userInfo = m.group(2) ?? '';
    final String host = m.group(3)!.toLowerCase();
    final String portGroup = m.group(4) ?? '';
    final String rest = m.group(5)!; // path/query/fragment — verbatim.

    // Drop the port when it is the scheme's default.
    String port = portGroup;
    if (portGroup.isNotEmpty) {
      final int? portNum = int.tryParse(portGroup.substring(1));
      if ((scheme == 'http' && portNum == 80) ||
          (scheme == 'https' && portNum == 443)) {
        port = '';
      }
    }

    final String userInfoPart = userInfo.isEmpty ? '' : '$userInfo@';
    return '$scheme://$userInfoPart$host$port$rest';
  }
}

/// Tracks the first occurrence plus the ordered set of source files for a key.
class _Accumulator {
  _Accumulator({required this.first});

  final ExtractedItem first;
  final List<String> sources = <String>[];

  void addSource(String source) {
    if (!sources.contains(source)) {
      sources.add(source);
    }
  }
}
