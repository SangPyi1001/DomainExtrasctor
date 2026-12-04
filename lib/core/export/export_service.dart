import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import '../extraction/scan_models.dart';
import '../extraction/unique_result.dart';
import 'export_models.dart';
import 'format_service.dart';

/// Signature for the actual file-sharing operation (injectable for tests).
typedef ShareBytes = Future<void> Function(Uint8List bytes, String fileName);

/// Builds export file content and shares it via the OS share sheet.
///
/// Keeps file generation separate from the UI. The actual sharing is delegated
/// to an injectable [ShareBytes] so tests can verify bytes without a device.
class ExportService {
  ExportService({
    FormatService? formatter,
    ShareBytes? share,
  })  : _formatter = formatter ?? const FormatService(),
        _share = share ?? _shareViaSharePlus;

  final FormatService _formatter;
  final ShareBytes _share;

  /// Resolves the list of results for [scope] from the given [all] unique
  /// results and the currently [visible] (filtered+searched) results.
  List<UniqueResult> resolveScope(
    List<UniqueResult> all,
    List<UniqueResult> visible,
    ExportScope scope,
  ) {
    switch (scope) {
      case ExportScope.visible:
        return List<UniqueResult>.of(visible);
      case ExportScope.all:
        return List<UniqueResult>.of(all);
      case ExportScope.urls:
        return all
            .where((UniqueResult r) => r.type == ExtractedItemType.url)
            .toList(growable: false);
      case ExportScope.domains:
        return all
            .where((UniqueResult r) => r.type == ExtractedItemType.domain)
            .toList(growable: false);
    }
  }

  /// Generates a timestamped filename for [format].
  String buildFileName(ExportFormat format, {DateTime? now}) {
    final DateTime t = now ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final String ts = '${t.year}${two(t.month)}${two(t.day)}'
        '_${two(t.hour)}${two(t.minute)}${two(t.second)}';
    return 'domain_extractor_$ts.${format.extension}';
  }

  /// Exports [results] as [format].
  ///
  /// Returns `false` when [results] is empty or the share operation fails.
  Future<bool> export(
    List<UniqueResult> results,
    ExportFormat format, {
    DateTime? now,
  }) async {
    if (results.isEmpty) return false;

    final String content = _formatter.format(results, format);
    final Uint8List bytes = Uint8List.fromList(utf8.encode(content));
    final String name = buildFileName(format, now: now);

    try {
      await _share(bytes, name);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _shareViaSharePlus(Uint8List bytes, String fileName) {
    return SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(bytes, name: fileName, mimeType: _mimeFor(fileName)),
        ],
        fileNameOverrides: <String>[fileName],
      ),
    );
  }

  static String _mimeFor(String fileName) {
    if (fileName.endsWith('.csv')) return 'text/csv';
    return 'text/plain';
  }
}
