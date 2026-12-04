import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/glass_card.dart';

/// A titled group of settings items rendered inside a glass card.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  letterSpacing: 1.0,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        GlassCard(
          padding: EdgeInsets.zero,
          showBorder: true,
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }
}
