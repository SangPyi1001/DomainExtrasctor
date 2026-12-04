import 'dart:convert';

import 'app_version.dart';

/// The parsed contents of the public `update.json` manifest.
///
/// Hosted via GitHub Raw so update checks do not depend on the rate-limited
/// GitHub REST API.
class UpdateManifest {
  const UpdateManifest({
    required this.versionName,
    required this.versionCode,
    required this.releaseNotes,
    required this.apkUrl,
    required this.sha256,
  });

  /// The user-visible semantic version (e.g. `1.0.1`).
  final String versionName;

  /// The Android versionCode / build number. Must be strictly greater than the
  /// installed app's versionCode for an update to be offered.
  final int versionCode;

  /// Free-text release notes shown in the UI.
  final String releaseNotes;

  /// HTTPS URL of the release APK download.
  final String apkUrl;

  /// Lowercase hex SHA-256 of the APK at [apkUrl].
  final String sha256;

  /// Parses and validates a manifest JSON string.
  ///
  /// Throws [UpdateException] with a user-friendly message when required
  /// fields are missing or malformed.
  static UpdateManifest parse(String jsonText) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (_) {
      throw const UpdateException('Update manifest is not valid JSON.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const UpdateException('Update manifest must be a JSON object.');
    }

    final String versionName = _requireString(decoded, 'versionName');
    final int versionCode = _requireInt(decoded, 'versionCode');
    final String apkUrl = _requireString(decoded, 'apkUrl');
    final String sha256 = _requireString(decoded, 'sha256');

    if (!apkUrl.trim().startsWith('https://')) {
      throw const UpdateException('Update manifest apkUrl must use HTTPS.');
    }
    final String normSha = sha256.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(normSha)) {
      throw const UpdateException(
        'Update manifest sha256 must be a 64-character hex digest.',
      );
    }
    if (versionCode <= 0) {
      throw const UpdateException('Update manifest versionCode is invalid.');
    }
    if (!AppVersion.parse(versionName).isValid) {
      throw const UpdateException('Update manifest versionName is invalid.');
    }

    final String notes = (decoded['releaseNotes'] as String?)?.trim() ?? '';

    return UpdateManifest(
      versionName: versionName.trim(),
      versionCode: versionCode,
      releaseNotes: notes,
      apkUrl: apkUrl.trim(),
      sha256: normSha,
    );
  }

  /// True when this manifest represents a newer build than [installedCode].
  bool isNewerThan(int installedCode) => versionCode > installedCode;

  static String _requireString(Map<String, dynamic> map, String key) {
    final Object? v = map[key];
    if (v is String && v.trim().isNotEmpty) return v;
    throw UpdateException('Update manifest is missing "$key".');
  }

  static int _requireInt(Map<String, dynamic> map, String key) {
    final Object? v = map[key];
    if (v is int) return v;
    if (v is String) {
      final int? parsed = int.tryParse(v.trim());
      if (parsed != null) return parsed;
    }
    throw UpdateException('Update manifest has an invalid "$key".');
  }
}

/// A user-facing update failure.
class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}
