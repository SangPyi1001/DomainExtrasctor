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
    Future<Directory> Function()? tempDirProvider,
    String expectedPackageName = 'com.sangpyi.domainextractor',
  }) : _client = client ?? ManifestClient(),
       _installer = installer ?? ApkInstaller(),
       _verifier = verifier ?? ApkVerifier(),
       _installedProvider = installedProvider ?? InstalledInfo.load,
       _tempDirProvider = tempDirProvider ?? getTemporaryDirectory,
       // ignore: prefer_initializing_formals
       _expectedPackageName = expectedPackageName;

  final ManifestClient _client;
  final ApkInstaller _installer;
  final ApkVerifier _verifier;
  final Future<InstalledInfo> Function() _installedProvider;
  final Future<Directory> Function() _tempDirProvider;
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

      // Write into a dedicated private CACHE subdirectory so the path matches
      // the FileProvider <cache-path> root (Context.getCacheDir()). The
      // documents directory resolves to app_flutter, which is NOT covered by
      // any <files-path>/<cache-path> mapping and caused the installer to fail.
      final Directory cacheDir = await _tempDirProvider();
      final Directory apkDir = Directory(p.join(cacheDir.path, 'ota'));
      await apkDir.create(recursive: true);
      final String path = p.join(apkDir.path, 'domain_extractor_update.apk');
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

  /// True while a native install intent is being launched (prevents duplicates).
  bool _installing = false;

  /// The most recently observed install-permission state.
  InstallPermission? _permission;

  /// Exposed so the UI can disable the Install button while processing.
  bool get isInstalling => _installing;

  /// The current install-permission state (null until checked).
  InstallPermission? get installPermission => _permission;

  /// Launches the Android installer for the downloaded APK.
  ///
  /// Only a successfully verified APK (phase == readyToInstall) can be
  /// installed. The duplicate-request guard is acquired BEFORE any await. The
  /// APK is re-verified (file exists + SHA-256 + native metadata) before the
  /// installer is launched. Throws [UpdateException] on failure.
  Future<void> install() async {
    if (_installing) return; // Guard before any await.
    final String? path = _apkPath;
    if (path == null || _phase != UpdatePhase.readyToInstall) return;

    _installing = true;
    _error = null;
    notifyListeners();
    try {
      // Refresh installed metadata so verification uses the latest versionCode.
      await refreshInstalledInfo();

      // Re-verify before launching: file exists, SHA-256, and native metadata.
      final File file = File(path);
      if (!await file.exists()) {
        _apkPath = null;
        _error = 'The update file is missing. Please download it again.';
        _setPhase(UpdatePhase.error);
        throw const UpdateException(
          'The update file is missing. Please download it again.',
        );
      }
      final List<int> bytes = await file.readAsBytes();
      final UpdateManifest? manifest = _manifest;
      if (manifest == null || !Checksum.verify(bytes, manifest.sha256)) {
        _apkPath = null;
        _error = 'The update file failed integrity verification. Please download it again.';
        _setPhase(UpdatePhase.error);
        throw const UpdateException(
          'The update file failed integrity verification. Please download it again.',
        );
      }
      await _verifyApkMetadata(path, manifest.versionCode);

      // Permission check (distinguish denial vs platform failure).
      final InstallPermission p = await _installer.checkInstallPermission();
      _permission = p;
      if (p != InstallPermission.granted) {
        final String msg = p == InstallPermission.denied
            ? 'Installation is not allowed. Enable "Install from this source" in settings and retry.'
            : 'Could not check installation permission. Please try again.';
        throw UpdateException(msg);
      }

      await _installer.install(path);
      // Note: launching the intent is NOT the same as successful install — the
      // user must still confirm; we make no success claim here.
    } on UpdateException {
      rethrow;
    } on ApkInstallException catch (e) {
      _error = e.message;
      _permission = e.isPermissionDenied
          ? InstallPermission.denied
          : _permission;
      throw UpdateException(e.message);
    } catch (_) {
      const String msg = 'Failed to start the installer.';
      _error = msg;
      throw const UpdateException(msg);
    } finally {
      _installing = false;
      notifyListeners();
    }
  }

  /// Rechecks and stores the current install-permission state, notifying
  /// listeners. Safe to call on resume/retry.
  Future<void> refreshInstallPermission() async {
    final InstallPermission p = await _installer.checkInstallPermission();
    _permission = p;
    notifyListeners();
  }

  /// Returns whether the system "install unknown apps" setting needs to be
  /// enabled for this app.
  Future<bool> canRequestInstall() => _installer.canRequestInstall();

  /// Opens the Android "Install unknown apps" settings for this app.
  Future<void> openInstallSettings() => _installer.openInstallSettings();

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
