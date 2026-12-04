import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:domainextractor/core/extraction/scan_models.dart';
import 'package:domainextractor/core/extraction/unique_result.dart';
import 'package:domainextractor/features/results/presentation/results_screen.dart';
import 'package:domainextractor/shared/state/results_controller.dart';

UniqueResult _url(String value, [String source = 'a.txt']) => UniqueResult(
  value: value,
  type: ExtractedItemType.url,
  primarySource: source,
  allSources: <String>[source],
);

UniqueResult _domain(String value, [String source = 'b.txt']) => UniqueResult(
  value: value,
  type: ExtractedItemType.domain,
  primarySource: source,
  allSources: <String>[source],
);

Widget _wrap(ResultsController controller) {
  return MaterialApp(
    home: Scaffold(body: ResultsScreen(controller: controller)),
  );
}

void main() {
  testWidgets('renders results and correct statistics', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[
        _url('https://example.com'),
        _domain('example.com'),
        _domain('example.org'),
      ],
      filesScanned: 2,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    expect(find.text('Results'), findsOneWidget);
    expect(find.text('3'), findsOneWidget); // Total results
    expect(find.text('1'), findsOneWidget); // URLs
    expect(find.text('2'), findsOneWidget); // Domains
    expect(find.text('https://example.com'), findsOneWidget);
    expect(find.text('example.com'), findsOneWidget);
    expect(find.text('example.org'), findsOneWidget);
  });

  testWidgets('empty state shows when no results', (WidgetTester tester) async {
    final ResultsController controller = ResultsController();
    await tester.pumpWidget(_wrap(controller));

    expect(find.text('No results yet'), findsOneWidget);
  });

  testWidgets('filter to URLs shows only URLs', (WidgetTester tester) async {
    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[
        _url('https://example.com'),
        _domain('example.org'),
      ],
      filesScanned: 1,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    await tester.tap(find.text('URLs (1)'));
    await tester.pumpAndSettle();

    expect(find.text('https://example.com'), findsOneWidget);
    expect(find.text('example.org'), findsNothing);
  });

  testWidgets('filter to Domains shows only domains', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[
        _url('https://example.com'),
        _domain('example.org'),
      ],
      filesScanned: 1,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    await tester.tap(find.text('Domains (1)'));
    await tester.pumpAndSettle();

    expect(find.text('example.org'), findsOneWidget);
    expect(find.text('https://example.com'), findsNothing);
  });

  testWidgets('search filters results and restore on clear', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[
        _url('https://example.com'),
        _domain('example.org'),
      ],
      filesScanned: 1,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    await tester.enterText(find.byType(SearchBar), 'example.com');
    await tester.pumpAndSettle();

    expect(find.text('https://example.com'), findsOneWidget);
    expect(find.text('example.org'), findsNothing);

    // Clear the search.
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.text('https://example.com'), findsOneWidget);
    expect(find.text('example.org'), findsOneWidget);
  });

  testWidgets('search with no matches shows empty state', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[_url('https://example.com')],
      filesScanned: 1,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    await tester.enterText(find.byType(SearchBar), 'nothing matches');
    await tester.pumpAndSettle();

    expect(find.text('No matches'), findsOneWidget);
  });

  testWidgets('long URL does not overflow (renders without exception)', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();
    final String long = 'https://example.com/${'a' * 200}?x=${'b' * 100}';
    controller.update(
      results: <UniqueResult>[_url(long)],
      filesScanned: 1,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    expect(find.text(long), findsOneWidget);
    // No overflow errors raised during layout.
    expect(tester.takeException(), isNull);
  });

  testWidgets('search combines with active URL filter and preserves filter', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[
        _url('https://alpha.com/home'),
        _url('https://beta.org/about'),
        _domain('alpha-docs.example.com'),
        _domain('beta-wiki.example.org'),
      ],
      filesScanned: 2,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    // 1. Select the URLs filter.
    await tester.tap(find.text('URLs (2)'));
    await tester.pumpAndSettle();

    expect(find.text('https://alpha.com/home'), findsOneWidget);
    expect(find.text('https://beta.org/about'), findsOneWidget);
    expect(find.text('alpha-docs.example.com'), findsNothing); // domain hidden

    // 2. Enter a search query matching only one URL.
    await tester.enterText(find.byType(SearchBar), 'alpha');
    await tester.pumpAndSettle();

    expect(find.text('https://alpha.com/home'), findsOneWidget);
    expect(find.text('https://beta.org/about'), findsNothing);
    // Domains remain hidden even though one matches 'alpha'.
    expect(find.text('alpha-docs.example.com'), findsNothing);
    expect(find.text('beta-wiki.example.org'), findsNothing);

    // 3. Clear the search query.
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // All URLs for the still-active filter are visible again.
    expect(find.text('https://alpha.com/home'), findsOneWidget);
    expect(find.text('https://beta.org/about'), findsOneWidget);
    expect(find.text('alpha-docs.example.com'), findsNothing);

    // The URLs filter remains selected.
    expect(find.text('URLs (2)'), findsOneWidget);
  });

  testWidgets(
    'search combines with active Domains filter and preserves filter',
    (WidgetTester tester) async {
      final ResultsController controller = ResultsController();
      controller.update(
        results: <UniqueResult>[
          _url('https://alpha.com/home'),
          _domain('alpha-docs.example.com'),
          _domain('beta-wiki.example.org'),
        ],
        filesScanned: 2,
        issues: const <ScanIssue>[],
      );

      await tester.pumpWidget(_wrap(controller));

      // Select the Domains filter.
      await tester.tap(find.text('Domains (2)'));
      await tester.pumpAndSettle();

      expect(find.text('alpha-docs.example.com'), findsOneWidget);
      expect(find.text('beta-wiki.example.org'), findsOneWidget);
      expect(find.text('https://alpha.com/home'), findsNothing); // URL hidden

      // Search within domains.
      await tester.enterText(find.byType(SearchBar), 'wiki');
      await tester.pumpAndSettle();

      expect(find.text('beta-wiki.example.org'), findsOneWidget);
      expect(find.text('alpha-docs.example.com'), findsNothing);
      expect(find.text('https://alpha.com/home'), findsNothing);

      // Clear and confirm the Domains filter is still active.
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      expect(find.text('alpha-docs.example.com'), findsOneWidget);
      expect(find.text('beta-wiki.example.org'), findsOneWidget);
      expect(find.text('Domains (2)'), findsOneWidget);
    },
  );

  testWidgets('copy and export actions are visible with results', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[_url('https://example.com')],
      filesScanned: 1,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    // Per-item copy icon and the overflow menu button are present.
    expect(find.byIcon(Icons.copy_rounded), findsOneWidget);
    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
  });

  testWidgets('individual copy tap shows feedback', (
    WidgetTester tester,
  ) async {
    // Mock the platform clipboard so Clipboard.setData completes in tests.
    String? clipText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          clipText =
              (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[_url('https://example.com')],
      filesScanned: 1,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    await tester.tap(find.byIcon(Icons.copy_rounded));
    await tester.pumpAndSettle();

    expect(clipText, 'https://example.com');
    expect(find.text('Copied to clipboard.'), findsOneWidget);
  });

  testWidgets('overflow menu shows copy and export options', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[
        _url('https://example.com'),
        _domain('example.org'),
      ],
      filesScanned: 1,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Copy Visible Results'), findsOneWidget);
    expect(find.text('Copy All URLs'), findsOneWidget);
    expect(find.text('Copy All Domains'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });

  testWidgets('export bottom sheet shows TXT and CSV and scopes', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();
    controller.update(
      results: <UniqueResult>[
        _url('https://example.com'),
        _domain('example.org'),
      ],
      filesScanned: 1,
      issues: const <ScanIssue>[],
    );

    await tester.pumpWidget(_wrap(controller));

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();

    expect(find.text('Export Results'), findsOneWidget);
    expect(find.text('TXT'), findsOneWidget);
    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('Visible'), findsOneWidget);
    expect(find.text('All'), findsWidgets);
    expect(find.text('URLs'), findsWidgets);
    expect(find.text('Domains'), findsWidgets);
  });

  testWidgets('empty state still renders the overflow menu safely', (
    WidgetTester tester,
  ) async {
    final ResultsController controller = ResultsController();

    await tester.pumpWidget(_wrap(controller));

    expect(find.text('No results yet'), findsOneWidget);
    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
  });

  testWidgets(
    'Copy All URLs copies all URLs regardless of active filter and search',
    (WidgetTester tester) async {
      String? clipText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            clipText =
                (call.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      final ResultsController controller = ResultsController();
      controller.update(
        results: <UniqueResult>[
          _url('https://Alpha.com/Path'),
          _url('https://beta.com'),
          _domain('example.org'),
        ],
        filesScanned: 2,
        issues: const <ScanIssue>[],
      );

      await tester.pumpWidget(_wrap(controller));

      // Activate the URLs filter and a search that narrows the visible list.
      await tester.tap(find.text('URLs (2)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(SearchBar), 'beta');
      await tester.pumpAndSettle();

      // Copy All URLs (ignores filter + search).
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy All URLs'));
      await tester.pumpAndSettle();

      // Both URLs copied in original order with exact casing preserved.
      expect(clipText, 'https://Alpha.com/Path\nhttps://beta.com');
    },
  );

  testWidgets(
    'Copy All Domains copies all domains regardless of filter and search',
    (WidgetTester tester) async {
      String? clipText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            clipText =
                (call.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      final ResultsController controller = ResultsController();
      controller.update(
        results: <UniqueResult>[
          _url('https://example.com'),
          _domain('Alpha.example.org'),
          _domain('beta.example.org'),
        ],
        filesScanned: 2,
        issues: const <ScanIssue>[],
      );

      await tester.pumpWidget(_wrap(controller));

      // Activate Domains filter and a search narrowing the visible list.
      await tester.tap(find.text('Domains (2)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(SearchBar), 'beta');
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy All Domains'));
      await tester.pumpAndSettle();

      // Both domains copied in original order with exact casing preserved.
      expect(clipText, 'Alpha.example.org\nbeta.example.org');
    },
  );
}
