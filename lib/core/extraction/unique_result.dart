import 'scan_models.dart';

/// A de-duplicated result: a single unique URL or domain, preserved from its
/// first occurrence, along with every source file in which it was found.
class UniqueResult {
  const UniqueResult({
    required this.value,
    required this.type,
    required this.primarySource,
    required this.allSources,
  });

  /// The display value (from the first occurrence, preserving original casing).
  final String value;

  /// Whether this is a [ExtractedItemType.url] or a bare domain.
  final ExtractedItemType type;

  /// The first source file in which this result was found.
  final String primarySource;

  /// Every source file in which this result was found (ordered by first
  /// occurrence, no duplicates).
  final List<String> allSources;

  bool get isUrl => type == ExtractedItemType.url;
  bool get isDomain => type == ExtractedItemType.domain;

  @override
  String toString() =>
      'UniqueResult(type: $type, value: $value, sources: $allSources)';
}

/// The kinds of result filtering that can be applied to a unique result set.
enum ResultFilter { all, urls, domains }
