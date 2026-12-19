import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// Loads the bundled offline privacy policy markdown (OQ-N8 / FR-PAY-01).
final privacyPolicyProvider = FutureProvider<String>(
  (ref) => rootBundle.loadString('assets/legal/privacy_policy.md'),
);

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final content = ref.watch(privacyPolicyProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.privacyPolicyTitle)),
      body: content.when(
        data: (text) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SelectableText(
            text,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l.privacyPolicyLoadFailed),
          ),
        ),
      ),
    );
  }
}
