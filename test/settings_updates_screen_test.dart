import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:domainextractor/core/update/app_version.dart';
import 'package:domainextractor/core/update/manifest_client.dart';
import 'package:domainextractor/core/update/update_manager.dart';
import 'package:domainextractor/core/update/update_manifest.dart';
import 'package:domainextractor/features/settings/presentation/settings_screen.dart';
import 'package:domainextractor/features/update/presentation/update_screen.dart';
import 'package:domainextractor/shared/state/theme_controller.dart';

/// A fake manifest client returning a fixed manifest (no network).
class _FakeManifestClient extends ManifestClient {
  _FakeManifestClient(this._manifest);

  final UpdateManifest _manifest;

  @override
  Future<UpdateManifest> fetch() async => _manifest;
}

void main() {
  testWidgets('Settings shows the shared installed version and build', (
    WidgetTester tester,
  ) async {
    final ThemeController theme = ThemeController();
    final UpdateManager manager = UpdateManager(
      installedProvider: () async =>
          const InstalledInfo(version: '1.0.1', buildNumber: '2'),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsScreen(themeController: theme, updateManager: manager),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1.0.1'), findsWidgets);
    expect(find.text('2'), findsWidgets);
    expect(find.text('App name'), findsOneWidget);
    expect(find.text('Installed version'), findsOneWidget);
    expect(find.text('Build number'), findsOneWidget);
  });

  testWidgets('Updates screen renders installed/latest and update-available', (
    WidgetTester tester,
  ) async {
    const String sha =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    final UpdateManifest manifest = UpdateManifest(
      versionName: '1.0.2',
      versionCode: 3,
      releaseNotes: 'Release notes text',
      apkUrl: 'https://example.com/a.apk',
      sha256: sha,
    );
    final UpdateManager manager = UpdateManager(
      client: _FakeManifestClient(manifest),
      installedProvider: () async =>
          const InstalledInfo(version: '1.0.1', buildNumber: '2'),
    );

    await tester.pumpWidget(MaterialApp(home: UpdateScreen(manager: manager)));
    await tester.pumpAndSettle();

    expect(find.text('Installed'), findsOneWidget);
    expect(find.text('Latest'), findsOneWidget);
    // version of both installed and latest are shown
    expect(find.text('1.0.1'), findsWidgets);
    expect(find.text('1.0.2'), findsWidgets);
    // update available card
    expect(find.text('Update Available'), findsOneWidget);
    expect(find.text('Release notes text'), findsOneWidget);
  });
}
