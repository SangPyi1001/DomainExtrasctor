import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Computes and verifies SHA-256 checksums for APK download integrity.
class Checksum {
  const Checksum();

  /// Computes the SHA-256 hex digest of [bytes].
  static String sha256Hex(List<int> bytes) {
    return sha256.convert(bytes).toString();
  }

  /// Parses a `checksums.txt` file body and returns a map of filename -> hex
  /// digest, ignoring blank lines and comment lines (starting with `#`).
  ///
  /// Supports two common formats:
  ///   - `<hex>  <filename>` (sha256sum output)
  ///   - `<filename>  <hex>`
  static Map<String, String> parseByFileName(String body) {
    final Map<String, String> result = <String, String>{};
    for (final String line in const LineSplitter().convert(body)) {
      final String trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

      final List<String> parts = trimmed.split(RegExp(r'\s+'));
      if (parts.length < 2) continue;

      // hex is 64 chars.
      final int hexIdx = parts.indexWhere((String p) => p.length == 64);
      if (hexIdx == -1) continue;
      final String hex = parts[hexIdx].toLowerCase();
      final String name = parts[1 - hexIdx];
      result[name] = hex;
    }
    return result;
  }

  /// Verifies [bytes] against an expected hex digest.
  static bool verify(List<int> bytes, String expectedHex) {
    return sha256Hex(bytes).toLowerCase() == expectedHex.toLowerCase();
  }
}
