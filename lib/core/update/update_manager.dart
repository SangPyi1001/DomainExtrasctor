import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'apk_installer.dart';
import 'apk_verifier.dart';
import 'app_version.dart';
import 'checksum.dart';
import 'manifest_client.dart';
import 'update_manifest.dart';

/// High-level phases of the OTA update flow (drives the UI state).
enum UpdatePhase {
  idle,
  checking,
  upToDate,
  updateAvailable,
  downloading,
  verifying,
  readyToInstall,
  error,
}

/// Central coordinator for the OTA update workflow.
///
/// Checks a public `update.json` manifest (GitHub Raw), compares the manifest's
/// integer versionCode with the installed app's, downloads the APK with
/// progress, then verifies SHA-256 + native APK metadata/signing before
/// installation. Guards against overlapping checks/operations.
class UpdateManager extends ChangeNotifier {
  UpdateManager({
    ManifestClient? client,
    ApkInstaller? installer,
    ApkVerifier? verifier,
    Future<InstalledInfo> Function()? installedProvider,
    String expectedPackageName = 'com.sangpyi.domainextractor',
  }) : _client = client ?? ManifestClient(),
       _installer = installer ?? ApkInstaller(),
       _verifier = verifier ?? ApkVerifier(),
       _installedProvider = installedProvider ?? InstalledInfo.load,
       // ignore: prefer_initializing_formals
       _expectedPackageName = expectedPackageName;

  final ManifestClient _client;
  final ApkInstaller _installer;
  final ApkVerifier _verifier;
  final Future<InstalledInfo> Function() _installedProvider;
  final String _expectedPackageName;

  UpdatePhase _phase = UpdatePhase.idle;
  UpdatePhase get phase => _phase;

  InstalledInfo? _installed;
  InstalledInfo? get installed => _installed;

  UpdateManifest? _manifest;
  UpdateManifest? get manifest => _manifest;

  double _progress = 0;
  double get progress => _progress;

  String? _error;
  String? get error => _error;

  DateTime? _lastChecked;
  DateTime? get lastChecked => _lastChecked;

  String? _apkPath;
  String? get apkPath => _apkPath;

  bool get updateAvailable => _phase == UpdatePhase.updateAvailable;

  /// True while a check is currently in-flight (guards against overlap).
  bool _checking = false;

  /// True while a download/verify operation is in-flight.
  bool _downloading = false;

  /// Loads installed-app metadata once, notifying listeners when first set.
  Future<void> loadInstalledInfo() async {
    if (_installed != null) return;
    final InstalledInfo info = await _installedProvider();
    _installed = info;
    notifyListeners();
  }

  /// Re-reads installed-app metadata from the platform and notifies listeners.
  ///
  /// Throws [UpdateException] if reading fails, so callers can surface an error
  /// instead of silently reusing stale metadata.
  Future<void> refreshInstalledInfo() async {
    final InstalledInfo info;
    try {
      info = await _installedProvider();
    } catch (_) {
      throw const UpdateException(
        'Could not read the installed app version. Please try again.',
      );
    }
    final bool changed =
        info.version != _installed?.version ||
        info.buildNumber != _installed?.buildNumber;
    _installed = info;
    if (changed) {
      notifyListeners();
    }
  }

  /// Loads installed info, then fetches a FRESH manifest and decides whether an
  /// update is available. Guarded against overlapping checks and against
  /// interrupting an in-flight download/verification.
  Future<void> checkForUpdates() async {
    if (_checking) return; // Ignore overlapping checks.
    if (_downloading) return; // Do not interrupt a download/verify/install.
    if (_phase == UpdatePhase.readyToInstall) {
      // Preserve a verified, installable APK across navigation; do not clobber it.
      return;
    }

    _checking = true;
    _setPhase(UpdatePhase.checking);
    _error = null;
    _manifest = null; // Explicitly mark stale during checking.

    try {
      await refreshInstalledInfo(); // package_info_plus may cache internally.
      final UpdateManifest manifest = await _client.fetch();
      _manifest = manifest;

      final InstalledInfo? inst = _installed;
      if (inst == null || !inst.hasValidBuildNumber) {
        _error = 'Could not determine the installed version. Please try again.';
        _setPhase(UpdatePhase.error);
        return;
      }

      final int installedCode = inst.parsedBuildNumber;
      final bool newer = manifest.isNewerThan(installedCode);

      if (kDebugMode) {
        debugPrint(
          'OTA check: installed=${inst.version}+${inst.buildNumber} '
          '(code $installedCode) manifest=${manifest.versionName}+${manifest.versionCode} '
          '-> ${newer ? 'UPDATE_AVAILABLE' : 'UP_TO_DATE'}',
        );
      }

      // Set lastChecked only once a successful decision has been reached.
      _lastChecked = DateTime.now();
      if (newer) {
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
    } finally {
      _checking = false;
    }
  }

  /// Downloads and verifies the APK, transitioning through
  /// [UpdatePhase.downloading] -> [UpdatePhase.verifying] -> [UpdatePhase.readyToInstall].
  Future<void> download() async {
    final UpdateManifest? manifest = _manifest;
    if (manifest == null || _downloading) return;

    _downloading = true;
    _apkPath = null; // Any stale path from a previous attempt is invalid now.
    _setPhase(UpdatePhase.downloading);
    _error = null;
    _progress = 0;
    notifyListeners();

    try {
      final List<int> bytes = await _client.download(
        manifest.apkUrl,
        onProgress: (double value) {
          _progress = value;
          notifyListeners();
        },
      );

      // Integrity: SHA-256 must match the manifest value.
      if (!Checksum.verify(bytes, manifest.sha256)) {
        throw const UpdateException(
          'APK checksum verification failed. The download may be corrupted.',
        );
      }

      _setPhase(UpdatePhase.verifying);

      final Directory dir = await getApplicationDocumentsDirectory();
      final String path = p.join(dir.path, 'domain_extractor_update.apk');
      final File file = File(path);
      await file.writeAsBytes(bytes, flush: true);

      // Security: verify APK package id, newer versionCode, and signing cert.
      await _verifyApkMetadata(path, manifest.versionCode);

      _apkPath = path;
      _setPhase(UpdatePhase.readyToInstall);
    } catch (e) {
      _apkPath = null; // Do not reuse a stale/partial path after failure.
      _error = e is UpdateException ? e.message : 'Download failed.';
      _setPhase(UpdatePhase.error);
    } finally {
      _downloading = false;
    }
  }

  /// Verifies the downloaded APK's package id, version, and signing
  /// certificate before installation. Throws [UpdateException] on failure.
  Future<void> _verifyApkMetadata(String path, int manifestVersionCode) async {
    final ApkMetadata? meta;
    try {
      meta = await _verifier.readMetadata(path);
    } on ApkVerificationException catch (e) {
      throw UpdateException(e.message);
    }
    // Non-Android platforms return null; skip native verification there.
    if (meta == null) return;

    final int installedCode = _installed?.parsedBuildNumber ?? 0;
    final ApkVerificationResult result = ApkVerificationResult.validate(
      apk: meta,
      expectedPackageName: _expectedPackageName,
      installedVersionCode: installedCode,
      signatureMatches: meta.signatureMatches,
    );
    if (!result.isValid) {
      throw UpdateException(
        result.reason ?? 'The downloaded update failed verification.',
      );
    }

    // Ensure the APK actually matches the version advertised in the manifest.
    if (meta.versionCode != manifestVersionCode) {
      throw const UpdateException(
        'The downloaded APK version does not match the update manifest.',
      );
    }
  }

  /// Launches the Android installer for the downloaded APK.
  ///
  /// Only a successfully verified APK (phase == readyToInstall) can be
  /// installed, preventing accidental installation of a stale/partial file.
  Future<void> install() async {
    final String? path = _apkPath;
    if (path == null || _phase != UpdatePhase.readyToInstall) return;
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
    _manifest = null;
    notifyListeners();
  }

  void _setPhase(UpdatePhase phase) {
    _phase = phase;
    notifyListeners();
  }
}
