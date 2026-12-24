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
        data: (text) => SelectionArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in text.split('\n'))
                  if (line.trim().isNotEmpty) _PolicyLine(line.trim()),
              ],
            ),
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

/// One line of the policy. Only the Markdown the file uses: `#` and `##`
/// headings, `- ` bullets and lines that are bold as a whole.
class _PolicyLine extends StatelessWidget {
  const _PolicyLine(this.line);

  final String line;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final heading = RegExp(r'^(#+) (.+)$').firstMatch(line);
    if (heading != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: Semantics(
          header: true,
          child: Text(
            heading[2]!,
            style: heading[1] == '#' ? theme.titleLarge : theme.titleMedium,
          ),
        ),
      );
    }
    final bold = RegExp(r'^\*\*(.+)\*\*$').firstMatch(line);
    final bullet = line.startsWith('- ');
    final text = Text(
      bold?[1] ?? (bullet ? line.substring(2) : line),
      style: bold == null
          ? theme.bodyMedium
          : theme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: bullet
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 7, right: 10),
                  child: Icon(Icons.circle, size: 6),
                ),
                Expanded(child: text),
              ],
            )
          : text,
    );
  }
}
