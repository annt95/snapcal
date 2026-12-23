import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/core/widgets/medical_disclaimer.dart';
import 'package:snapcal/features/onboarding/presentation/target_dialog.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// First run: (1) 18+ gate, (2) the "not medical advice" disclaimer and the
/// photo notice, (3) an optional daily target. Finishing or skipping step 3
/// marks onboarding done; the router then leaves this screen.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  // Someone who already said "18+" before quitting resumes at the disclaimer.
  late int _step = ref.read(onboardingProvider).ageGate == AgeGate.adult
      ? 1
      : 0;

  void _next() => setState(() => _step++);

  Widget _page(AppLocalizations l, ThemeData theme) {
    const gap = SizedBox(height: 16);
    final button = const ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(0, 48)),
    );
    switch (_step) {
      case 0:
        return Column(
          key: const ValueKey('age'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.onboardingAgeTitle, style: theme.textTheme.headlineSmall),
            gap,
            Text(l.onboardingAgeBody, style: theme.textTheme.bodyLarge),
            gap,
            FilledButton(
              style: button,
              onPressed: () async {
                final notifier = ref.read(onboardingProvider.notifier);
                _next();
                await notifier.answerAge(adult: true);
              },
              child: Text(l.onboardingYes),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: button,
              // The router moves to the blocked screen on this answer.
              onPressed: () =>
                  ref.read(onboardingProvider.notifier).answerAge(adult: false),
              child: Text(l.onboardingNo),
            ),
          ],
        );
      case 1:
        return Column(
          key: const ValueKey('disclaimer'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.onboardingDisclaimerTitle,
              style: theme.textTheme.headlineSmall,
            ),
            gap,
            const MedicalDisclaimer(long: true),
            gap,
            Text(l.photoUploadNotice, style: theme.textTheme.bodyMedium),
            gap,
            FilledButton(
              style: button,
              onPressed: _next,
              child: Text(l.onboardingUnderstand),
            ),
          ],
        );
      default:
        return Column(
          key: const ValueKey('target'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.onboardingTargetTitle, style: theme.textTheme.headlineSmall),
            gap,
            Text(l.onboardingTargetBody, style: theme.textTheme.bodyLarge),
            gap,
            TargetEditor(
              onChosen: (target) => ref
                  .read(onboardingProvider.notifier)
                  .complete(target: target),
            ),
            const SizedBox(height: 8),
            TextButton(
              style: button,
              onPressed: () => ref.read(onboardingProvider.notifier).complete(),
              child: Text(l.onboardingSkip),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _page(l, theme),
        ),
      ),
    );
  }
}
