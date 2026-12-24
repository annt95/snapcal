import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/platform/document_saver.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/meal_log/domain/meal_log_csv.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The header row in the app language, in the order of [kMealLogCsvColumns]
/// (or of [kMealLogCsvTextColumns] without amounts).
List<String> mealLogCsvHeader(AppLocalizations l, {bool withAmounts = true}) {
  List<String> pair(String name, String unit) => [
    l.csvLowEstimate(name, unit),
    l.csvHighEstimate(name, unit),
  ];
  return [
    l.csvDate,
    l.csvTimeUtc,
    l.csvMealId,
    l.csvConfidence,
    l.csvEstimatedFrom,
    l.csvFood,
    if (withAmounts) ...[
      l.csvPortion,
      ...pair(l.csvWeight, 'g'),
      ...pair(l.csvCalories, 'kcal'),
      ...pair(l.estimateProtein, 'g'),
      ...pair(l.estimateCarbs, 'g'),
      ...pair(l.estimateFat, 'g'),
    ],
  ];
}

/// Settings row that saves the whole meal log as a CSV file. While calorie
/// numbers are hidden the file has none either, and the row says so.
class ExportLogTile extends ConsumerStatefulWidget {
  const ExportLogTile({super.key});

  @override
  ConsumerState<ExportLogTile> createState() => _ExportLogTileState();
}

class _ExportLogTileState extends ConsumerState<ExportLogTile> {
  bool _exporting = false;

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    // Taken now: the user may leave Settings before the file is written, and
    // must still hear how it went.
    final messenger = ScaffoldMessenger.of(context);
    final message = await _save(AppLocalizations.of(context));
    if (mounted) setState(() => _exporting = false);
    if (message == null || !messenger.mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// What to tell the user, or null when they backed out.
  Future<String?> _save(AppLocalizations l) async {
    final withAmounts = !ref.read(hideNumbersProvider);
    final today = localDateKey(ref.read(mealLogClockProvider)());
    final saver = ref.read(documentSaverProvider);
    final String csv;
    final bool complete;
    try {
      final log = await ref.read(mealLogStoreProvider).all();
      complete = log.complete;
      if (log.entries.isEmpty) {
        return complete ? l.exportLogEmpty : l.logLoadFailed;
      }
      csv = encodeMealLogCsv(
        log.entries,
        header: mealLogCsvHeader(l, withAmounts: withAmounts),
        withAmounts: withAmounts,
      );
    } on Exception {
      return l.logLoadFailed;
    }
    final result = await saver.save(
      name: 'snapcal-$today.csv',
      mimeType: 'text/csv',
      text: csv,
    );
    return switch (result) {
      SaveDocumentResult.saved =>
        complete ? l.exportLogDone : l.exportLogIncomplete,
      SaveDocumentResult.cancelled => null,
      SaveDocumentResult.failed => l.exportLogNotSaved,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.file_download_outlined),
      title: Text(l.exportLogTitle),
      subtitle: Text(
        ref.watch(hideNumbersProvider)
            ? l.exportLogSubtitleHidden
            : l.exportLogSubtitle,
      ),
      enabled: !_exporting,
      onTap: _export,
    );
  }
}
