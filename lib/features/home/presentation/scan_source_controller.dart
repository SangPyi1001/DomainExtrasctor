import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../../core/constants/app_constants.dart';
import '../../../core/models/scan_source.dart';

/// The outcome of a source-selection operation, surfaced to the UI.
sealed class SelectionResult {
  const SelectionResult();
}

/// Nothing was selected (e.g. the user cancelled the picker).
class SelectionCancelled extends SelectionResult {
  const SelectionCancelled();
}

/// A user-facing error occurred while selecting sources.
class SelectionError extends SelectionResult {
  const SelectionError(this.message);

  final String message;
}

/// Sources were successfully selected (or deduplicated).
class SelectionSuccess extends SelectionResult {
  const SelectionSuccess();
}

/// Manages the set of selected scan sources.
///
/// Keeps selection logic (file/folder picking, validation, de-duplication)
/// separate from the widgets. Exposes a [ValueListenable] of the current
/// selection so the UI can rebuild reactively without a state-management
/// package.
class ScanSourceController extends ChangeNotifier {
  final List<ScanSource> _sources = <ScanSource>[];

  /// The relative import of `flutter/foundation.dart` supplies [ChangeNotifier].
  List<ScanSource> get sources => List<ScanSource>.unmodifiable(_sources);

  bool get hasSources => _sources.isNotEmpty;

  /// Picks multiple `.txt` / `.py` files and merges them into the selection.
  Future<SelectionResult> pickFiles() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: AppConstants.supportedExtensions,
        allowMultiple: true,
      );

      if (result == null || result.files.isEmpty) {
        return const SelectionCancelled();
      }

      int added = 0;
      int rejected = 0;

      for (final PlatformFile file in result.files) {
        final String name = file.name;
        final String? path = file.path ?? file.identifier;

        // Validate extension (case-insensitive) regardless of picker filtering.
        if (!_hasSupportedExtension(name)) {
          rejected++;
          continue;
        }

        final String id = _normalizePath(path ?? name);
        final ScanSource source = ScanSource(
          id: id,
          label: name,
          type: ScanSourceType.file,
          path: path,
        );

        if (!_sources.contains(source)) {
          _sources.add(source);
          added++;
        }
      }

      if (added == 0 && rejected == 0) {
        // Everything was already selected (duplicates).
        notifyListeners();
        return const SelectionSuccess();
      }

      notifyListeners();
      return const SelectionSuccess();
    } catch (e) {
      return SelectionError('Could not select files: $e');
    }
  }

  /// Picks a single folder and adds it to the selection (if not already present).
  Future<SelectionResult> pickFolder() async {
    try {
      final String? directory = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Select Folder',
      );

      if (directory == null || directory.trim().isEmpty) {
        return const SelectionCancelled();
      }

      final String path = directory.trim();
      final String id = _normalizePath(path);
      final ScanSource source = ScanSource(
        id: id,
        label: p.basename(path),
        type: ScanSourceType.folder,
        path: path,
      );

      if (!_sources.contains(source)) {
        _sources.add(source);
        notifyListeners();
      }

      return const SelectionSuccess();
    } catch (e) {
      return SelectionError('Could not select folder: $e');
    }
  }

  /// Removes a single source by identity.
  void remove(ScanSource source) {
    if (_sources.remove(source)) {
      notifyListeners();
    }
  }

  /// Removes every selected source.
  void clear() {
    if (_sources.isEmpty) return;
    _sources.clear();
    notifyListeners();
  }

  /// Returns true when [name] has a supported extension (case-insensitive).
  bool _hasSupportedExtension(String name) {
    final String ext = p.extension(name).replaceFirst('.', '').toLowerCase();
    return AppConstants.supportedExtensions.contains(ext);
  }

  /// Normalizes a path for stable de-duplication across platforms.
  String _normalizePath(String raw) {
    // Use the `path` package to normalize separators and collapse segments.
    return p.normalize(raw).toLowerCase();
  }
}
