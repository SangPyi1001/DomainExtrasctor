import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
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

class _UpdateScreenState extends State<UpdateScreen> {
  @override
  void initState() {
    super.initState();
    // Always perform a fresh check when the screen opens.
    widget.manager.checkForUpdates();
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
          const SizedBox(height: 20),
          GradientButton(
            label: 'Install Update',
            icon: Icons.system_update_rounded,
            onPressed: () {
              widget.manager.install();
              _maybeShowInstallPermissionHelp();
            },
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

  Future<void> _maybeShowInstallPermissionHelp() async {
    final bool can = await widget.manager.canRequestInstall();
    if (can || !mounted) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'To install this update, allow "Install from this source" in your '
          'Android settings, then tap Install again.',
        ),
      ),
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
