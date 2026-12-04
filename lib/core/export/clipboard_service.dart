import 'package:flutter/services.dart';

/// Writes plain text to the system clipboard.
abstract interface class ClipboardWriter {
  Future<void> writeText(String text);
}

/// The default clipboard writer backed by Flutter's [Clipboard] API.
class SystemClipboardWriter implements ClipboardWriter {
  const SystemClipboardWriter();

  @override
  Future<void> writeText(String text) {
    return Clipboard.setData(ClipboardData(text: text));
  }
}

/// Copies values to the clipboard through an injectable [ClipboardWriter].
///
/// Kept free of UI concerns so it can be unit-tested with a mock writer.
class ClipboardService {
  const ClipboardService({ClipboardWriter? writer})
      : _writer = writer ?? const SystemClipboardWriter();

  final ClipboardWriter _writer;

  /// Copies [values] to the clipboard, one value per line, in the given order.
  ///
  /// Returns `false` when [values] is empty or when the clipboard write fails.
  Future<bool> copyAll(List<String> values) async {
    if (values.isEmpty) return false;
    return _writeSafely(values.join('\n'));
  }

  /// Copies a single [value] (verbatim, no added whitespace).
  ///
  /// Returns `false` when [value] is empty or when the clipboard write fails.
  Future<bool> copySingle(String value) async {
    if (value.isEmpty) return false;
    return _writeSafely(value);
  }

  /// Writes [text], converting any failure into a `false` result rather than
  /// an uncaught exception so callers can surface a clear error message.
  Future<bool> _writeSafely(String text) async {
    try {
      await _writer.writeText(text);
      return true;
    } catch (_) {
      return false;
    }
  }
}
