import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../../shared/widgets/stat_card.dart';

/// The statistics grid showing scan summary values.
class StatisticsSection extends StatelessWidget {
  const StatisticsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(
          title: 'Statistics',
          subtitle: 'Current scan summary',
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.2,
          children: const <Widget>[
            StatCard(
              label: 'Files Scanned',
              value: '0',
              icon: Icons.description_outlined,
            ),
            StatCard(
              label: 'URLs Found',
              value: '0',
              icon: Icons.link_rounded,
              accent: AppColors.violetAccent,
            ),
            StatCard(
              label: 'Unique Domains',
              value: '0',
              icon: Icons.public_rounded,
              accent: AppColors.success,
            ),
            StatCard(
              label: 'Duplicates Removed',
              value: '0',
              icon: Icons.filter_alt_off_outlined,
              accent: AppColors.warning,
            ),
          ],
        ),
      ],
    );
  }
}
