import 'dart:io';

import 'package:flutter/services.dart';

/// Launches the Android package installer with a `content://` URI backed by
/// FileProvider (never a raw `file://` URI).
///
/// On non-Android platforms these operations are unsupported no-ops.
class ApkInstaller {
  static const MethodChannel _channel = MethodChannel(
    'com.sangpyi.domainextractor/installer',
  );

  /// Opens the Android package installer for the APK at [path].
  Future<void> install(String path) async {
    await _channel.invokeMethod<void>('installApk', <String, dynamic>{
      'path': path,
    });
  }

  /// Whether this app is allowed to request package installation
  /// (Android 8.0+ "Allow from this source"). Always true on older versions.
  Future<bool> canRequestInstall() async {
    if (!Platform.isAndroid) return true;
    return await _channel.invokeMethod<bool>('canRequestInstall') ?? false;
  }
}
