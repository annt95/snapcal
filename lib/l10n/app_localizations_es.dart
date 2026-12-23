// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'SnapCal';

  @override
  String get actionSettings => 'Ajustes';

  @override
  String get actionClose => 'Cerrar';

  @override
  String get actionRetry => 'Reintentar';

  @override
  String get homeGoPro => 'Hazte Pro';

  @override
  String get homeTodayTitle => 'Hoy';

  @override
  String get homeNoMeals => 'Aún no hay comidas';

  @override
  String get homeSnapMeal => 'Fotografía una comida';

  @override
  String homeScansLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Te quedan $count escaneos con IA gratis hoy',
      one: 'Te queda 1 escaneo con IA gratis hoy',
    );
    return '$_temp0';
  }

  @override
  String get homeTakePhoto => 'Hacer una foto';

  @override
  String get homeChooseFromGallery => 'Elegir de la galería';

  @override
  String get photoUploadNotice =>
      'Your photo is sent to our server and Google Gemini to estimate the meal. It isn\'t stored.';

  @override
  String get mealPreviewTitle => 'Tu comida';

  @override
  String get mealPhotoSemantics => 'Foto de la comida';

  @override
  String get capturePreparing => 'Preparing photo…';

  @override
  String get captureUnreadable =>
      'This photo couldn\'t be read. Try another one.';

  @override
  String get captureCancel => 'Cancel';

  @override
  String get captureTooLarge =>
      'This photo is too large to scan. Try another one.';

  @override
  String get estimateLabel => 'Estimate';

  @override
  String kcalRange(String low, String high) {
    return '$low–$high kcal';
  }

  @override
  String gramsRange(String low, String high) {
    return '$low–$high g';
  }

  @override
  String get gramsZero => '0 g';

  @override
  String get estimateProtein => 'Protein';

  @override
  String get estimateCarbs => 'Carbs';

  @override
  String get estimateFat => 'Fat';

  @override
  String get estimateLoading => 'Estimating your meal…';

  @override
  String get estimateCancel => 'Cancel';

  @override
  String get estimateErrorNetwork =>
      'No connection. Check your internet and try again.';

  @override
  String get estimateErrorTimeout => 'This is taking too long. Try again.';

  @override
  String get estimateErrorNotFood =>
      'We couldn\'t recognise food in this photo. Try a clearer photo of your meal.';

  @override
  String get estimateErrorQuota => 'You\'ve used today\'s free scans.';

  @override
  String get estimateErrorServer =>
      'Something went wrong on our side. Try again in a moment.';

  @override
  String get estimateErrorUnavailable =>
      'Estimates aren\'t available in this build.';

  @override
  String get disclaimerShort => 'Estimates only. Not medical advice.';

  @override
  String get portionSmall => 'Small';

  @override
  String get portionRegular => 'Regular';

  @override
  String get portionLarge => 'Large';

  @override
  String get portionGrams => 'Set grams';

  @override
  String get portionGramsHint => 'Grams for this item';

  @override
  String get itemRename => 'Rename';

  @override
  String get itemRemove => 'Remove';

  @override
  String get estimateTotal => 'Total (estimate)';

  @override
  String get confidenceLow =>
      'Hard to tell from this photo, so the range is wide.';

  @override
  String get disclaimerLong =>
      'SnapCal shows estimates from a photo. They can be wrong. SnapCal is not medical advice and does not diagnose or treat any condition. Talk to a health professional for advice about your diet.';

  @override
  String get editReset => 'Undo changes';

  @override
  String get actionDone => 'Done';

  @override
  String get paywallTitle => 'SnapCal Pro';

  @override
  String get paywallSubtitle => 'Escanea todas tus comidas sin límite diario.';

  @override
  String get paywallBenefitUnlimited =>
      'Escaneos de comidas con IA ilimitados cada día';

  @override
  String get paywallBenefitMacros =>
      'Una estimación de calorías para cada comida que fotografíes';

  @override
  String get paywallPlanWeekly => 'Semanal';

  @override
  String get paywallPlanYearly => 'Anual';

  @override
  String get paywallPlanLifetime => 'De por vida';

  @override
  String paywallWeeklyPrice(String price) {
    return '$price/semana';
  }

  @override
  String paywallYearlyPrice(String price) {
    return '$price/año';
  }

  @override
  String paywallTrialDaysPrice(int days, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Prueba gratis de $days días y luego $price',
      one: 'Prueba gratis de 1 día y luego $price',
    );
    return '$_temp0';
  }

  @override
  String paywallTrialGenericPrice(String price) {
    return 'Prueba gratis y luego $price';
  }

  @override
  String paywallLifetimePrice(String price) {
    return '$price pago único';
  }

  @override
  String get paywallContinue => 'Continuar';

  @override
  String get paywallRestore => 'Restaurar compras';

  @override
  String get paywallAutoRenewNote =>
      'Las suscripciones se renuevan automáticamente salvo que se cancelen al menos 24 horas antes del final del periodo actual en Google Play.';

  @override
  String get paywallUnavailable =>
      'Las compras no están disponibles en esta versión.';

  @override
  String get paywallOffersLoadFailed =>
      'No se pudieron cargar los planes. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get paywallPurchasePending => 'Compra pendiente';

  @override
  String get paywallPurchaseFailed =>
      'No se pudo completar la compra. Inténtalo de nuevo.';

  @override
  String get paywallAlreadyOwnedTitle => 'Ya tienes este plan';

  @override
  String get paywallAlreadyOwnedBody =>
      'Tu cuenta de Google Play ya posee este plan. Toca Restaurar compras para activar SnapCal Pro.';

  @override
  String get paywallNoEntitlementTitle => 'Pago recibido';

  @override
  String get paywallNoEntitlementBody =>
      'Tu pago se realizó correctamente, pero SnapCal Pro aún no está activo. Toca Restaurar compras para comprobar tu acceso o espera un momento y revisa Ajustes.';

  @override
  String get paywallUnconfirmedTitle => 'Compra sin confirmar';

  @override
  String get paywallUnconfirmedBody =>
      'No pudimos confirmar tu compra. Si se realizó el cobro, toca Restaurar compras; no necesitas volver a comprar.';

  @override
  String get paywallRestoreNothing => 'No se encontraron compras';

  @override
  String get paywallRestoreFailed =>
      'No se pudieron restaurar las compras. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get paywallRestoreSuccess => 'SnapCal Pro restaurado';

  @override
  String get paywallPrivacyPolicy => 'Política de privacidad';

  @override
  String get paywallManageSubscription => 'Gestionar suscripción';

  @override
  String get manageSubscriptionFallback =>
      'Para gestionar o cancelar tu suscripción, abre Google Play Store → Pagos y suscripciones.';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsPlanSection => 'Suscripción';

  @override
  String get settingsStatusFree => 'Plan gratuito';

  @override
  String get settingsStatusPro => 'SnapCal Pro activo';

  @override
  String settingsPlanDetail(String plan) {
    return 'Plan: $plan';
  }

  @override
  String settingsRenewsOn(String date) {
    return 'Se renueva el $date';
  }

  @override
  String settingsExpiresOn(String date) {
    return 'Vence el $date';
  }

  @override
  String get settingsLifetimeAccess => 'Acceso de por vida';

  @override
  String get settingsUpgradeToPro => 'Mejorar a SnapCal Pro';

  @override
  String get settingsAboutSection => 'Acerca de';

  @override
  String get settingsVersion => 'Versión';

  @override
  String get settingsPaywallStatsTitle => 'Estadísticas de la pantalla Pro';

  @override
  String get settingsPaywallStatsSubtitle =>
      'Indica a RevenueCat cuándo se muestra la pantalla Pro y qué función la abrió. Sin fotos ni datos de archivos. Desactivarlo no borra los datos ya enviados.';

  @override
  String get privacyPolicyTitle => 'Política de privacidad';

  @override
  String get privacyPolicyLoadFailed =>
      'No se pudo cargar la política de privacidad.';

  @override
  String get logSave => 'Save to log';

  @override
  String get logSaved => 'Saved to your log';

  @override
  String get logSaveChanges => 'Save changes';

  @override
  String get logDelete => 'Delete';

  @override
  String get logDeleteConfirmTitle => 'Delete this meal?';

  @override
  String get logDeleteConfirmBody => 'This removes it from your log.';

  @override
  String logMoreItems(int count) {
    return '+$count more';
  }

  @override
  String get logSaveFailed => 'Couldn\'t save. Try again.';

  @override
  String get logLoadFailed => 'Couldn\'t load your log.';

  @override
  String get logEntryGone => 'That meal is no longer in your log.';

  @override
  String get summaryTodayTitle => 'Today (estimate)';

  @override
  String summaryMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meals',
      one: '1 meal',
      zero: 'No meals yet',
    );
    return '$_temp0';
  }

  @override
  String summaryTarget(String kcal) {
    return 'Your target: $kcal kcal';
  }

  @override
  String get settingsLogSection => 'Your log';

  @override
  String get settingsHideNumbersTitle => 'Hide calorie numbers';

  @override
  String get settingsHideNumbersSubtitle =>
      'Show your meals without calories or macros.';

  @override
  String get settingsSaveFailed => 'Could not save the setting. Try again.';

  @override
  String get onboardingAgeTitle => 'Are you 18 or older?';

  @override
  String get onboardingAgeBody => 'SnapCal is made for adults.';

  @override
  String get onboardingYes => 'Yes, I\'m 18 or older';

  @override
  String get onboardingNo => 'No';

  @override
  String get blockedTitle => 'SnapCal is for adults';

  @override
  String get blockedBody =>
      'Thanks for your interest. SnapCal is only for people aged 18 and over.';

  @override
  String get onboardingDisclaimerTitle => 'Before you start';

  @override
  String get onboardingUnderstand => 'I understand';

  @override
  String get onboardingTargetTitle => 'Daily target (optional)';

  @override
  String get onboardingTargetBody =>
      'You can set a daily calorie target, or skip this. You can change it any time in Settings.';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get targetCustomHint => 'Your own number (kcal)';

  @override
  String get targetSave => 'Save target';

  @override
  String get targetInvalid => 'Enter a whole number.';

  @override
  String targetOutOfRange(int min, int max) {
    final intl.NumberFormat minNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String minString = minNumberFormat.format(min);
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Enter a number between $minString and $maxString.';
  }

  @override
  String get targetLowCautionTitle => 'This target is very low';

  @override
  String targetLowCautionBody(int min) {
    final intl.NumberFormat minNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String minString = minNumberFormat.format(min);

    return 'Targets under $minString kcal a day are below what is generally recommended for adults. Please talk to a health professional before using a target this low. Do you still want to use it?';
  }

  @override
  String get targetUseAnyway => 'Use this target';

  @override
  String get targetChange => 'Change it';

  @override
  String get targetRemove => 'Remove target';

  @override
  String get settingsTarget => 'Daily target';

  @override
  String get settingsTargetNone => 'Not set';

  @override
  String get settingsDisclaimer => 'Not medical advice';

  @override
  String get settingsHelpResources => 'Help and support resources';

  @override
  String get settingsHelpResourcesSubtitle =>
      'If food or eating feels hard, support is available.';

  @override
  String get settingsHelpOpenFailed => 'Couldn\'t open the link.';

  @override
  String get closeLabel => 'Close';
}
