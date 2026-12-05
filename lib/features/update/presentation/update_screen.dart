import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/update/apk_installer.dart';
import '../../../core/update/app_version.dart';
import '../../../core/update/update_manager.dart';
import '../../../core/update/update_manifest.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';

/// The in-app update screen. Uses [UpdateManager] for the OTA flow.
class UpdateScreen extends StatefulWidget {
  const UpdateScreen({super.key, required this.manager});

  final UpdateManager manager;

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen>
    with WidgetsBindingObserver {
  /// UI-level guard to prevent duplicate permission dialogs / install taps.
  bool _uiBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Always perform a fresh check when the screen opens.
    widget.manager.checkForUpdates();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When returning to the app (e.g. after opening the "unknown apps"
    // settings screen), recheck permission + installed info so the UI reflects
    // the newly granted/denied state without losing the verified APK.
    if (state == AppLifecycleState.resumed) {
      widget.manager.refreshInstalledInfo();
      widget.manager.refreshInstallPermission();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Updates')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.manager,
          builder: (BuildContext context, Widget? child) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildVersionsCard(context),
                  const SizedBox(height: 16),
                  _buildBody(context),
                  const SizedBox(height: 16),
                  _buildCheckButton(context),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Installed + latest version/build summary.
  Widget _buildVersionsCard(BuildContext context) {
    final InstalledInfo? installed = widget.manager.installed;
    final UpdateManifest? manifest = widget.manager.manifest;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: _VersionColumn(
              label: 'Installed',
              version: installed?.version ?? '—',
              buildNumber: installed?.buildNumber,
              accent: AppColors.neonCyan,
            ),
          ),
          Container(
            width: 1,
            height: 56,
            color: AppColors.glassBorder,
            margin: const EdgeInsets.symmetric(horizontal: 16),
          ),
          Expanded(
            child: _VersionColumn(
              label: 'Latest',
              version: manifest?.versionName ?? '—',
              buildNumber: manifest != null ? '${manifest.versionCode}' : null,
              accent: AppColors.violetAccent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final UpdateManager m = widget.manager;

    switch (m.phase) {
      case UpdatePhase.idle:
      case UpdatePhase.checking:
        return const _ProgressRow(message: 'Checking for updates…');

      case UpdatePhase.upToDate:
        return _infoCard(
          context,
          title: _isInstalledNewerThanLatest(m)
              ? 'You are ahead of the latest release'
              : 'You are on the latest version',
          message: m.installed != null
              ? 'Installed ${m.installed!.version} '
                    '(build ${m.installed!.buildNumber}).'
              : 'Your app is up to date.',
          accent: AppColors.success,
          icon: Icons.check_circle_rounded,
        );

      case UpdatePhase.updateAvailable:
        return _buildAvailable(context);

      case UpdatePhase.downloading:
        return _buildDownloading(context);

      case UpdatePhase.verifying:
        return const _ProgressRow(message: 'Verifying APK…');

      case UpdatePhase.readyToInstall:
        return _buildReady(context);

      case UpdatePhase.error:
        return _buildError(context);
    }
  }

  /// True when the installed build number is greater than the latest published
  /// one (e.g. a locally built/newer version than the public release).
  bool _isInstalledNewerThanLatest(UpdateManager m) {
    final InstalledInfo? inst = m.installed;
    final UpdateManifest? manifest = m.manifest;
    if (inst == null || manifest == null) return false;
    final int? code = inst.parsedBuildNumberOrNull;
    if (code == null) return false;
    return code > manifest.versionCode;
  }

  Widget _infoCard(
    BuildContext context, {
    required String title,
    required String message,
    required Color accent,
    required IconData icon,
  }) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(message, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvailable(BuildContext context) {
    final UpdateManifest? m = widget.manager.manifest;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.system_update_rounded,
                color: AppColors.neonCyan,
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                'Update Available',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
          if (m != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Latest: ${m.versionName} (build ${m.versionCode})',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (m.releaseNotes.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'Release notes',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(
                m.releaseNotes,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ],
          const SizedBox(height: 20),
          GradientButton(
            label: 'Download Update',
            icon: Icons.download_rounded,
            onPressed: () => widget.manager.download(),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloading(BuildContext context) {
    final double p = widget.manager.progress;
    final int pct = (p * 100).clamp(0, 100).round();
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Downloading…', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          LinearProgressIndicator(value: p),
          const SizedBox(height: 8),
          Text('$pct%', style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }

  Widget _buildReady(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Ready to Install',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'The update has been downloaded and verified.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          _PermissionStatus(manager: widget.manager),
          const SizedBox(height: 20),
          GradientButton(
            label: widget.manager.isInstalling ? 'Starting…' : 'Install Update',
            icon: Icons.system_update_rounded,
            isLoading: widget.manager.isInstalling,
            onPressed: widget.manager.isInstalling ? null : _handleInstall,
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.error,
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                'Update Check Failed',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: AppColors.error),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.manager.error ?? 'Something went wrong.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          GradientButton(
            label: 'Retry',
            icon: Icons.refresh_rounded,
            onPressed: () => widget.manager.checkForUpdates(),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckButton(BuildContext context) {
    final UpdateManager m = widget.manager;
    final bool busy =
        m.phase == UpdatePhase.checking ||
        m.phase == UpdatePhase.downloading ||
        m.phase == UpdatePhase.verifying;
    final DateTime? last = m.lastChecked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        OutlinedButton.icon(
          onPressed: busy ? null : () => m.checkForUpdates(),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Check for Updates'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        if (last != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            'Last checked: ${_formatLastChecked(last)}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ],
      ],
    );
  }

  String _formatLastChecked(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  Future<void> _handleInstall() async {
    if (_uiBusy) return; // Acquire UI guard before any await.
    _uiBusy = true;
    try {
      // Check permission first; if not granted, offer to open settings.
      await widget.manager.refreshInstallPermission();
      final InstallPermission p = widget.manager.installPermission!;
      if (!mounted) return;
      if (p == InstallPermission.denied) {
        final bool openSettings = await _showPermissionDialog();
        if (openSettings && mounted) {
          try {
            await widget.manager.openInstallSettings();
          } catch (_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Could not open settings. Please open it manually.',
                ),
              ),
            );
          }
        }
        return; // User must grant permission and tap Install again.
      } else if (p == InstallPermission.checkFailed) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not check installation permission. Please retry.',
              ),
            ),
          );
        }
        return;
      }

      // Proceed with installation, awaiting and catching failures.
      try {
        await widget.manager.install();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    } finally {
      _uiBusy = false;
    }
  }

  /// Shows a dialog asking the user to grant "install unknown apps" permission.
  /// Returns true when they choose to open settings.
  Future<bool> _showPermissionDialog() async {
    final bool? open = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Installation Permission'),
          content: const Text(
            'To install updates, allow "Install from this source" for '
            'Domain Extractor in Android settings.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Grant Permission'),
            ),
          ],
        );
      },
    );
    return open ?? false;
  }
}

/// Displays the current install-permission state as a colored badge.
class _PermissionStatus extends StatelessWidget {
  const _PermissionStatus({required this.manager});

  final UpdateManager manager;

  @override
  Widget build(BuildContext context) {
    final InstallPermission? p = manager.installPermission;
    final (String text, Color color, IconData icon) value;
    switch (p) {
      case InstallPermission.granted:
        value = (
          'Permission Granted',
          AppColors.success,
          Icons.check_circle_rounded,
        );
      case InstallPermission.denied:
        value = (
          'Permission Required',
          AppColors.warning,
          Icons.warning_rounded,
        );
      case InstallPermission.checkFailed:
        value = (
          'Permission Check Failed',
          AppColors.error,
          Icons.error_outline_rounded,
        );
      default:
        value = ('', Colors.transparent, Icons.circle);
    }

    if (p == null) return const SizedBox.shrink();

    return Row(
      children: <Widget>[
        Icon(value.$3, color: value.$2, size: 18),
        const SizedBox(width: 8),
        Text(
          value.$1,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: value.$2,
          ),
        ),
      ],
    );
  }
}

/// A labelled version + build column used in the summary card.
class _VersionColumn extends StatelessWidget {
  const _VersionColumn({
    required this.label,
    required this.version,
    required this.buildNumber,
    required this.accent,
  });

  final String label;
  final String version;
  final String? buildNumber;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        Text(
          version,
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: accent, fontWeight: FontWeight.w800),
        ),
        if (buildNumber != null)
          Text(
            'Build $buildNumber',
            style: Theme.of(context).textTheme.labelMedium,
          ),
      ],
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 12),
        Text(message, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}
