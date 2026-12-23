import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/widgets/medical_disclaimer.dart';
import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/estimate/domain/estimate_name.dart';
import 'package:snapcal/features/estimate/domain/manual_entry.dart';
import 'package:snapcal/features/estimate/domain/nutrient_range.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// A meal typed in by the user. Nothing here calls the estimator or the scan
/// counter.
class ManualEntryScreen extends ConsumerStatefulWidget {
  const ManualEntryScreen({super.key});

  @override
  ConsumerState<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

/// One amount: a value or low end, and an optional high end.
class _Amount {
  _Amount(this.max, this.step);

  final double max;
  final double step;
  final first = TextEditingController();
  final second = TextEditingController();

  ManualAmount parse() =>
      parseManualAmount(first.text, second.text, max: max, step: step);

  void dispose() {
    first.dispose();
    second.dispose();
  }
}

class _ManualEntryScreenState extends ConsumerState<ManualEntryScreen> {
  final _name = TextEditingController();
  final _kcal = _Amount(kMaxKcalPerItem, kKcalRoundStep);
  final _protein = _Amount(kMaxMacroGramsPerItem, kMacroRoundStep);
  final _carbs = _Amount(kMaxMacroGramsPerItem, kMacroRoundStep);
  final _fat = _Amount(kMaxMacroGramsPerItem, kMacroRoundStep);

  /// Messages appear after the first try to save, then follow the typing.
  bool _checked = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    for (final a in [_kcal, _protein, _carbs, _fat]) {
      a.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _checked = true);
    final kcal = _kcal.parse();
    final macros = [_protein.parse(), _carbs.parse(), _fat.parse()];
    final NutrientRange? energy = kcal.range;
    if (cleanItemName(_name.text).isEmpty ||
        energy == null ||
        macros.any((m) => m.error != null)) {
      return;
    }
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(mealLogTodayProvider.notifier)
          .save(
            manualMeal(
              name: _name.text,
              kcal: energy,
              protein: macros[0].range,
              carbs: macros[1].range,
              fat: macros[2].range,
            ),
          );
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l.logSaveFailed)));
      if (mounted) setState(() => _busy = false);
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(l.logSaved)));
    // The user may have gone back while the write ran; popping then would
    // remove Home.
    if (route?.isCurrent ?? false) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);

    String? message(_Amount amount, {bool required = false}) {
      if (!_checked) return null;
      final parsed = amount.parse();
      return switch (parsed.error) {
        ManualAmountError.notNumber => l.manualNotNumber,
        ManualAmountError.outOfRange => l.manualOutOfRange(amount.max.toInt()),
        null =>
          required && parsed.range == null ? l.manualCaloriesRequired : null,
      };
    }

    Widget field(TextEditingController controller, String label) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );

    List<Widget> amount(String title, _Amount a, {bool required = false}) => [
      const SizedBox(height: 16),
      Text(title, style: theme.textTheme.titleSmall),
      field(a.first, l.manualValue),
      field(a.second, l.manualHigh),
      if (message(a, required: required) case final text?) _Message(text),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l.manualTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.manualHint),
            const SizedBox(height: 16),
            Text(l.manualName, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              maxLength: kMaxNameLength,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
            if (_checked && cleanItemName(_name.text).isEmpty)
              _Message(l.manualNameRequired),
            ...amount(l.manualCalories, _kcal, required: true),
            ...amount(l.manualProtein, _protein),
            ...amount(l.manualCarbs, _carbs),
            ...amount(l.manualFat, _fat),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(l.logSave),
            ),
            const SizedBox(height: 12),
            const MedicalDisclaimer(),
          ],
        ),
      ),
    );
  }
}

/// A validation message in ordinary text colour: nothing on a food screen is
/// painted red.
class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}
