import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/features/estimate/domain/meal_estimate.dart';
import 'package:snapcal/features/estimate/domain/portion.dart';

/// The meal as the model gave it, the meal as the user has corrected it, and
/// which original item each edited item comes from (items can be removed).
class MealEditState {
  const MealEditState({
    required this.original,
    required this.edited,
    required this.origins,
  });

  final MealEstimate original;
  final MealEstimate edited;
  final List<int> origins;

  bool get isEdited {
    if (edited.items.length != original.items.length) return true;
    for (var i = 0; i < edited.items.length; i++) {
      final base = original.items[origins[i]];
      if (edited.items[i].name != base.name ||
          edited.items[i].portion != base.portion) {
        return true;
      }
    }
    return false;
  }
}

/// Holds the edits of one estimate. Totals are never stored here: read
/// `edited.totals`, the single authority for sums.
class MealEditController
    extends AutoDisposeFamilyNotifier<MealEditState, MealEstimate> {
  @override
  MealEditState build(MealEstimate arg) => MealEditState(
    original: arg,
    edited: arg,
    origins: List.generate(arg.items.length, (i) => i),
  );

  void setPortion(int index, PortionSize size) =>
      _setFactor(index, size.factor);

  /// A typed weight; ignored when it is not a positive number.
  void setGrams(int index, double grams) {
    if (!_has(index) || !grams.isFinite || grams <= 0) return;
    _setFactor(
      index,
      factorForGrams(state.original.items[state.origins[index]], grams),
    );
  }

  void rename(int index, String name) {
    if (!_has(index)) return;
    state = MealEditState(
      original: state.original,
      edited: renameItem(state.edited, index, name),
      origins: state.origins,
    );
  }

  void remove(int index) {
    if (!_has(index) || state.edited.items.length <= 1) return;
    state = MealEditState(
      original: state.original,
      edited: removeItem(state.edited, index),
      origins: [
        for (var i = 0; i < state.origins.length; i++)
          if (i != index) state.origins[i],
      ],
    );
  }

  void resetAll() => state = build(state.original);

  bool _has(int index) => index >= 0 && index < state.edited.items.length;

  void _setFactor(int index, double factor) {
    if (!_has(index)) return;
    final scaled = scaleItem(state.original.items[state.origins[index]], factor)
        // scaleItem works from the original item; keep the user's name.
        .copyWith(name: state.edited.items[index].name);
    state = MealEditState(
      original: state.original,
      edited: MealEstimate(
        items: [
          for (var i = 0; i < state.edited.items.length; i++)
            i == index ? scaled : state.edited.items[i],
        ],
        confidence: state.edited.confidence,
      ),
      origins: state.origins,
    );
  }
}

final mealEditControllerProvider = NotifierProvider.autoDispose
    .family<MealEditController, MealEditState, MealEstimate>(
      MealEditController.new,
    );
