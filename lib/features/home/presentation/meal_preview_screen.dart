import 'package:flutter/material.dart';
import 'package:snapcal/core/bytes_format.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Placeholder until the AI estimate ticket: shows the prepared meal photo and
/// says the estimate is coming. Nothing is uploaded yet.
class MealPreviewScreen extends StatelessWidget {
  const MealPreviewScreen({super.key, required this.photo});

  final PreparedPhoto photo;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Scaffold(
      appBar: AppBar(title: Text(l.mealPreviewTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              photo.jpeg,
              fit: BoxFit.cover,
              semanticLabel: l.mealPhotoSemantics,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 200,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l.mealPhotoSize(
              formatBytes(photo.jpeg.length, locale),
              photo.width,
              photo.height,
            ),
            style: theme.textTheme.bodySmall,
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
