import 'dart:convert';
import 'dart:io';

import 'scan_models.dart';

/// Reads text content from files safely.
///
/// Handles empty files, decode errors, and unreadable files without throwing
/// to callers that need to continue processing other files.
class FileReader {
  const FileReader();

  /// Reads [path] as UTF-8 text.
  ///
  /// Returns `null` (and records an issue) when the file cannot be read.
  /// An empty file yields an empty string (valid, produces no items).
  Future<ReadResult?> read(String path) async {
    final List<ScanIssue> issues = <ScanIssue>[];

    try {
      final File file = File(path);
      if (!await file.exists()) {
        issues.add(ScanIssue(source: path, message: 'File does not exist'));
        return ReadResult(content: null, issues: issues);
      }

      final List<int> bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        return ReadResult(content: '', issues: issues);
      }

      // Decode as UTF-8, falling back to Latin-1 if the bytes are not valid
      // UTF-8 (e.g. some legacy `.py`/`.txt` files use other encodings).
      try {
        return ReadResult(content: utf8.decode(bytes), issues: issues);
      } on FormatException {
        return ReadResult(content: latin1.decode(bytes), issues: issues);
      }
    } catch (e) {
      issues.add(ScanIssue(source: path, message: 'Could not read file'));
      return ReadResult(content: null, issues: issues);
    }
  }
}

/// The result of a single file read.
class ReadResult {
  const ReadResult({required this.content, required this.issues});

  /// Decoded text, or `null` if the file could not be read.
  final String? content;

  final List<ScanIssue> issues;
}
