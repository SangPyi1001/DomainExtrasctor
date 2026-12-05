import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/update/apk_installer.dart';

void main() {
  group('ApkInstallException', () {
    test('preserves the message', () {
      const ApkInstallException e = ApkInstallException(
        'Could not start the installer',
      );
      expect(e.message, 'Could not start the installer');
      expect(e.toString(), 'Could not start the installer');
    });

    test('is a distinct, catchable type', () {
      final Object e = ApkInstallException('boom');
      expect(e, isA<ApkInstallException>());
      expect(e, isA<Exception>());
    });
  });

  group('ApkInstaller non-Android behavior', () {
    test(
      'canRequestInstall returns true outside Android (no platform call)',
      () async {
        // In the Dart VM test environment, Platform.isAndroid is false, so the
        // method short-circuits without touching the MethodChannel.
        final bool can = await ApkInstaller().canRequestInstall();
        expect(can, isTrue);
      },
    );

    test('install() is a no-op outside Android (does not throw)', () async {
      // Should return immediately without invoking the native channel.
      await ApkInstaller().install('/nonexistent/app.apk');
    });

    test('openInstallSettings() is a no-op outside Android', () async {
      await ApkInstaller().openInstallSettings();
    });
  });
}
