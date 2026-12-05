import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:domainextractor/core/update/apk_installer.dart';
import 'package:domainextractor/core/update/apk_verifier.dart';
import 'package:domainextractor/core/update/app_version.dart';
import 'package:domainextractor/core/update/checksum.dart';
import 'package:domainextractor/core/update/manifest_client.dart';
import 'package:domainextractor/core/update/update_manager.dart';
import 'package:domainextractor/core/update/update_manifest.dart';

/// A fake manifest client that returns a fixed manifest (no network).
class _FakeManifestClient extends ManifestClient {
  _FakeManifestClient(this._manifest);

  final UpdateManifest _manifest;

  @override
  Future<UpdateManifest> fetch() async => _manifest;
}

/// A fake manifest client that always fails the fetch (simulates network/HTTP
/// error). Used to prove a failed check yields an error — never "up to date".
class _FailingManifestClient extends ManifestClient {
  @override
  Future<UpdateManifest> fetch() async {
    throw const UpdateException('Update server returned HTTP 500.');
  }
}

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

  group('UpdateManager version decision', () {
    const String sha =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    final UpdateManifest manifest = UpdateManifest(
      versionName: '1.0.1',
      versionCode: 2,
      releaseNotes: 'notes',
      apkUrl: 'https://example.com/a.apk',
      sha256: sha,
    );

    UpdateManager managerWithInstalledBuild(String build) {
      return UpdateManager(
        client: _FakeManifestClient(manifest),
        installedProvider: () async =>
            InstalledInfo(version: '1.0.0', buildNumber: build),
      );
    }

    test('installed versionCode 1 vs manifest 2 -> update available', () async {
      final UpdateManager m = managerWithInstalledBuild('1');
      await m.checkForUpdates();
      expect(m.phase, UpdatePhase.updateAvailable);
    });

    test('installed versionCode 2 vs manifest 2 -> up to date', () async {
      final UpdateManager m = managerWithInstalledBuild('2');
      await m.checkForUpdates();
      expect(m.phase, UpdatePhase.upToDate);
    });

    test(
      'installed versionCode 3 vs manifest 2 -> up to date (no downgrade)',
      () async {
        final UpdateManager m = managerWithInstalledBuild('3');
        await m.checkForUpdates();
        expect(m.phase, UpdatePhase.upToDate);
      },
    );

    test('installed code 2 vs manifest code 3 -> update available', () async {
      final UpdateManifest m3 = UpdateManifest(
        versionName: '1.0.2',
        versionCode: 3,
        releaseNotes: 'notes',
        apkUrl: 'https://example.com/a.apk',
        sha256: sha,
      );
      final UpdateManager m = UpdateManager(
        client: _FakeManifestClient(m3),
        installedProvider: () async =>
            const InstalledInfo(version: '1.0.1', buildNumber: '2'),
      );
      await m.checkForUpdates();
      expect(m.phase, UpdatePhase.updateAvailable);
      expect(m.installed?.version, '1.0.1');
      expect(m.installed?.buildNumber, '2');
      expect(m.manifest?.versionCode, 3);
    });

    test('manifest fetch failure -> error, never up to date', () async {
      final UpdateManager m = UpdateManager(
        client: _FailingManifestClient(),
        installedProvider: () async =>
            const InstalledInfo(version: '1.0.1', buildNumber: '2'),
      );
      await m.checkForUpdates();
      expect(m.phase, UpdatePhase.error);
      expect(m.phase, isNot(UpdatePhase.upToDate));
      expect(m.error, isNotNull);
    });

    test('invalid installed build number -> error, not up to date', () async {
      final UpdateManager m = UpdateManager(
        client: _FakeManifestClient(manifest),
        installedProvider: () async =>
            const InstalledInfo(version: '1.0.1', buildNumber: 'not-a-number'),
      );
      await m.checkForUpdates();
      expect(m.phase, UpdatePhase.error);
      expect(m.error, isNotNull);
    });

    test('refreshInstalledInfo updates value and notifies listeners', () async {
      String currentBuild = '1';
      final UpdateManager m = UpdateManager(
        client: _FakeManifestClient(manifest),
        installedProvider: () async =>
            InstalledInfo(version: '1.0.1', buildNumber: currentBuild),
      );
      await m.loadInstalledInfo();
      expect(m.installed?.buildNumber, '1');

      int notifications = 0;
      m.addListener(() => notifications++);

      // Change the underlying installed build number and refresh.
      currentBuild = '2';
      await m.refreshInstalledInfo();
      expect(m.installed?.buildNumber, '2');
      expect(notifications, greaterThan(0)); // listeners notified
    });

    test('concurrent checkForUpdates does not start a second check', () async {
      // A client whose fetch blocks until released, so we can fire two checks.
      final _BlockingClient client = _BlockingClient();
      final UpdateManager m = UpdateManager(
        client: client,
        installedProvider: () async =>
            const InstalledInfo(version: '1.0.1', buildNumber: '2'),
      );
      final Future<void> first = m.checkForUpdates();
      final Future<void> second = m.checkForUpdates(); // should be ignored
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(client.fetchCalls, 1); // only one fetch started
      client.release();
      await first;
      await second;
    });
  });

  group('ManifestClient HTTP behavior', () {
    const String goodSha =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

    test('sends cache-busting query param and no-cache headers', () async {
      Uri? seenUri;
      Map<String, String>? seenHeaders;
      final MockClient client = MockClient((http.Request req) async {
        seenUri = req.url;
        seenHeaders = req.headers;
        return http.Response(
          '{"versionName":"1.0.2","versionCode":3,'
          '"apkUrl":"https://example.com/a.apk","sha256":"$goodSha"}',
          200,
        );
      });
      final ManifestClient mc = ManifestClient(client: client);
      await mc.fetch();

      expect(seenUri, isNotNull);
      expect(seenUri!.queryParameters.containsKey('cb'), isTrue);
      expect(seenHeaders, isNotNull);
      expect(seenHeaders!['Cache-Control'], contains('no-cache'));
      expect(seenHeaders!['Pragma'], 'no-cache');
    });

    test(
      'manifest fetch failure after previous success -> exception',
      () async {
        bool fail = false;
        final MockClient client = MockClient((http.Request req) async {
          if (fail) return http.Response('rate limited', 403);
          return http.Response(
            '{"versionName":"1.0.2","versionCode":3,'
            '"apkUrl":"https://example.com/a.apk","sha256":"$goodSha"}',
            200,
          );
        });
        final ManifestClient mc = ManifestClient(client: client);
        final UpdateManifest first = await mc.fetch();
        expect(first.versionCode, 3);

        fail = true;
        expect(() => mc.fetch(), throwsA(isA<UpdateException>()));
      },
    );

    test('manifest timeout surfaces an UpdateException', () async {
      final MockClient client = MockClient((http.Request req) async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        return http.Response('{}', 200);
      });
      final ManifestClient mc = ManifestClient(
        client: client,
        timeout: const Duration(milliseconds: 50),
      );
      expect(() => mc.fetch(), throwsA(isA<UpdateException>()));
    });
  });

  group('UpdateManager guardrails', () {
    const String sha =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    final UpdateManifest manifest = UpdateManifest(
      versionName: '1.0.2',
      versionCode: 3,
      releaseNotes: '',
      apkUrl: 'https://example.com/a.apk',
      sha256: sha,
    );

    test('metadata refresh failure -> error, not up to date', () async {
      final UpdateManager m = UpdateManager(
        client: _FakeManifestClient(manifest),
        installedProvider: () async => throw Exception('read failed'),
      );
      await m.checkForUpdates();
      expect(m.phase, UpdatePhase.error);
      expect(m.phase, isNot(UpdatePhase.upToDate));
    });

    test('install() without a verified APK is a safe no-op', () async {
      final UpdateManager m = UpdateManager(
        client: _FakeManifestClient(manifest),
        installedProvider: () async =>
            const InstalledInfo(version: '1.0.1', buildNumber: '2'),
      );
      // No download performed -> apkPath is null and phase != readyToInstall.
      expect(m.apkPath, isNull);
      // install() must not throw and must not launch the installer.
      await m.install();
      expect(m.phase, isNot(UpdatePhase.readyToInstall));
    });

    test(
      'isInstalling flag starts false and stays false after no-op',
      () async {
        final _FakeInstaller installer = _FakeInstaller();
        final UpdateManager m = UpdateManager(
          client: _FakeManifestClient(manifest),
          installer: installer,
          installedProvider: () async =>
              const InstalledInfo(version: '1.0.1', buildNumber: '2'),
        );
        expect(m.isInstalling, isFalse);
        await m.install(); // no-op (not ready)
        expect(m.isInstalling, isFalse);
        expect(installer.installCalls, 0);
      },
    );
  });
}

/// A controllable fake [ApkInstaller] for installation-flow tests.
class _FakeInstaller extends ApkInstaller {
  int installCalls = 0;

  @override
  Future<void> install(String path) async {
    installCalls++;
  }
}

/// A manifest client whose fetch blocks until [release] is called, to test
/// concurrent-check guarding.
class _BlockingClient extends ManifestClient {
  int fetchCalls = 0;
  Completer<void>? _gate;

  void release() => _gate?.complete();

  @override
  Future<UpdateManifest> fetch() async {
    fetchCalls++;
    _gate = Completer<void>();
    await _gate!.future;
    return const UpdateManifest(
      versionName: '1.0.2',
      versionCode: 3,
      releaseNotes: '',
      apkUrl: 'https://example.com/a.apk',
      sha256:
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    );
  }
}
