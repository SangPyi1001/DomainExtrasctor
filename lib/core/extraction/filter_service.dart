import 'scan_models.dart';
import 'unique_result.dart';

/// Filters a set of unique results by type.
///
/// Pure and non-destructive: it never mutates the input list, so switching
/// filters (or returning to "all") always yields the complete original set.
class FilterService {
  const FilterService();

  /// Returns the subset of [results] matching [filter].
  ///
  /// The input list is not modified; a new list is returned.
  List<UniqueResult> filter(
    List<UniqueResult> results,
    ResultFilter filter,
  ) {
    switch (filter) {
      case ResultFilter.all:
        return List<UniqueResult>.of(results);
      case ResultFilter.urls:
        return results
            .where((UniqueResult r) => r.type == ExtractedItemType.url)
            .toList(growable: false);
      case ResultFilter.domains:
        return results
            .where((UniqueResult r) => r.type == ExtractedItemType.domain)
            .toList(growable: false);
    }
  }
}
