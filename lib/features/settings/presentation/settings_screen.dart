import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/update/update_manager.dart';
import '../../../shared/state/theme_controller.dart';
import '../../update/presentation/update_screen.dart';
import 'widgets/settings_group.dart';

/// The app settings screen.
///
/// Provides appearance (theme) selection, app information, and a manual
/// check-for-updates entry point.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.themeController,
    required this.updateManager,
  });

  final ThemeController themeController;
  final UpdateManager updateManager;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: themeController,
        builder: (BuildContext context, Widget? child) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Settings',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Customize your experience',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                SettingsGroup(
                  title: 'Appearance',
                  children: <Widget>[
                    _AppearanceTile(
                      icon: Icons.brightness_auto_rounded,
                      label: 'System',
                      value: ThemeMode.system,
                      selected: themeController.mode == ThemeMode.system,
                      onTap: () => themeController.setMode(ThemeMode.system),
                    ),
                    _divider,
                    _AppearanceTile(
                      icon: Icons.light_mode_rounded,
                      label: 'Light',
                      value: ThemeMode.light,
                      selected: themeController.mode == ThemeMode.light,
                      onTap: () => themeController.setMode(ThemeMode.light),
                    ),
                    _divider,
                    _AppearanceTile(
                      icon: Icons.dark_mode_rounded,
                      label: 'Dark',
                      value: ThemeMode.dark,
                      selected: themeController.mode == ThemeMode.dark,
                      onTap: () => themeController.setMode(ThemeMode.dark),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SettingsGroup(
                  title: 'Updates',
                  children: <Widget>[
                    ListTile(
                      leading: const Icon(
                        Icons.system_update_rounded,
                        size: 22,
                      ),
                      title: const Text('Check for Updates'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (BuildContext context) =>
                                UpdateScreen(manager: updateManager),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SettingsGroup(
                  title: 'App Information',
                  children: <Widget>[
                    const _InfoTile(
                      icon: Icons.info_outline_rounded,
                      label: 'App name',
                      value: AppConstants.appName,
                    ),
                    _divider,
                    const _InfoTile(
                      icon: Icons.code_rounded,
                      label: 'Version',
                      value: '1.0.0',
                    ),
                    _divider,
                    const _InfoTile(
                      icon: Icons.description_outlined,
                      label: 'Supported formats',
                      value: '.txt, .py',
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A divider for use within a settings group.
const Widget _divider = Divider(height: 1, thickness: 1);

/// A selectable appearance tile (radio-style list item).
class _AppearanceTile extends StatelessWidget {
  const _AppearanceTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final ThemeMode value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, size: 22),
      title: Text(label),
      trailing: selected
          ? const Icon(Icons.check_circle_rounded, color: AppColors.neonCyan)
          : const Icon(Icons.circle_outlined, color: AppColors.textTertiary),
      onTap: onTap,
    );
  }
}

/// A read-only informational tile.
class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, size: 22),
      title: Text(label),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 160),
        child: Text(
          value,
          textAlign: TextAlign.end,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}
