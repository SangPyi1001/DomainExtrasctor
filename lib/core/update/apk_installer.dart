import 'dart:io';

import 'package:flutter/services.dart';

/// The exception surfaced when the native installer call fails.
class ApkInstallException implements Exception {
  const ApkInstallException(this.message, {this.isPermissionDenied = false});

  final String message;

  /// True when the failure is caused by missing "install unknown apps"
  /// permission (distinct from a platform/communication error).
  final bool isPermissionDenied;

  @override
  String toString() => message;
}

/// The result of querying the install permission.
enum InstallPermission { granted, denied, checkFailed }

/// Launches the Android package installer with a `content://` URI backed by
/// FileProvider (never a raw `file://` URI).
///
/// On non-Android platforms these operations are unsupported no-ops.
class ApkInstaller {
  static const MethodChannel _channel = MethodChannel(
    'com.sangpyi.domainextractor/installer',
  );

  /// Opens the Android package installer for the APK at [path].
  ///
  /// Throws [ApkInstallException] with a meaningful message when the native
  /// side fails (missing file, FileProvider error, no handler, permission).
  Future<void> install(String path) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('installApk', <String, dynamic>{
        'path': path,
      });
    } on PlatformException catch (e) {
      final bool denied = e.code == 'PERMISSION_DENIED';
      throw ApkInstallException(
        _friendlyMessage(e.code, e.message),
        isPermissionDenied: denied,
      );
    }
  }

  /// Queries the "install unknown apps" permission, distinguishing a genuine
  /// platform failure from a plain denial.
  Future<InstallPermission> checkInstallPermission() async {
    if (!Platform.isAndroid) return InstallPermission.granted;
    try {
      final bool can =
          await _channel.invokeMethod<bool>('canRequestInstall') ?? false;
      return can ? InstallPermission.granted : InstallPermission.denied;
    } catch (_) {
      return InstallPermission.checkFailed;
    }
  }

  /// Whether this app is allowed to request package installation
  /// (Android 8.0+ "Allow from this source").
  Future<bool> canRequestInstall() async {
    return await checkInstallPermission() == InstallPermission.granted;
  }

  /// Opens the system "Install unknown apps" settings screen for this app.
  Future<void> openInstallSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openInstallSettings');
    } on PlatformException catch (e) {
      throw ApkInstallException(e.message ?? 'Could not open settings.');
    }
  }

  String _friendlyMessage(String? code, String? message) {
    switch (code) {
      case 'NOT_FOUND':
        return 'The update file is missing.';
      case 'PERMISSION_DENIED':
        return 'Installation is not allowed. Enable "Install from this source" in settings.';
      case 'INSTALL_FAILED':
        return 'Could not start the installer: ${message ?? 'unknown error'}';
      default:
        return message ?? 'Installation failed.';
    }
  }
}
