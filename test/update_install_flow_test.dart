import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:domainextractor/core/update/apk_installer.dart';
import 'package:domainextractor/core/update/apk_verifier.dart';
import 'package:domainextractor/core/update/app_version.dart';
import 'package:domainextractor/core/update/checksum.dart';
import 'package:domainextractor/core/update/manifest_client.dart';
import 'package:domainextractor/core/update/update_manager.dart';
import 'package:domainextractor/core/update/update_manifest.dart';

/// A fake manifest client that serves a fixed manifest plus configurable APK
/// bytes (whose SHA-256 is precomputed and stored in the manifest).
class _FakeClient extends ManifestClient {
  _FakeClient(this._manifest, this._apkBytes);

  final UpdateManifest _manifest;
  final Uint8List _apkBytes;

  @override
  Future<UpdateManifest> fetch() async => _manifest;

  @override
  Future<List<int>> download(
    String url, {
    void Function(double progress)? onProgress,
  }) async {
    if (onProgress != null) onProgress(1.0);
    return _apkBytes;
  }
}

/// A fake verifier returning a fixed valid metadata on success.
class _FakeVerifier extends ApkVerifier {
  @override
  Future<ApkMetadata?> readMetadata(String path) async {
    return const ApkMetadata(
      packageName: 'com.sangpyi.domainextractor',
      versionCode: 6,
      versionName: '1.0.5',
      certSha256: 'aa',
      installedCertSha256: 'aa',
      signatureMatches: true,
    );
  }
}

/// A controllable fake installer.
class _FakeInstaller extends ApkInstaller {
  _FakeInstaller({
    this.permission = InstallPermission.granted,
    this.installError,
  });

  InstallPermission permission;
  String? installError;
  int installCalls = 0;

  @override
  Future<InstallPermission> checkInstallPermission() async => permission;

  @override
  Future<void> install(String path) async {
    installCalls++;
    if (installError != null) throw ApkInstallException(installError!);
  }
}

void main() {
  late Directory tempDir;
  late Uint8List apkBytes;
  late String apkSha;
  late UpdateManifest manifest;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('ota_test');
    apkBytes = Uint8List.fromList(
      utf8.encode('simulated-release-apk-v1.0.5-bytes'),
    );
    apkSha = Checksum.sha256Hex(apkBytes);
    manifest = UpdateManifest(
      versionName: '1.0.5',
      versionCode: 6,
      releaseNotes: 'notes',
      apkUrl: 'https://example.com/a.apk',
      sha256: apkSha,
    );
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  UpdateManager managerFor({
    required _FakeInstaller installer,
    _FakeVerifier? verifier,
  }) {
    return UpdateManager(
      client: _FakeClient(manifest, apkBytes),
      installer: installer,
      verifier: verifier ?? _FakeVerifier(),
      tempDirProvider: () async => tempDir,
      installedProvider: () async =>
          const InstalledInfo(version: '1.0.4', buildNumber: '5'),
    );
  }

  Future<void> driveToReady(UpdateManager m) async {
    await m.checkForUpdates();
    expect(m.phase, UpdatePhase.updateAvailable);
    await m.download();
    expect(m.phase, UpdatePhase.readyToInstall);
  }

  group('full flow', () {
    test('check -> download -> verify -> readyToInstall', () async {
      final m = managerFor(installer: _FakeInstaller());
      await driveToReady(m);
      expect(m.apkPath, isNotNull);
      expect(File(m.apkPath!).existsSync(), isTrue);
    });

    test('permission granted -> install() launches installer', () async {
      final _FakeInstaller installer = _FakeInstaller();
      final m = managerFor(installer: installer);
      await driveToReady(m);
      await m.install();
      expect(installer.installCalls, 1);
      expect(m.installPermission, InstallPermission.granted);
      expect(m.isInstalling, isFalse);
    });

    test(
      'permission denied -> install() throws, no installer launch',
      () async {
        final _FakeInstaller installer = _FakeInstaller(
          permission: InstallPermission.denied,
        );
        final m = managerFor(installer: installer);
        await driveToReady(m);
        await expectLater(m.install(), throwsA(isA<UpdateException>()));
        expect(installer.installCalls, 0);
        expect(m.installPermission, InstallPermission.denied);
        // APK preserved for retry after granting permission.
        expect(m.apkPath, isNotNull);
        expect(m.phase, UpdatePhase.readyToInstall);
      },
    );

    test('installer launch failure surfaces error and preserves APK', () async {
      final _FakeInstaller installer = _FakeInstaller(
        installError: 'Activity not found',
      );
      final m = managerFor(installer: installer);
      await driveToReady(m);
      await expectLater(m.install(), throwsA(isA<UpdateException>()));
      expect(m.phase, UpdatePhase.readyToInstall); // APK preserved
      expect(m.apkPath, isNotNull);
    });

    test('missing APK -> error with redownload path', () async {
      final _FakeInstaller installer = _FakeInstaller();
      final m = managerFor(installer: installer);
      await driveToReady(m);
      // Delete the APK file to simulate corruption/missing.
      File(m.apkPath!).deleteSync();
      await expectLater(m.install(), throwsA(isA<UpdateException>()));
      expect(m.phase, UpdatePhase.error);
      expect(m.error, contains('download it again'));
      expect(m.apkPath, isNull);
    });
  });
}
