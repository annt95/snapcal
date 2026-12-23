import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/features/estimate/presentation/estimate_controller.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The one mapping from a failure to the message the user reads.
String estimateErrorText(
  AppLocalizations l,
  EstimateFailureKind kind, {
  QuotaReason? quota,
}) => switch (kind) {
  EstimateFailureKind.network => l.estimateErrorNetwork,
  EstimateFailureKind.timeout => l.estimateErrorTimeout,
  EstimateFailureKind.notFood => l.estimateErrorNotFood,
  EstimateFailureKind.quota => switch (quota) {
    QuotaReason.proFairUse => l.estimateProFairUse(
      kProScansPerDay,
      kProScansPerMonth,
    ),
    QuotaReason.freeRefused => l.estimateErrorQuotaServer,
    QuotaReason.freeDayUsed || null => l.estimateErrorQuota,
  },
  EstimateFailureKind.integrity => l.estimateErrorVerify,
  EstimateFailureKind.server => l.estimateErrorServer,
  EstimateFailureKind.unavailable => l.estimateErrorUnavailable,
};
