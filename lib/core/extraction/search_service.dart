import 'unique_result.dart';

/// Applies a free-text query to a set of unique results.
///
/// Pure and non-destructive. Search is case-insensitive and trims leading and
/// trailing whitespace from the query.
class SearchService {
  const SearchService();

  /// Returns the subset of [results] whose [UniqueResult.value] contains
  /// [query] (case-insensitively).
  ///
  /// A blank/whitespace-only query returns all [results] unchanged.
  List<UniqueResult> search(List<UniqueResult> results, String query) {
    final String q = query.trim();
    if (q.isEmpty) {
      return List<UniqueResult>.of(results);
    }

    final String lower = q.toLowerCase();
    return results
        .where((UniqueResult r) => r.value.toLowerCase().contains(lower))
        .toList(growable: false);
  }
}
