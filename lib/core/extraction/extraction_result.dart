import 'scan_models.dart';

/// The complete outcome of an extraction run.
///
/// Carries every extracted item (before final de-duplication, which is a
/// Stage 6 concern) plus any non-fatal issues encountered along the way.
/// Source information is fully preserved on each item.
class ExtractionResult {
  const ExtractionResult({
    this.items = const <ExtractedItem>[],
    this.issues = const <ScanIssue>[],
    this.filesScanned = 0,
  });

  /// All extracted items, in the order they were found.
  final List<ExtractedItem> items;

  /// Non-fatal problems (unreadable files, inaccessible folders, etc.).
  final List<ScanIssue> issues;

  /// The number of files that were successfully read and processed.
  final int filesScanned;

  /// Convenience accessors (note: these count raw occurrences, not uniques —
  /// final de-duplication happens in Stage 6).
  int get urlCount =>
      items.where((ExtractedItem i) => i.type == ExtractedItemType.url).length;
  int get domainCount => items
      .where((ExtractedItem i) => i.type == ExtractedItemType.domain)
      .length;
  int get totalCount => items.length;
}
