/// The intended scope of an export (or "copy") operation.
enum ExportScope { visible, all, urls, domains }

/// The file format for an export operation.
enum ExportFormat { txt, csv }

extension ExportFormatExtension on ExportFormat {
  /// The file extension (without a leading dot).
  String get extension {
    switch (this) {
      case ExportFormat.txt:
        return 'txt';
      case ExportFormat.csv:
        return 'csv';
    }
  }
}
