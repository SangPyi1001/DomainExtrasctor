import 'package:material_ui/material_ui.dart';

import '../../../../core/extraction/unique_result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/glass_card.dart';

/// A single result row showing the value, type badge, source information, and
/// a copy action.
class ResultListItem extends StatelessWidget {
  const ResultListItem({
    super.key,
    required this.result,
    required this.onCopy,
  });

  final UniqueResult result;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final bool isUrl = result.isUrl;
    final Color accent = isUrl ? AppColors.neonCyan : AppColors.violetAccent;
    final IconData icon = isUrl ? Icons.link_rounded : Icons.public_rounded;

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      showBorder: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    result.value,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isUrl ? 'URL' : 'Domain',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _sourceLabel(result),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: onCopy,
            tooltip: 'Copy',
            icon: const Icon(Icons.copy_rounded, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  /// Builds a concise source label from the tracked source files.
  String _sourceLabel(UniqueResult result) {
    if (result.allSources.isEmpty) return '';
    if (result.allSources.length == 1) return result.primarySource;
    return '${result.primarySource} +${result.allSources.length - 1} more';
  }
}
