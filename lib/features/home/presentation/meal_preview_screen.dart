import 'dart:io';

import 'package:flutter/material.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Placeholder until the AI estimate ticket: shows the picked meal photo and
/// says the estimate is coming. Nothing is uploaded yet.
class MealPreviewScreen extends StatelessWidget {
  const MealPreviewScreen({super.key, required this.photoPath});

  final String photoPath;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.mealPreviewTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(photoPath),
              fit: BoxFit.cover,
              semanticLabel: l.mealPhotoSemantics,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 200,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(l.mealComingSoonTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l.mealComingSoonBody, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
