import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'apk_installer.dart';
import 'apk_verifier.dart';
import 'app_version.dart';
import 'checksum.dart';
import 'github_api.dart';

/// High-level phases of the OTA update flow (drives the UI state).
enum UpdatePhase {
  idle,
  checking,
  upToDate,
  updateAvailable,
  downloading,
  readyToInstall,
  error,
}

/// Central coordinator for the OTA update workflow.
///
/// Notifies listeners as the phase progresses. Keeps the downloaded APK path,
/// download progress (0..1), and any error message in memory.
class UpdateManager extends ChangeNotifier {
  UpdateManager({
    GitHubApi? api,
    ApkInstaller? installer,
    ApkVerifier? verifier,
    String expectedPackageName = 'com.sangpyi.domainextractor',
  }) : _api = api ?? GitHubApi(),
       _installer = installer ?? ApkInstaller(),
       _verifier = verifier ?? ApkVerifier(),
       // ignore: prefer_initializing_formals
       _expectedPackageName = expectedPackageName;

  final GitHubApi _api;
  final ApkInstaller _installer;
  final ApkVerifier _verifier;
  final String _expectedPackageName;

  UpdatePhase _phase = UpdatePhase.idle;
  UpdatePhase get phase => _phase;

  InstalledInfo? _installed;
  InstalledInfo? get installed => _installed;

  ReleaseInfo? _release;
  ReleaseInfo? get release => _release;

  double _progress = 0;
  double get progress => _progress;

  String? _error;
  String? get error => _error;

  DateTime? _lastChecked;
  DateTime? get lastChecked => _lastChecked;

  String? _apkPath;
  String? get apkPath => _apkPath;

  bool get updateAvailable => _phase == UpdatePhase.updateAvailable;

  /// Loads installed-app metadata (once).
  Future<void> loadInstalledInfo() async {
    _installed ??= await InstalledInfo.load();
  }

  /// Checks GitHub for the latest release and updates the phase accordingly.
  Future<void> checkForUpdates() async {
    _setPhase(UpdatePhase.checking);
    _error = null;

    try {
      await loadInstalledInfo();
      final ReleaseInfo? release = await _api.latestRelease();
      _lastChecked = DateTime.now();

      if (release == null) {
        _release = null;
        _setPhase(UpdatePhase.upToDate);
        return;
      }

      _release = release;

      final ReleaseAsset? apk = release.apkAsset;
      if (apk == null || apk.downloadUrl.isEmpty) {
        _error = 'No downloadable APK asset found for this release.';
        _setPhase(UpdatePhase.upToDate);
        return;
      }

      final AppVersion remote = AppVersion.parse(release.tagName);
      final AppVersion current = _installed!.parsedVersion;

      if (remote > current) {
        _setPhase(UpdatePhase.updateAvailable);
      } else {
        _setPhase(UpdatePhase.upToDate);
      }
    } on UpdateException catch (e) {
      _error = e.message;
      _setPhase(UpdatePhase.error);
    } catch (_) {
      _error =
          'Could not check for updates. Check your connection and try again.';
      _setPhase(UpdatePhase.error);
    }
  }

  /// Downloads and verifies the APK, transitioning to [UpdatePhase.readyToInstall].
  Future<void> download() async {
    final ReleaseInfo? release = _release;
    final ReleaseAsset? apk = release?.apkAsset;
    if (apk == null) return;

    _setPhase(UpdatePhase.downloading);
    _error = null;
    _progress = 0;
    notifyListeners();

    try {
      final List<int> bytes = await _api.download(
        apk.downloadUrl,
        onProgress: (double value) {
          _progress = value;
          notifyListeners();
        },
      );

      // Integrity check: SHA-256 against the published checksums file.
      await _verifyIntegrity(release!, apk, bytes);

      final Directory dir = await getApplicationDocumentsDirectory();
      final String fileName = 'domain_extractor_update.apk';
      final String path = p.join(dir.path, fileName);
      final File file = File(path);
      await file.writeAsBytes(bytes, flush: true);

      // Security: verify the APK's package id, build number, and signing
      // certificate via Android before allowing installation.
      await _verifyApkMetadata(path);

      _apkPath = path;
      _setPhase(UpdatePhase.readyToInstall);
    } catch (e) {
      _error = e is UpdateException ? e.message : 'Download failed.';
      _setPhase(UpdatePhase.error);
    }
  }

  /// Verifies the downloaded APK's SHA-256 against the release's checksums
  /// file (when present). Returns normally on success, throws [UpdateException]
  /// on mismatch.
  Future<void> _verifyIntegrity(
    ReleaseInfo release,
    ReleaseAsset apk,
    List<int> bytes,
  ) async {
    final ReleaseAsset? checksum = release.checksumAsset;
    if (checksum == null || checksum.downloadUrl.isEmpty) {
      // No published checksum; still require a non-empty valid APK but
      // cannot verify a digest.
      if (bytes.isEmpty) {
        throw const UpdateException('Downloaded APK is empty.');
      }
      return;
    }

    final List<int> checksumBytes = await _api.download(checksum.downloadUrl);
    final Map<String, String> byName = Checksum.parseByFileName(
      String.fromCharCodes(checksumBytes),
    );

    final String? expected = byName[apk.name];
    if (expected == null) {
      // Fallback: search for any digest resembling this APK.
      for (final MapEntry<String, String> e in byName.entries) {
        if (e.key.toLowerCase().contains(apk.name.toLowerCase()) ||
            e.key.toLowerCase().endsWith('.apk')) {
          if (Checksum.verify(bytes, e.value)) return;
        }
      }
      throw const UpdateException('No matching checksum for the APK.');
    }

    if (!Checksum.verify(bytes, expected)) {
      throw const UpdateException(
        'APK checksum verification failed. The download may be corrupted.',
      );
    }
  }

  /// Verifies the downloaded APK's package id, version, and signing
  /// certificate before installation. Throws [UpdateException] on failure.
  Future<void> _verifyApkMetadata(String path) async {
    final ApkMetadata? meta;
    try {
      meta = await _verifier.readMetadata(path);
    } on ApkVerificationException catch (e) {
      throw UpdateException(e.message);
    }
    // Non-Android platforms return null; skip native verification there.
    if (meta == null) return;

    final InstalledInfo? installed = _installed;
    final ApkVerificationResult result = ApkVerificationResult.validate(
      apk: meta,
      expectedPackageName: _expectedPackageName,
      installedVersionCode: installed?.parsedBuildNumber ?? 0,
      signatureMatches: meta.signatureMatches,
    );
    if (!result.isValid) {
      throw UpdateException(
        result.reason ?? 'The downloaded update failed verification.',
      );
    }
  }

  /// Launches the Android installer for the downloaded APK.
  Future<void> install() async {
    final String? path = _apkPath;
    if (path == null) return;
    await _installer.install(path);
  }

  /// Returns whether the system "install unknown apps" setting needs to be
  /// enabled for this app.
  Future<bool> canRequestInstall() => _installer.canRequestInstall();

  /// Resets transient state (keeps installed info + lastChecked).
  void reset() {
    _phase = UpdatePhase.idle;
    _progress = 0;
    _error = null;
    _apkPath = null;
    _release = null;
    notifyListeners();
  }

  void _setPhase(UpdatePhase phase) {
    _phase = phase;
    notifyListeners();
  }
}
