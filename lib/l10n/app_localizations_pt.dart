// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'SnapCal';

  @override
  String get actionSettings => 'Configurações';

  @override
  String get actionClose => 'Fechar';

  @override
  String get actionRetry => 'Tentar de novo';

  @override
  String get homeGoPro => 'Seja Pro';

  @override
  String get homeTodayTitle => 'Hoje';

  @override
  String get homeNoMeals => 'Nenhuma refeição ainda';

  @override
  String get homeSnapMeal => 'Fotografe uma refeição';

  @override
  String homeScansLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Restam $count análises com IA grátis hoje',
      one: 'Resta 1 análise com IA grátis hoje',
    );
    return '$_temp0';
  }

  @override
  String get homeTakePhoto => 'Tirar uma foto';

  @override
  String get homeChooseFromGallery => 'Escolher da galeria';

  @override
  String get photoUploadNotice =>
      'Your photo is sent to our server and Google Gemini to estimate the meal. It isn\'t stored.';

  @override
  String get mealPreviewTitle => 'Sua refeição';

  @override
  String get mealPhotoSemantics => 'Foto da refeição';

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
  String get paywallSubtitle => 'Analise todas as refeições sem limite diário.';

  @override
  String get paywallBenefitUnlimited =>
      'Análises de refeições com IA ilimitadas todos os dias';

  @override
  String get paywallBenefitMacros =>
      'Uma estimativa de calorias para cada refeição que você fotografar';

  @override
  String get paywallPlanWeekly => 'Semanal';

  @override
  String get paywallPlanYearly => 'Anual';

  @override
  String get paywallPlanLifetime => 'Vitalício';

  @override
  String paywallWeeklyPrice(String price) {
    return '$price/semana';
  }

  @override
  String paywallYearlyPrice(String price) {
    return '$price/ano';
  }

  @override
  String paywallTrialDaysPrice(int days, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Teste grátis de $days dias, depois $price',
      one: 'Teste grátis de 1 dia, depois $price',
    );
    return '$_temp0';
  }

  @override
  String paywallTrialGenericPrice(String price) {
    return 'Teste grátis, depois $price';
  }

  @override
  String paywallLifetimePrice(String price) {
    return '$price pagamento único';
  }

  @override
  String get paywallContinue => 'Continuar';

  @override
  String get paywallRestore => 'Restaurar compras';

  @override
  String get paywallAutoRenewNote =>
      'As assinaturas renovam automaticamente, salvo cancelamento pelo menos 24 horas antes do fim do período atual no Google Play.';

  @override
  String get paywallUnavailable =>
      'As compras não estão disponíveis nesta versão.';

  @override
  String get paywallOffersLoadFailed =>
      'Não foi possível carregar os planos. Verifique sua conexão e tente de novo.';

  @override
  String get paywallPurchasePending => 'Compra pendente';

  @override
  String get paywallPurchaseFailed =>
      'Não foi possível concluir a compra. Tente de novo.';

  @override
  String get paywallAlreadyOwnedTitle => 'Já adquirido';

  @override
  String get paywallAlreadyOwnedBody =>
      'Sua conta do Google Play já possui este plano. Toque em Restaurar compras para ativar o SnapCal Pro.';

  @override
  String get paywallNoEntitlementTitle => 'Pagamento recebido';

  @override
  String get paywallNoEntitlementBody =>
      'Seu pagamento foi aprovado, mas o SnapCal Pro ainda não está ativo. Toque em Restaurar compras para verificar seu acesso ou aguarde um momento e confira em Configurações.';

  @override
  String get paywallUnconfirmedTitle => 'Compra não confirmada';

  @override
  String get paywallUnconfirmedBody =>
      'Não foi possível confirmar sua compra. Se você foi cobrado, toque em Restaurar compras; não é preciso comprar novamente.';

  @override
  String get paywallRestoreNothing => 'Nenhuma compra encontrada';

  @override
  String get paywallRestoreFailed =>
      'Não foi possível restaurar as compras. Verifique sua conexão e tente de novo.';

  @override
  String get paywallRestoreSuccess => 'SnapCal Pro restaurado';

  @override
  String get paywallPrivacyPolicy => 'Política de privacidade';

  @override
  String get paywallManageSubscription => 'Gerenciar assinatura';

  @override
  String get manageSubscriptionFallback =>
      'Para gerenciar ou cancelar sua assinatura, abra a Google Play Store → Pagamentos e assinaturas.';

  @override
  String get settingsTitle => 'Configurações';

  @override
  String get settingsPlanSection => 'Assinatura';

  @override
  String get settingsStatusFree => 'Plano gratuito';

  @override
  String get settingsStatusPro => 'SnapCal Pro ativo';

  @override
  String settingsPlanDetail(String plan) {
    return 'Plano: $plan';
  }

  @override
  String settingsRenewsOn(String date) {
    return 'Renova em $date';
  }

  @override
  String settingsExpiresOn(String date) {
    return 'Expira em $date';
  }

  @override
  String get settingsLifetimeAccess => 'Acesso vitalício';

  @override
  String get settingsUpgradeToPro => 'Assinar o SnapCal Pro';

  @override
  String get settingsAboutSection => 'Sobre';

  @override
  String get settingsVersion => 'Versão';

  @override
  String get settingsPaywallStatsTitle => 'Estatísticas da tela Pro';

  @override
  String get settingsPaywallStatsSubtitle =>
      'Informa ao RevenueCat quando a tela Pro é exibida e qual recurso a abriu. Sem fotos nem dados de arquivos. Desativar não apaga os dados já enviados.';

  @override
  String get privacyPolicyTitle => 'Política de privacidade';

  @override
  String get privacyPolicyLoadFailed =>
      'Não foi possível carregar a política de privacidade.';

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
