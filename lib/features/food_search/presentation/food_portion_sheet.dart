import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/core/widgets/medical_disclaimer.dart';
import 'package:snapcal/features/estimate/presentation/range_format.dart';
import 'package:snapcal/features/food_search/domain/food_meal.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_search.dart';
import 'package:snapcal/features/food_search/domain/food_source.dart';
import 'package:snapcal/features/meal_log/presentation/meal_log_controller.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Which language a name is in, when it is not the UI's.
String foodLanguageTag(AppLocalizations l, String language) =>
    language == 'pt' ? l.foodNamePortuguese : l.foodNameEnglish;

String _unitLabel(AppLocalizations l, FoodUnit unit) => switch (unit) {
  FoodUnit.typ => l.foodUnitTypical,
  FoodUnit.cup => l.foodUnitCup,
  FoodUnit.tbsp => l.foodUnitTbsp,
  FoodUnit.tsp => l.foodUnitTsp,
  FoodUnit.floz => l.foodUnitFloz,
  FoodUnit.small => l.foodUnitSmall,
  FoodUnit.medium => l.foodUnitMedium,
  FoodUnit.large => l.foodUnitLarge,
  FoodUnit.piece => l.foodUnitPiece,
  FoodUnit.slice => l.foodUnitSlice,
};

/// Choose an amount of [food] and save it. True when a meal was saved.
Future<bool> showFoodPortionSheet(BuildContext context, FoodRow food) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _PortionSheet(food),
    ) ??
    false;

/// Grams used when a food has no portions.
const int _fallbackGrams = 100;

class _PortionSheet extends ConsumerStatefulWidget {
  const _PortionSheet(this.food);

  final FoodRow food;

  @override
  ConsumerState<_PortionSheet> createState() => _PortionSheetState();
}

class _PortionSheetState extends ConsumerState<_PortionSheet> {
  final _field = TextEditingController();
  late final int _max = maxGramsFor(widget.food);

  /// The selected chip: the typical amount, else the first one. Null only for
  /// a food without portions.
  late FoodUnit? _unit = widget.food.portions.any((p) => p.unit == FoodUnit.typ)
      ? FoodUnit.typ
      : widget.food.portions.firstOrNull?.unit;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    // With numbers hidden the field starts empty: a filled one would show the
    // very number the user chose not to see.
    if (!ref.read(hideNumbersProvider)) _field.text = '$_chosenGrams';
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  /// The field takes whole grams only, so "1.200" is never misread.
  int _whole(double grams) => math.max(1, grams.round());

  /// The grams of the selected chip.
  int get _chosenGrams {
    for (final p in widget.food.portions) {
      if (p.unit == _unit) return _whole(p.grams);
    }
    return math.min(_fallbackGrams, _max);
  }

  /// Null when the field holds no usable amount. Empty means the selected chip
  /// only while numbers are hidden; with no chip an amount has to be typed, or
  /// a figure the user never saw would be saved.
  int? _grams({required bool hidden}) {
    if (_field.text.isEmpty) {
      return hidden && _unit != null ? _chosenGrams : null;
    }
    final grams = int.tryParse(_field.text);
    return grams == null || grams < 1 || grams > _max ? null : grams;
  }

  Future<void> _save(int grams, String name) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref
          .read(mealLogTodayProvider.notifier)
          .save(foodMeal(widget.food, grams.toDouble(), name: name));
    } on Object {
      // Shown in the sheet: a SnackBar would sit behind it.
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(l.logSaved)));
    if (route?.isCurrent ?? false) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final name = foodName(widget.food, language);
    final hidden = ref.watch(hideNumbersProvider);
    final fmt = RangeFormatter(
      l,
      Localizations.localeOf(context).toLanguageTag(),
      hidden: hidden,
    );
    final grams = _grams(hidden: hidden);
    final totals = grams == null
        ? null
        : foodMeal(widget.food, grams.toDouble(), name: name.name).totals;

    bool isSelected(FoodPortion p) =>
        p.unit == _unit && _field.text == (hidden ? '' : '${_whole(p.grams)}');

    String chip(FoodPortion p) {
      final label = _unitLabel(l, p.unit);
      final amount = fmt.number(_whole(p.grams));
      return amount == null ? label : l.foodUnitGrams(label, amount);
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name.name, style: theme.textTheme.titleLarge),
          if (name.language != language)
            Text(foodLanguageTag(l, name.language)),
          Text(
            sourceOfFood(widget.food.id).shortCitation ??
                l.foodSourceCalculated,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Text(l.foodAmount, style: theme.textTheme.titleSmall),
          Wrap(
            spacing: 8,
            children: [
              for (final p in widget.food.portions)
                if (p.grams <= _max)
                  ChoiceChip(
                    label: Text(chip(p)),
                    selected: isSelected(p),
                    onSelected: (_) => setState(() {
                      _unit = p.unit;
                      _field.text = hidden ? '' : '${_whole(p.grams)}';
                    }),
                  ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _field,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 4,
            decoration: InputDecoration(
              labelText: l.portionGramsHint,
              border: const OutlineInputBorder(),
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (grams == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Semantics(
                liveRegion: true,
                child: Text(l.foodGramsRange(_max)),
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Chip(label: Text(l.estimateLabel)),
          ),
          if (totals != null) ...[
            if (fmt.kcal(totals.kcal) case final kcal?)
              Text(kcal, style: theme.textTheme.titleLarge),
            for (final (label, value) in [
              (l.estimateProtein, totals.protein),
              (l.estimateCarbs, totals.carbs),
              (l.estimateFat, totals.fat),
            ])
              if (fmt.grams(value) case final text?)
                Wrap(spacing: 8, children: [Text(label), Text(text)]),
          ],
          const SizedBox(height: 12),
          const MedicalDisclaimer(),
          const SizedBox(height: 12),
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(liveRegion: true, child: Text(l.logSaveFailed)),
            ),
          FilledButton(
            onPressed: _busy || grams == null
                ? null
                : () => _save(grams, name.name),
            child: Text(l.logSave),
          ),
        ],
      ),
    );
  }
}
