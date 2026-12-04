import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../core/update/update_manager.dart';
import '../shared/state/theme_controller.dart';
import 'main_shell.dart';

/// Root application widget.
///
/// Configures the app theme, title, and entry navigation shell. The theme
/// mode is driven by a [ThemeController] so it can switch between
/// light/dark/system at runtime and persist the choice.
class DomainExtractorApp extends StatefulWidget {
  const DomainExtractorApp({super.key});

  @override
  State<DomainExtractorApp> createState() => _DomainExtractorAppState();
}

class _DomainExtractorAppState extends State<DomainExtractorApp> {
  final ThemeController _themeController = ThemeController();
  final UpdateManager _updateManager = UpdateManager();

  @override
  void initState() {
    super.initState();
    _themeController.load();
    // Non-blocking background update check on start (no forced popup).
    _updateManager.checkForUpdates();
  }

  @override
  void dispose() {
    _themeController.dispose();
    _updateManager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeController,
      builder: (BuildContext context, Widget? child) {
        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: _themeController.mode,
          home: MainShell(
            themeController: _themeController,
            updateManager: _updateManager,
          ),
        );
      },
    );
  }
}
