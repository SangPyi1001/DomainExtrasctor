import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/update/apk_verifier.dart';
import 'package:domainextractor/core/update/app_version.dart';
import 'package:domainextractor/core/update/checksum.dart';
import 'package:domainextractor/core/update/update_manifest.dart';

void main() {
  group('AppVersion', () {
    test('parses plain semantic versions', () {
      expect(AppVersion.parse('1.2.3').toString(), '1.2.3');
      expect(AppVersion.parse('0.0.1').major, 0);
    });

    test('strips leading v and build metadata', () {
      expect(AppVersion.parse('v1.2.3').toString(), '1.2.3');
      expect(AppVersion.parse('1.2.3+4').toString(), '1.2.3');
    });

    test('compares correctly', () {
      expect(AppVersion.parse('0.0.2') > AppVersion.parse('0.0.1'), isTrue);
      expect(AppVersion.parse('1.0.0') > AppVersion.parse('0.9.9'), isTrue);
      expect(AppVersion.parse('1.0.0') < AppVersion.parse('1.0.1'), isTrue);
      expect(AppVersion.parse('1.0.0') >= AppVersion.parse('1.0.0'), isTrue);
    });

    test('handles malformed parts as zero', () {
      final AppVersion v = AppVersion.parse('1.x.3');
      expect(v.major, 1);
      expect(v.minor, 0);
      expect(v.patch, 3);
    });
  });

  group('Checksum', () {
    test('sha256 hex is 64 chars and deterministic', () {
      final String h = Checksum.sha256Hex(<int>[1, 2, 3]);
      expect(h.length, 64);
      expect(Checksum.sha256Hex(<int>[1, 2, 3]), h);
    });

    test('parseByFileName supports sha256sum and reversed formats', () {
      const String body =
          'abc\n'
          '0000000000000000000000000000000000000000000000000000000000000001  app-release.apk\n'
          'app-release.apk  0000000000000000000000000000000000000000000000000000000000000002\n';
      final Map<String, String> m = Checksum.parseByFileName(body);
      expect(
        m['app-release.apk'],
        '0000000000000000000000000000000000000000000000000000000000000002',
      );
    });

    test('verify compares case-insensitively', () {
      final String h = Checksum.sha256Hex(<int>[10, 20, 30]);
      expect(Checksum.verify(<int>[10, 20, 30], h.toUpperCase()), isTrue);
      expect(Checksum.verify(<int>[10, 20, 31], h), isFalse);
    });
  });

  group('InstalledInfo version comparison', () {
    test('parsedVersion produces AppVersion', () {
      const InstalledInfo info = InstalledInfo(
        version: '1.0.0+1',
        buildNumber: '1',
      );
      expect(info.parsedVersion.toString(), '1.0.0');
    });

    test('parsedBuildNumber parses int', () {
      const InstalledInfo info = InstalledInfo(
        version: '1.0.0',
        buildNumber: '7',
      );
      expect(info.parsedBuildNumber, 7);
    });
  });

  group('ApkVerificationResult.validate', () {
    ApkMetadata meta({
      String packageName = 'com.sangpyi.domainextractor',
      int versionCode = 2,
      bool signatureMatches = true,
    }) {
      return ApkMetadata(
        packageName: packageName,
        versionCode: versionCode,
        versionName: '1.0.1',
        certSha256: 'abc',
        installedCertSha256: 'abc',
        signatureMatches: signatureMatches,
      );
    }

    test('valid when package, signature, and newer version all match', () {
      final ApkVerificationResult r = ApkVerificationResult.validate(
        apk: meta(),
        expectedPackageName: 'com.sangpyi.domainextractor',
        installedVersionCode: 1,
        signatureMatches: true,
      );
      expect(r.isValid, isTrue);
    });

    test('rejects package id mismatch', () {
      final ApkVerificationResult r = ApkVerificationResult.validate(
        apk: meta(packageName: 'com.evil.app'),
        expectedPackageName: 'com.sangpyi.domainextractor',
        installedVersionCode: 1,
        signatureMatches: true,
      );
      expect(r.isValid, isFalse);
      expect(r.reason, contains('Package id mismatch'));
    });

    test('rejects signing certificate mismatch', () {
      final ApkVerificationResult r = ApkVerificationResult.validate(
        apk: meta(),
        expectedPackageName: 'com.sangpyi.domainextractor',
        installedVersionCode: 1,
        signatureMatches: false,
      );
      expect(r.isValid, isFalse);
      expect(r.reason, contains('Signing certificate'));
    });

    test('rejects non-newer version code (never downgrade)', () {
      final ApkVerificationResult r = ApkVerificationResult.validate(
        apk: meta(versionCode: 1),
        expectedPackageName: 'com.sangpyi.domainextractor',
        installedVersionCode: 1,
        signatureMatches: true,
      );
      expect(r.isValid, isFalse);
      expect(r.reason, contains('not a newer version'));
    });

    test('ApkMetadata.fromMap parses native payload', () {
      final ApkMetadata m = ApkMetadata.fromMap(<Object?, Object?>{
        'packageName': 'com.sangpyi.domainextractor',
        'versionCode': 5,
        'versionName': '1.0.4',
        'certSha256': 'aa',
        'installedCertSha256': 'aa',
        'signatureMatches': true,
      });
      expect(m.packageName, 'com.sangpyi.domainextractor');
      expect(m.versionCode, 5);
      expect(m.signatureMatches, isTrue);
    });
  });

  group('UpdateManifest.parse', () {
    const String goodSha =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    const String goodJson =
        '{"versionName":"1.0.1","versionCode":2,'
        '"releaseNotes":"Fixes",'
        '"apkUrl":"https://github.com/x/y/releases/latest/download/DomainExtractor.apk",'
        '"sha256":"$goodSha"}';

    test('parses a valid manifest', () {
      final UpdateManifest m = UpdateManifest.parse(goodJson);
      expect(m.versionName, '1.0.1');
      expect(m.versionCode, 2);
      expect(m.releaseNotes, 'Fixes');
      expect(m.sha256, goodSha);
      expect(m.apkUrl.startsWith('https://'), isTrue);
    });

    test('isNewerThan compares versionCode', () {
      final UpdateManifest m = UpdateManifest.parse(goodJson);
      expect(m.isNewerThan(1), isTrue);
      expect(m.isNewerThan(2), isFalse);
      expect(m.isNewerThan(3), isFalse);
    });

    test('rejects invalid JSON', () {
      expect(
        () => UpdateManifest.parse('not json'),
        throwsA(isA<UpdateException>()),
      );
    });

    test('rejects missing fields', () {
      expect(
        () => UpdateManifest.parse('{"versionName":"1.0.1"}'),
        throwsA(isA<UpdateException>()),
      );
    });

    test('rejects non-HTTPS apkUrl', () {
      final String bad =
          '{"versionName":"1.0.1","versionCode":2,'
          '"apkUrl":"http://example.com/a.apk","sha256":"$goodSha"}';
      expect(() => UpdateManifest.parse(bad), throwsA(isA<UpdateException>()));
    });

    test('rejects malformed sha256', () {
      final String bad =
          '{"versionName":"1.0.1","versionCode":2,'
          '"apkUrl":"https://example.com/a.apk","sha256":"abc"}';
      expect(() => UpdateManifest.parse(bad), throwsA(isA<UpdateException>()));
    });
  });
}
