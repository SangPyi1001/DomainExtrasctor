import 'package:material_ui/material_ui.dart';

import '../../../../core/extraction/unique_result.dart';

/// The filter tabs switching between All, URLs, and Domains.
class FilterTabs extends StatelessWidget {
  const FilterTabs({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.urlsCount,
    required this.domainsCount,
  });

  final ResultFilter selected;
  final ValueChanged<ResultFilter> onSelected;

  /// Counts surfaced on the tab labels.
  final int urlsCount;
  final int domainsCount;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<ResultFilter>(
      segments: <ButtonSegment<ResultFilter>>[
        ButtonSegment<ResultFilter>(
          value: ResultFilter.all,
          icon: const Icon(Icons.all_inclusive_rounded),
          label: const Text('All'),
        ),
        ButtonSegment<ResultFilter>(
          value: ResultFilter.urls,
          icon: const Icon(Icons.link_rounded),
          label: Text('URLs ($urlsCount)'),
        ),
        ButtonSegment<ResultFilter>(
          value: ResultFilter.domains,
          icon: const Icon(Icons.public_rounded),
          label: Text('Domains ($domainsCount)'),
        ),
      ],
      selected: <ResultFilter>{selected},
      onSelectionChanged: (Set<ResultFilter> selection) {
        if (selection.isNotEmpty) {
          onSelected(selection.first);
        }
      },
      showSelectedIcon: false,
      style: ButtonStyle(
        textStyle: const WidgetStatePropertyAll<TextStyle>(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
