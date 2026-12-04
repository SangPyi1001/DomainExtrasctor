import 'package:material_ui/material_ui.dart';

import '../../../core/extraction/dedup_service.dart';
import '../../../core/extraction/extraction_engine.dart';
import '../../../core/extraction/extraction_result.dart';
import '../../../core/extraction/unique_result.dart';
import '../../../shared/state/results_controller.dart';
import '../../../shared/widgets/gradient_button.dart';
import 'scan_source_controller.dart';
import 'widgets/app_header.dart';
import 'widgets/recent_activity.dart';
import 'widgets/scan_source_section.dart';
import 'widgets/statistics_section.dart';
import 'widgets/welcome_section.dart';

/// The main dashboard screen.
///
/// Owns the [ScanSourceController] and wires file/folder selection and the
/// extraction engine to the primary action button. On completion it publishes
/// results via [resultsController] and switches to the Results tab.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.resultsController,
    required this.onShowResults,
  });

  final ResultsController resultsController;
  final VoidCallback onShowResults;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScanSourceController _controller = ScanSourceController();
  final ExtractionEngine _engine = ExtractionEngine();
  final DedupService _dedup = const DedupService();

  bool _isScanning = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleSelection(SelectionResult result) {
    if (result is SelectionError) {
      _showMessage(result.message, isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleStartScan() async {
    if (_isScanning) return; // Prevent simultaneous scans.

    setState(() => _isScanning = true);

    try {
      final ExtractionResult result = await _engine.extract(
        _controller.sources,
      );

      if (!mounted) return;

      // Deduplicate into unique results (Stage 6).
      final List<UniqueResult> unique = _dedup.deduplicate(result.items);

      // Publish to the shared controller so the Results screen can render them.
      widget.resultsController.update(
        results: unique,
        filesScanned: result.filesScanned,
        issues: result.issues,
      );

      final int uniqueUrls = unique.where((UniqueResult r) => r.isUrl).length;
      final int uniqueDomains = unique
          .where((UniqueResult r) => r.isDomain)
          .length;
      final int duplicatesRemoved = result.items.length - unique.length;

      final int issues = result.issues.length;
      final String summary =
          'Found $uniqueUrls URLs and $uniqueDomains domains '
          '($duplicatesRemoved duplicates removed) across '
          '${result.filesScanned} files'
          '${issues > 0 ? ' ($issues issue${issues == 1 ? '' : 's'})' : ''}.';

      _showMessage(summary);

      // Navigate to the Results tab.
      widget.onShowResults();
    } catch (e) {
      if (!mounted) return;
      _showMessage('Scan failed: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const AppHeader(),
            const SizedBox(height: 24),
            const WelcomeSection(),
            const SizedBox(height: 24),
            ScanSourceSection(
              controller: _controller,
              onError: _handleSelection,
            ),
            const SizedBox(height: 20),
            ListenableBuilder(
              listenable: _controller,
              builder: (BuildContext context, Widget? child) {
                return GradientButton(
                  label: _isScanning ? 'Scanning…' : 'Start Scan',
                  icon: _isScanning ? null : Icons.play_arrow_rounded,
                  isLoading: _isScanning,
                  onPressed: _controller.hasSources && !_isScanning
                      ? _handleStartScan
                      : null,
                );
              },
            ),
            const SizedBox(height: 28),
            const StatisticsSection(),
            const SizedBox(height: 28),
            const RecentActivity(),
          ],
        ),
      ),
    );
  }
}
