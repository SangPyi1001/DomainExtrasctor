/// Distinguishes the two kinds of scannable sources.
enum ScanSourceType { file, folder }

/// A user-selected source for a scan: either a single file or a folder.
///
/// The [id] is a stable, normalized key used for de-duplication. For files it
/// is the absolute path; for folders it is the directory path. [label] is the
/// friendly display name.
class ScanSource {
  const ScanSource({
    required this.id,
    required this.label,
    required this.type,
    this.path,
  });

  /// Stable, normalized identifier used to prevent duplicate selection.
  final String id;

  /// Human-readable name (file name or folder name).
  final String label;

  /// Whether this source is a [ScanSourceType.file] or a folder.
  final ScanSourceType type;

  /// The on-disk path. May be null on platforms where paths are unavailable
  /// (e.g. web). Consumers must validate before reading.
  final String? path;

  bool get isFile => type == ScanSourceType.file;
  bool get isFolder => type == ScanSourceType.folder;

  @override
  bool operator ==(Object other) =>
      other is ScanSource && other.id.toLowerCase() == id.toLowerCase();

  @override
  int get hashCode => id.toLowerCase().hashCode;
}
