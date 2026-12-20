import 'package:snapcal/features/estimate/domain/estimate_failure.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The one mapping from a failure to the message the user reads.
String estimateErrorText(AppLocalizations l, EstimateFailureKind kind) =>
    switch (kind) {
      EstimateFailureKind.network => l.estimateErrorNetwork,
      EstimateFailureKind.timeout => l.estimateErrorTimeout,
      EstimateFailureKind.notFood => l.estimateErrorNotFood,
      EstimateFailureKind.quota => l.estimateErrorQuota,
      EstimateFailureKind.server => l.estimateErrorServer,
      EstimateFailureKind.unavailable => l.estimateErrorUnavailable,
    };
