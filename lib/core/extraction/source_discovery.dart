import 'dart:io';

import 'package:path/path.dart' as p;

import '../constants/app_constants.dart';
import '../models/scan_source.dart';
import 'scan_models.dart';

/// Discovers the concrete list of `.txt` / `.py` files to process, given the
/// user-selected sources (individual files and/or folders).
///
/// Responsibilities:
///  - Expand folders recursively, collecting only supported files.
///  - Ignore unsupported files.
///  - De-duplicate the same physical file when file/folder selections overlap.
///  - Report inaccessible entries as [ScanIssue] rather than crashing.
class SourceDiscovery {
  const SourceDiscovery();

  /// Resolves [sources] into a de-duplicated list of concrete file paths plus
  /// any issues encountered (e.g. a folder that could not be listed).
  Future<DiscoveryResult> discover(List<ScanSource> sources) async {
    final Map<String, String> found =
        <String, String>{}; // normalizedKey -> path
    final List<ScanIssue> issues = <ScanIssue>[];

    for (final ScanSource source in sources) {
      if (source.path == null || source.path!.trim().isEmpty) {
        issues.add(
          ScanIssue(
            source: source.label,
            message: 'Source has no usable path.',
          ),
        );
        continue;
      }

      try {
        if (source.isFile) {
          _addIfSupported(source.path!, found);
        } else {
          final List<String> folderFiles = await _walkFolder(source.path!);
          for (final String file in folderFiles) {
            _addIfSupported(file, found);
          }
        }
      } on FileSystemException catch (e) {
        issues.add(
          ScanIssue(
            source: source.label,
            message: _folderAccessMessage(source, e),
          ),
        );
      } catch (e) {
        // A generic failure (e.g. an unexpected error mid-stream). We must not
        // crash the whole run; report it and continue with other sources.
        issues.add(
          ScanIssue(
            source: source.label,
            message: 'Could not read folder contents.',
          ),
        );
      }
    }

    return DiscoveryResult(paths: found.values.toList(), issues: issues);
  }

  /// Builds a clear, user-friendly message when a folder cannot be listed.
  ///
  /// On Android, folders selected through the Storage Access Framework (SAF)
  /// do not always have a directly readable filesystem path; this message makes
  /// that limitation explicit rather than silently pretending nothing was read.
  String _folderAccessMessage(ScanSource source, FileSystemException e) {
    final Object? os = e.osError;
    if (os is OSError && os.errorCode == 13 /* EACCES */ ) {
      return 'Folder could not be read. On Android, some folders selected via '
          'the system picker (e.g. cloud or protected storage) are not directly '
          'accessible. Try selecting a folder on local device storage.';
    }
    return 'Cannot access folder: ${e.message}';
  }

  /// Adds [path] to [found] (keyed by a normalized key for de-duplication) if
  /// it exists and has a supported extension. Unsupported files are ignored.
  void _addIfSupported(String path, Map<String, String> found) {
    if (!_hasSupportedExtension(path)) return;

    final String key = _normalizeKey(path);
    found.putIfAbsent(key, () => path);
  }

  /// Recursively lists supported files under [folderPath].
  ///
  /// Throws [FileSystemException] if the folder cannot be accessed so the
  /// caller can report it as an issue rather than silently treating it as empty.
  Future<List<String>> _walkFolder(String folderPath) async {
    final Directory dir = Directory(folderPath);
    if (!await dir.exists()) {
      throw FileSystemException('Folder does not exist', folderPath);
    }

    final List<String> results = <String>[];
    await for (final FileSystemEntity entity in dir.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is File && _hasSupportedExtension(entity.path)) {
        results.add(entity.path);
      }
    }
    return results;
  }

  /// Returns true when [path] has a supported extension (case-insensitive).
  bool _hasSupportedExtension(String path) {
    final String ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    return AppConstants.supportedExtensions.contains(ext);
  }

  /// Normalizes a path into a stable key for de-duplication.
  String _normalizeKey(String path) => p.normalize(path).toLowerCase();
}

/// The output of [SourceDiscovery.discover]: concrete file paths and issues.
class DiscoveryResult {
  const DiscoveryResult({required this.paths, required this.issues});

  final List<String> paths;
  final List<ScanIssue> issues;
}
