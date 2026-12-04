import 'package:material_ui/material_ui.dart';

import '../../../../core/export/export_models.dart';

/// A bottom sheet letting the user choose an export scope and format.
///
/// Returns an [ExportSelection] when the user confirms, or `null` when
/// dismissed. The caller performs the actual export.
class ExportSheet extends StatefulWidget {
  const ExportSheet({super.key});

  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  ExportScope _scope = ExportScope.visible;
  ExportFormat _format = ExportFormat.txt;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Export Results',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Choose what to export and the file format.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Text('Scope', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _scopes
                  .map((ExportScope s) {
                    return ChoiceChip(
                      label: Text(_scopeLabel(s)),
                      selected: _scope == s,
                      onSelected: (_) => setState(() => _scope = s),
                    );
                  })
                  .toList(growable: false),
            ),
            const SizedBox(height: 20),
            Text('Format', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                for (final ExportFormat f in ExportFormat.values) ...<Widget>[
                  ChoiceChip(
                    label: Text(f.name.toUpperCase()),
                    selected: _format == f,
                    onSelected: (_) => setState(() => _format = f),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context)
                      .pop(ExportSelection(scope: _scope, format: _format));
                },
                icon: const Icon(Icons.ios_share_rounded),
                label: const Text('Export'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const List<ExportScope> _scopes = <ExportScope>[
    ExportScope.visible,
    ExportScope.all,
    ExportScope.urls,
    ExportScope.domains,
  ];

  String _scopeLabel(ExportScope s) {
    switch (s) {
      case ExportScope.visible:
        return 'Visible';
      case ExportScope.all:
        return 'All';
      case ExportScope.urls:
        return 'URLs';
      case ExportScope.domains:
        return 'Domains';
    }
  }
}

/// The user's export choice (scope + format).
class ExportSelection {
  const ExportSelection({required this.scope, required this.format});

  final ExportScope scope;
  final ExportFormat format;
}
