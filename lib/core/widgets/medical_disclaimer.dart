import 'package:flutter/material.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The one "not medical advice" text. Every screen that shows an estimate, and
/// onboarding and Settings, use this instead of their own copy.
class MedicalDisclaimer extends StatelessWidget {
  const MedicalDisclaimer({super.key, this.long = false});

  /// The full paragraph instead of the one-line version.
  final bool long;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Text(
      long ? l.disclaimerLong : l.disclaimerShort,
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}
