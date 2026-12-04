import 'package:material_ui/material_ui.dart';

/// A rounded search field for filtering results.
class ResultsSearchField extends StatelessWidget {
  const ResultsSearchField({
    super.key,
    required this.query,
    required this.onChanged,
  });

  final String query;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SearchBar(
      hintText: 'Search results…',
      leading: const Icon(Icons.search_rounded),
      trailing: query.isEmpty
          ? null
          : <Widget>[
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                tooltip: 'Clear search',
                onPressed: () => onChanged(''),
              ),
            ],
      onChanged: onChanged,
      elevation: const WidgetStatePropertyAll<double>(0),
      backgroundColor: WidgetStatePropertyAll<Color>(
        Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF12172E)
            : const Color(0xFFECEEF5),
      ),
      surfaceTintColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      side: const WidgetStatePropertyAll<BorderSide>(
        BorderSide(color: Colors.transparent),
      ),
      textStyle: WidgetStatePropertyAll<TextStyle>(
        Theme.of(context).textTheme.bodyLarge ?? const TextStyle(fontSize: 16),
      ),
    );
  }
}
