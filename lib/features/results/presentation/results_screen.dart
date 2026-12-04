import 'package:material_ui/material_ui.dart';

import '../../../core/export/clipboard_service.dart';
import '../../../core/export/export_service.dart';
import '../../../core/extraction/filter_service.dart';
import '../../../core/extraction/search_service.dart';
import '../../../core/extraction/unique_result.dart';
import '../../../shared/state/results_controller.dart';
import '../../../shared/widgets/empty_state.dart';
import 'widgets/export_sheet.dart';
import 'widgets/filter_tabs.dart';
import 'widgets/result_list_item.dart';
import 'widgets/results_search_field.dart';
import 'widgets/results_summary.dart';

/// The results screen showing extracted URLs and domains.
///
/// Provides real-time search and type filtering (All / URLs / Domains) plus
/// copy and export functionality (Stage 8).
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key, required this.controller});

  final ResultsController controller;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  final FilterService _filterService = const FilterService();
  final SearchService _searchService = const SearchService();
  final ClipboardService _clipboard = const ClipboardService();
  final ExportService _export = ExportService();

  ResultFilter _filter = ResultFilter.all;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (BuildContext context, Widget? child) {
          final List<UniqueResult> all = widget.controller.results;
          final List<UniqueResult> filtered = _filterService.filter(
            all,
            _filter,
          );
          final List<UniqueResult> visible = _searchService.search(
            filtered,
            _query,
          );

          final int total = all.length;
          final int urls = all.where((UniqueResult r) => r.isUrl).length;
          final int domains = all.where((UniqueResult r) => r.isDomain).length;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Results',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    _buildActions(context, all, visible),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: ResultsSummary(
                        total: total,
                        urls: urls,
                        domains: domains,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: FilterTabs(
                        selected: _filter,
                        urlsCount: urls,
                        domainsCount: domains,
                        onSelected: (ResultFilter f) {
                          setState(() => _filter = f);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: ResultsSearchField(
                        query: _query,
                        onChanged: (String value) {
                          setState(() => _query = value);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _buildBody(context, total, visible, filtered),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildActions(
    BuildContext context,
    List<UniqueResult> all,
    List<UniqueResult> visible,
  ) {
    return PopupMenuButton<_CopyAction>(
      tooltip: 'Copy & export',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (_CopyAction action) {
        switch (action) {
          case _CopyAction.visible:
            _copyValues(
              'Copy Visible Results',
              () => visible
                  .map((UniqueResult r) => r.value)
                  .toList(growable: false),
            );
          case _CopyAction.urls:
            _copyValues('Copy All URLs', _urlValues);
          case _CopyAction.domains:
            _copyValues('Copy All Domains', _domainValues);
          case _CopyAction.export:
            _openExportSheet(all, visible);
        }
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<_CopyAction>>[
        const PopupMenuItem<_CopyAction>(
          value: _CopyAction.visible,
          child: _MenuLabel(
            icon: Icons.copy_all_rounded,
            label: 'Copy Visible Results',
          ),
        ),
        const PopupMenuItem<_CopyAction>(
          value: _CopyAction.urls,
          child: _MenuLabel(icon: Icons.link_rounded, label: 'Copy All URLs'),
        ),
        const PopupMenuItem<_CopyAction>(
          value: _CopyAction.domains,
          child: _MenuLabel(
            icon: Icons.public_rounded,
            label: 'Copy All Domains',
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<_CopyAction>(
          value: _CopyAction.export,
          child: _MenuLabel(icon: Icons.ios_share_rounded, label: 'Export'),
        ),
      ],
    );
  }

  /// Copies values produced by [valuesProvider], showing success or failure.
  Future<void> _copyValues(
    String label,
    List<String> Function() valuesProvider,
  ) async {
    final List<String> values = valuesProvider();
    final bool ok = await _clipboard.copyAll(values);
    if (ok) {
      _showMessage('${values.length} copied.');
    } else if (values.isEmpty) {
      _showMessage('$label: nothing to copy.', isError: true);
    } else {
      _showMessage('Failed to copy to clipboard.', isError: true);
    }
  }

  /// Every unique URL value (ignoring filter and search), in original order.
  List<String> _urlValues() => widget.controller.results
      .where((UniqueResult r) => r.isUrl)
      .map((UniqueResult r) => r.value)
      .toList(growable: false);

  /// Every unique domain value (ignoring filter and search), in original order.
  List<String> _domainValues() => widget.controller.results
      .where((UniqueResult r) => r.isDomain)
      .map((UniqueResult r) => r.value)
      .toList(growable: false);

  Future<void> _copySingle(String value) async {
    final bool ok = await _clipboard.copySingle(value);
    _showMessage(ok ? 'Copied to clipboard.' : 'Failed to copy.', isError: !ok);
  }

  Future<void> _openExportSheet(
    List<UniqueResult> all,
    List<UniqueResult> visible,
  ) async {
    final ExportSelection? selection =
        await showModalBottomSheet<ExportSelection>(
          context: context,
          builder: (BuildContext context) => const ExportSheet(),
        );

    if (selection == null) return;

    final List<UniqueResult> scopeResults = _export.resolveScope(
      all,
      visible,
      selection.scope,
    );

    try {
      final bool ok = await _export.export(scopeResults, selection.format);
      if (ok) {
        _showMessage('Export ready (${selection.format.name.toUpperCase()}).');
      } else if (scopeResults.isEmpty) {
        _showMessage('Nothing to export.', isError: true);
      } else {
        _showMessage('Export failed.', isError: true);
      }
    } catch (_) {
      _showMessage('Export failed.', isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildBody(
    BuildContext context,
    int total,
    List<UniqueResult> visible,
    List<UniqueResult> filtered,
  ) {
    if (total == 0) {
      return const _CenteredState(
        icon: Icons.inventory_2_outlined,
        title: 'No results yet',
        message: 'Run a scan from the Home screen to extract URLs and domains.',
      );
    }

    if (filtered.isEmpty) {
      return _emptyForCurrentFilter();
    }

    if (visible.isEmpty) {
      return const _CenteredState(
        icon: Icons.search_off_rounded,
        title: 'No matches',
        message: 'No results match your search. Try a different query.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      itemCount: visible.length,
      itemBuilder: (BuildContext context, int index) {
        final UniqueResult item = visible[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ResultListItem(
            result: item,
            onCopy: () => _copySingle(item.value),
          ),
        );
      },
    );
  }

  Widget _emptyForCurrentFilter() {
    switch (_filter) {
      case ResultFilter.urls:
        return const _CenteredState(
          icon: Icons.link_off_rounded,
          title: 'No URLs',
          message: 'No URLs were found in the current scan.',
        );
      case ResultFilter.domains:
        return const _CenteredState(
          icon: Icons.public_off_rounded,
          title: 'No domains',
          message: 'No domains were found in the current scan.',
        );
      case ResultFilter.all:
        return const _CenteredState(
          icon: Icons.inventory_2_outlined,
          title: 'No results',
          message: 'No results to display.',
        );
    }
  }
}

/// The actions available in the results screen's overflow menu.
enum _CopyAction { visible, urls, domains, export }

/// A compact menu item label with an icon and text.
class _MenuLabel extends StatelessWidget {
  const _MenuLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.max,
      children: <Widget>[
        Icon(icon, size: 18),
        const SizedBox(width: 12),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}

/// A centered empty state with consistent padding.
class _CenteredState extends StatelessWidget {
  const _CenteredState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: EmptyState(icon: icon, title: title, message: message),
      ),
    );
  }
}
