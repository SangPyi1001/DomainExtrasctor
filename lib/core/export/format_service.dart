import '../extraction/unique_result.dart';
import 'export_models.dart';

/// Formats unique results into TXT or CSV content.
///
/// Pure and side-effect free. Values are never mutated: the original result
/// value (casing, path, query, fragment) is preserved exactly.
class FormatService {
  const FormatService();

  /// Formats [results] according to [format].
  ///
  /// - TXT: one value per line (URLs and domains interleaved in order).
  /// - CSV: a header row plus one row per result with Type / Value / Sources.
  String format(List<UniqueResult> results, ExportFormat format) {
    switch (format) {
      case ExportFormat.txt:
        return _formatTxt(results);
      case ExportFormat.csv:
        return _formatCsv(results);
    }
  }

  String _formatTxt(List<UniqueResult> results) {
    return results.map((UniqueResult r) => r.value).join('\n');
  }

  String _formatCsv(List<UniqueResult> results) {
    const List<String> header = <String>['Type', 'Value', 'Source Files'];
    final List<List<String>> rows = <List<String>>[
      header,
      for (final UniqueResult r in results)
        <String>[
          r.isUrl ? 'URL' : 'Domain',
          r.value,
          r.allSources.join('; '),
        ],
    ];

    final StringBuffer sb = StringBuffer();
    for (final List<String> row in rows) {
      sb.writeln(row.map(_escapeCsvField).join(','));
    }
    return sb.toString().trimRight();
  }

  /// Escapes a single CSV field according to RFC 4180: fields containing a
  /// comma, double quote, or newline are wrapped in quotes and any inner
  /// double quotes are doubled.
  String _escapeCsvField(String field) {
    final bool needsQuotes = field.contains(',') ||
        field.contains('"') ||
        field.contains('\n') ||
        field.contains('\r');
    if (!needsQuotes) return field;
    final String escaped = field.replaceAll('"', '""');
    return '"$escaped"';
  }
}
