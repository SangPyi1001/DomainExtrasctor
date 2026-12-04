import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/update/app_version.dart';
import '../../../core/update/github_api.dart';
import '../../../core/update/update_manager.dart';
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
    widget.manager.loadInstalledInfo();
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
                  _buildHeader(context),
                  const SizedBox(height: 20),
                  _buildBody(context),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final InstalledInfo? installed = widget.manager.installed;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Current Version',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 4),
          Text(
            installed != null
                ? installed.version
                : widget.manager.installed?.version ?? '—',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: AppColors.neonCyan,
              fontWeight: FontWeight.w800,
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
        // Nothing checked yet.
        return _info(
          context,
          'Check for updates to see if a new version is available.',
        );

      case UpdatePhase.checking:
        return const _ProgressRow(message: 'Checking for updates…');

      case UpdatePhase.upToDate:
        return _info(context, 'You are on the latest version.');

      case UpdatePhase.updateAvailable:
        return _buildAvailable(context);

      case UpdatePhase.downloading:
        return _buildDownloading(context);

      case UpdatePhase.readyToInstall:
        return _buildReady(context);

      case UpdatePhase.error:
        return _buildError(context);
    }
  }

  Widget _info(BuildContext context, String message) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
    );
  }

  Widget _buildAvailable(BuildContext context) {
    final ReleaseInfo? r = widget.manager.release;
    final ReleaseAsset? apk = r?.apkAsset;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Update Available',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (r != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'Latest: ${r.tagName}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (apk != null)
              Text(
                'Size: ${_formatBytes(apk.size)}',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            if (r.body.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'Release notes',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(r.body, style: Theme.of(context).textTheme.bodyMedium),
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
              // Show guidance about the "Unknown apps" setting if needed.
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
          Text(
            'Update Failed',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: AppColors.error),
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

  String _formatBytes(int bytes) {
    if (bytes <= 0) return 'unknown size';
    const List<String> units = <String>['B', 'KB', 'MB', 'GB'];
    double value = bytes.toDouble();
    int i = 0;
    while (value >= 1024 && i < units.length - 1) {
      value /= 1024;
      i++;
    }
    return '${value.toStringAsFixed(1)} ${units[i]}';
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
