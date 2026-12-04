import 'package:material_ui/material_ui.dart';

import '../core/update/update_manager.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/results/presentation/results_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../shared/state/results_controller.dart';
import '../shared/state/theme_controller.dart';

/// The root navigation shell hosting the bottom navigation bar.
///
/// Owns the shared [ResultsController] and coordinates switching between the
/// Home, Results, and Settings tabs.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.themeController,
    required this.updateManager,
  });

  final ThemeController themeController;
  final UpdateManager updateManager;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  final ResultsController _resultsController = ResultsController();

  @override
  void dispose() {
    _resultsController.dispose();
    super.dispose();
  }

  void _showResults() {
    setState(() => _selectedIndex = 1);
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = <Widget>[
      HomeScreen(
        resultsController: _resultsController,
        onShowResults: _showResults,
      ),
      ResultsScreen(controller: _resultsController),
      SettingsScreen(
        themeController: widget.themeController,
        updateManager: widget.updateManager,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (int index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Results',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
