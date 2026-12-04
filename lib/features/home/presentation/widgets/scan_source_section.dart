import 'package:material_ui/material_ui.dart';

import '../../../../core/models/scan_source.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/glass_card.dart';
import '../../../../shared/widgets/section_header.dart';
import '../scan_source_controller.dart';

/// The scan source section: lets the user choose files or a folder.
///
/// Displays the selection buttons, an empty state, and the list of selected
/// sources (with per-item remove and a clear-all action).
class ScanSourceSection extends StatelessWidget {
  const ScanSourceSection({
    super.key,
    required this.controller,
    required this.onError,
  });

  final ScanSourceController controller;

  /// Callback invoked with non-fatal selection outcomes (e.g. errors).
  final ValueChanged<SelectionResult> onError;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(
          title: 'Scan Source',
          subtitle: 'Choose files or a folder to scan',
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: _SourceButton(
                icon: Icons.file_copy_outlined,
                label: 'Select Files',
                onTap: () => _handleResult(context, controller.pickFiles()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SourceButton(
                icon: Icons.folder_outlined,
                label: 'Select Folder',
                onTap: () => _handleResult(context, controller.pickFolder()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ListenableBuilder(
          listenable: controller,
          builder: (BuildContext context, Widget? child) {
            final List<ScanSource> sources = controller.sources;
            if (sources.isEmpty) {
              return const _EmptyState();
            }
            return _SelectedSources(
              sources: sources,
              onRemove: controller.remove,
              onClear: controller.clear,
            );
          },
        ),
      ],
    );
  }

  Future<void> _handleResult(
    BuildContext context,
    Future<SelectionResult> future,
  ) async {
    final SelectionResult result = await future;
    // Errors are reported upward; ignore other outcomes.
    if (result is SelectionError) {
      onError(result);
    }
  }
}

/// A tappable source selection button.
class _SourceButton extends StatelessWidget {
  const _SourceButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      showBorder: true,
      onTap: onTap,
      child: Column(
        children: <Widget>[
          Icon(icon, size: 28, color: AppColors.neonCyan),
          const SizedBox(height: 10),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    );
  }
}

/// Empty state shown when no sources are selected.
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final Color tint = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textTertiary
        : const Color(0xFF9AA0B4);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.black.withValues(alpha: 0.16)
            : const Color(0xFFECEFF6),
        border: Border.all(color: AppColors.glassBorder, width: 1),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 20, color: tint),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No source selected yet',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// The list of selected sources with per-item remove and clear-all actions.
class _SelectedSources extends StatelessWidget {
  const _SelectedSources({
    required this.sources,
    required this.onRemove,
    required this.onClear,
  });

  final List<ScanSource> sources;
  final ValueChanged<ScanSource> onRemove;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${sources.length} ${sources.length == 1 ? 'source' : 'sources'} selected',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            TextButton(
              onPressed: onClear,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: AppColors.error,
              ),
              child: const Text('Clear All'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...sources.map(
          (ScanSource source) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SourceTile(
              source: source,
              onRemove: () => onRemove(source),
            ),
          ),
        ),
      ],
    );
  }
}

/// A single selected source row with icon, name, type badge, and remove action.
class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.source, required this.onRemove});

  final ScanSource source;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final bool isFolder = source.isFolder;

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      showBorder: true,
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: (isFolder ? AppColors.violetAccent : AppColors.neonCyan)
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isFolder ? Icons.folder_rounded : Icons.description_rounded,
              size: 20,
              color: isFolder ? AppColors.violetAccent : AppColors.neonCyan,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  source.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  isFolder ? 'Folder' : 'File',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: 'Remove',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}
