import 'dart:io';

import 'package:flutter/services.dart';

/// Raw metadata of an APK parsed by Android's PackageManager.
class ApkMetadata {
  const ApkMetadata({
    required this.packageName,
    required this.versionCode,
    required this.versionName,
    required this.certSha256,
    required this.installedCertSha256,
    required this.signatureMatches,
  });

  final String packageName;
  final int versionCode;
  final String versionName;
  final String? certSha256;
  final String? installedCertSha256;
  final bool signatureMatches;

  factory ApkMetadata.fromMap(Map<Object?, Object?> map) {
    return ApkMetadata(
      packageName: (map['packageName'] as String?) ?? '',
      versionCode: (map['versionCode'] as num?)?.toInt() ?? 0,
      versionName: (map['versionName'] as String?) ?? '',
      certSha256: map['certSha256'] as String?,
      installedCertSha256: map['installedCertSha256'] as String?,
      signatureMatches: (map['signatureMatches'] as bool?) ?? false,
    );
  }
}

/// The outcome of verifying a downloaded update APK before installation.
class ApkVerificationResult {
  const ApkVerificationResult({required this.isValid, this.reason});

  static const ApkVerificationResult ok = ApkVerificationResult(isValid: true);

  final bool isValid;

  /// A user-facing reason when [isValid] is false.
  final String? reason;

  /// Pure validation logic (unit-testable) combining package id, version, and
  /// signing-certificate checks.
  static ApkVerificationResult validate({
    required ApkMetadata apk,
    required String expectedPackageName,
    required int installedVersionCode,
    required bool signatureMatches,
  }) {
    if (apk.packageName != expectedPackageName) {
      return ApkVerificationResult(
        isValid: false,
        reason: 'Package id mismatch (${apk.packageName}).',
      );
    }
    if (!signatureMatches) {
      return const ApkVerificationResult(
        isValid: false,
        reason:
            'Signing certificate does not match the installed app. '
            'This update cannot be installed.',
      );
    }
    if (apk.versionCode <= installedVersionCode) {
      return const ApkVerificationResult(
        isValid: false,
        reason: 'The downloaded APK is not a newer version.',
      );
    }
    return ok;
  }
}

/// Native bridge that asks Android to parse the downloaded APK and returns its
/// metadata (package id, versions, signing-certificate fingerprint).
class ApkVerifier {
  ApkVerifier({MethodChannel? channel})
    : _channel =
          channel ??
          const MethodChannel('com.sangpyi.domainextractor/installer');

  final MethodChannel _channel;

  /// Returns parsed [ApkMetadata] for the APK at [path], or throws
  /// [ApkVerificationException] on failure. Returns null on non-Android.
  Future<ApkMetadata?> readMetadata(String path) async {
    if (!Platform.isAndroid) return null;
    final Map<Object?, Object?>? map = await _channel
        .invokeMethod<Map<Object?, Object?>>('verifyApk', <String, dynamic>{
          'path': path,
        });
    if (map == null) {
      throw const ApkVerificationException('Could not read APK metadata.');
    }
    return ApkMetadata.fromMap(map);
  }
}

/// Thrown when APK metadata cannot be read.
class ApkVerificationException implements Exception {
  const ApkVerificationException(this.message);

  final String message;

  @override
  String toString() => message;
}
