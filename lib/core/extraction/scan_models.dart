/// Data models used by the extraction engine.
///
/// Kept separate from the UI layer.
library;

/// A single extracted item (either a URL or a bare domain).
class ExtractedItem {
  const ExtractedItem({
    required this.value,
    required this.type,
    required this.sourceFile,
  });

  /// The extracted textual value (a URL or a domain).
  final String value;

  /// Whether this item is a [ExtractedItemType.url] or a bare domain.
  final ExtractedItemType type;

  /// The name (or path) of the file the item was found in.
  final String sourceFile;

  @override
  String toString() =>
      'ExtractedItem(type: $type, value: $value, sourceFile: $sourceFile)';
}

/// The kind of extracted value.
enum ExtractedItemType { url, domain }

/// A non-fatal problem that occurred while processing a specific source
/// (e.g. an unreadable file or inaccessible folder).
class ScanIssue {
  const ScanIssue({
    required this.source,
    required this.message,
  });

  /// The source (file path, folder path, or friendlier label) involved.
  final String source;

  /// A human-readable description of the problem.
  final String message;

  @override
  String toString() => 'ScanIssue(source: $source, message: $message)';
}
