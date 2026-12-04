import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/glass_card.dart';
import '../../../../shared/widgets/section_header.dart';

/// The recent activity section (empty placeholder for future scan history).
class RecentActivity extends StatelessWidget {
  const RecentActivity({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(
          title: 'Recent Activity',
          subtitle: 'Your previous scans will appear here',
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          showBorder: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.history_rounded,
                size: 36,
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF6B7490)
                    : const Color(0xFF9AA0B4),
              ),
              const SizedBox(height: 12),
              Text(
                'No scans yet',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Run your first scan to see results here.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
