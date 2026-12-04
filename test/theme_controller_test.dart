import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:domainextractor/shared/state/theme_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('defaults to system when nothing is stored', () async {
    final ThemeController controller = ThemeController();
    await controller.load();
    expect(controller.mode, ThemeMode.system);
  });

  test('persists and reloads a selected theme', () async {
    final ThemeController controller = ThemeController();
    await controller.load();
    await controller.setMode(ThemeMode.dark);

    // A fresh controller reads the persisted value.
    final ThemeController reloaded = ThemeController();
    await reloaded.load();
    expect(reloaded.mode, ThemeMode.dark);
  });

  test('selecting light persists light', () async {
    final ThemeController controller = ThemeController();
    await controller.load();
    await controller.setMode(ThemeMode.light);

    final ThemeController reloaded = ThemeController();
    await reloaded.load();
    expect(reloaded.mode, ThemeMode.light);
  });
}
