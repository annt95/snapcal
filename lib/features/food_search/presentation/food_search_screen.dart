import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:snapcal/features/food_search/domain/food_row.dart';
import 'package:snapcal/features/food_search/domain/food_search.dart';
import 'package:snapcal/features/food_search/presentation/food_portion_sheet.dart';
import 'package:snapcal/features/food_search/presentation/food_search_providers.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Long enough to skip the keystrokes in the middle of a word.
const Duration kSearchDebounce = Duration(milliseconds: 150);

/// Longer than any food name, short enough that a pasted page is not searched.
const int kMaxQueryLength = 100;

/// Search the bundled food tables, offline. Result rows carry no calories: the
/// screen is for finding a food, not for ranking foods by them.
class FoodSearchScreen extends ConsumerStatefulWidget {
  const FoodSearchScreen({super.key});

  @override
  ConsumerState<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends ConsumerState<FoodSearchScreen> {
  final _field = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _debounce?.cancel();
    _debounce = Timer(kSearchDebounce, () => setState(() => _query = text));
  }

  Future<void> _open(FoodRow food) async {
    final saved = await showFoodPortionSheet(context, food);
    if (saved && mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final table = ref.watch(foodTableProvider);
    // Replaces this screen, so saving there returns to Home.
    final addManually = Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton.icon(
        onPressed: () => context.pushReplacement('/manual'),
        icon: const Icon(Icons.edit_note),
        label: Text(l.manualAdd),
      ),
    );

    final Widget body;
    if (table.hasError) {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [Text(l.foodSearchLoadError), addManually],
      );
    } else if (table.valueOrNull case final foods?) {
      final result = searchFoods(foods, _query, language);
      final searched = isSearchable(_query) && result.foods.isEmpty;
      final header = <Widget>[
        TextField(
          controller: _field,
          autofocus: true,
          textInputAction: TextInputAction.search,
          inputFormatters: [LengthLimitingTextInputFormatter(kMaxQueryLength)],
          decoration: InputDecoration(
            hintText: l.foodSearchHint,
            prefixIcon: const Icon(Icons.search),
            border: const OutlineInputBorder(),
          ),
          onChanged: _changed,
        ),
        if (language != 'en')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l.foodSearchLanguageNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (searched)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(l.foodSearchNoResult),
          ),
      ];
      final footer = <Widget>[
        if (result.more)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l.foodSearchMore),
          ),
        addManually,
      ];
      body = ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: header.length + result.foods.length + footer.length,
        itemBuilder: (context, index) {
          if (index < header.length) return header[index];
          var i = index - header.length;
          if (i >= result.foods.length) return footer[i - result.foods.length];
          final food = result.foods[i];
          final name = foodName(food, language);
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(name.name),
            subtitle: name.language == language
                ? null
                : Text(foodLanguageTag(l, name.language)),
            onTap: () => _open(food),
          );
        },
      );
    } else {
      body = const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.foodSearchTitle)),
      body: body,
    );
  }
}
