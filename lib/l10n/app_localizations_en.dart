// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'SnapCal';

  @override
  String get actionSettings => 'Settings';

  @override
  String get actionClose => 'Close';

  @override
  String get actionRetry => 'Retry';

  @override
  String get homeGoPro => 'Go Pro';

  @override
  String get homeTodayTitle => 'Today';

  @override
  String get homeNoMeals => 'No meals yet';

  @override
  String get homeSnapMeal => 'Snap a meal';

  @override
  String homeScansLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count free AI scans left today',
      one: '1 free AI scan left today',
    );
    return '$_temp0';
  }

  @override
  String get homeTakePhoto => 'Take a photo';

  @override
  String get homeChooseFromGallery => 'Choose from gallery';

  @override
  String get photoUploadNotice =>
      'Your photo is sent to our server and Google Gemini to estimate the meal. We don\'t store it. Google may keep it for up to 55 days to check for misuse.';

  @override
  String get mealPreviewTitle => 'Your meal';

  @override
  String get mealPhotoSemantics => 'Meal photo';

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
  String get estimateErrorQuotaServer =>
      'Free scans aren\'t available right now. Try again later. Manual entry and favourites still work.';

  @override
  String estimateProFairUse(int perDay, int perMonth) {
    return 'You\'ve reached the Pro fair use limit for now (up to $perDay scans a day and $perMonth a month). Please scan again later. Manual entry and favourites still work.';
  }

  @override
  String get estimateErrorVerify =>
      'This install couldn\'t be verified, so photo scans aren\'t available. Installing or updating SnapCal from Google Play may help. Manual entry and favourites still work.';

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
      'SnapCal shows estimates from a photo or a food table. They can be wrong. SnapCal is not medical advice and does not diagnose or treat any condition. Talk to a health professional for advice about your diet.';

  @override
  String get editReset => 'Undo changes';

  @override
  String get actionDone => 'Done';

  @override
  String get paywallTitle => 'SnapCal Pro';

  @override
  String get paywallSubtitle => 'Scan more of your meals each day.';

  @override
  String paywallBenefitMoreScans(int perDay, int perMonth) {
    return 'More AI meal scans: fair use of up to $perDay a day and $perMonth a month';
  }

  @override
  String get paywallBenefitMacros =>
      'A calorie estimate for every meal you snap';

  @override
  String get paywallPlanWeekly => 'Weekly';

  @override
  String get paywallPlanYearly => 'Yearly';

  @override
  String get paywallPlanLifetime => 'Lifetime';

  @override
  String paywallWeeklyPrice(String price) {
    return '$price/week';
  }

  @override
  String paywallYearlyPrice(String price) {
    return '$price/year';
  }

  @override
  String paywallTrialDaysPrice(int days, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days-day free trial, then $price',
      one: '1-day free trial, then $price',
    );
    return '$_temp0';
  }

  @override
  String paywallTrialGenericPrice(String price) {
    return 'Free trial, then $price';
  }

  @override
  String paywallLifetimePrice(String price) {
    return '$price one-time';
  }

  @override
  String get paywallContinue => 'Continue';

  @override
  String get paywallRestore => 'Restore purchases';

  @override
  String get paywallAutoRenewNote =>
      'Subscriptions renew automatically unless cancelled at least 24 hours before the end of the current period in Google Play.';

  @override
  String get paywallUnavailable => 'Purchases aren\'t available in this build.';

  @override
  String get paywallOffersLoadFailed =>
      'Couldn\'t load the plans. Check your connection and try again.';

  @override
  String get paywallPurchasePending => 'Purchase pending';

  @override
  String get paywallPurchaseFailed =>
      'Couldn\'t complete the purchase. Try again.';

  @override
  String get paywallAlreadyOwnedTitle => 'Already owned';

  @override
  String get paywallAlreadyOwnedBody =>
      'Your Google Play account already owns this plan. Tap Restore purchases to activate SnapCal Pro.';

  @override
  String get paywallNoEntitlementTitle => 'Purchase received';

  @override
  String get paywallNoEntitlementBody =>
      'Your payment went through, but SnapCal Pro isn\'t active yet. Tap Restore purchases to check your access, or wait a moment and check Settings.';

  @override
  String get paywallUnconfirmedTitle => 'Purchase not confirmed';

  @override
  String get paywallUnconfirmedBody =>
      'We couldn\'t confirm your purchase. If you were charged, tap Restore purchases; you don\'t need to buy again.';

  @override
  String get paywallRestoreNothing => 'No purchases found';

  @override
  String get paywallRestoreFailed =>
      'Couldn\'t restore purchases. Check your connection and try again.';

  @override
  String get paywallRestoreSuccess => 'SnapCal Pro restored';

  @override
  String get paywallPrivacyPolicy => 'Privacy policy';

  @override
  String get paywallManageSubscription => 'Manage subscription';

  @override
  String get manageSubscriptionFallback =>
      'To manage or cancel your subscription, open Google Play Store → Payments & subscriptions.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsPlanSection => 'Subscription';

  @override
  String get settingsStatusFree => 'Free plan';

  @override
  String get settingsStatusPro => 'SnapCal Pro active';

  @override
  String settingsPlanDetail(String plan) {
    return 'Plan: $plan';
  }

  @override
  String settingsRenewsOn(String date) {
    return 'Renews on $date';
  }

  @override
  String settingsExpiresOn(String date) {
    return 'Expires on $date';
  }

  @override
  String get settingsLifetimeAccess => 'Lifetime access';

  @override
  String get settingsUpgradeToPro => 'Upgrade to SnapCal Pro';

  @override
  String get settingsAboutSection => 'About';

  @override
  String get settingsVersion => 'Version';

  @override
  String get settingsPaywallStatsTitle => 'Pro screen statistics';

  @override
  String get settingsPaywallStatsSubtitle =>
      'Tells RevenueCat when the Pro screen is shown and which feature opened it. No photos or file info. Turning this off does not delete data already sent.';

  @override
  String get privacyPolicyTitle => 'Privacy policy';

  @override
  String get privacyPolicyLoadFailed => 'Couldn\'t load the privacy policy.';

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
  String summaryMacrosPartial(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Macros from $count of $total meals',
      one: 'Macros from $count of 1 meal',
    );
    return '$_temp0';
  }

  @override
  String get summaryMacrosPartialHidden => 'Macros from some meals';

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

  @override
  String get historyTitle => 'History';

  @override
  String get historyPrevWeek => 'Earlier week';

  @override
  String get historyNextWeek => 'Later week';

  @override
  String get historyChartTitle => 'Estimates by day';

  @override
  String get historyChartNote =>
      'Each bar marks the middle of that day\'s estimated range. The thin line shows the whole range.';

  @override
  String historyBarShown(String day, String range) {
    return '$day: $range, estimate';
  }

  @override
  String historyBarMeals(String day) {
    return '$day: meals logged';
  }

  @override
  String historyBarNone(String day) {
    return '$day: no meals';
  }

  @override
  String get favouritesTitle => 'Favourites';

  @override
  String get favouriteSave => 'Save as favourite';

  @override
  String get favouriteSaved => 'Saved to favourites';

  @override
  String get favouriteAddAgain => 'Add again';

  @override
  String get favouritesEmpty =>
      'No favourites yet. Save a meal as a favourite from its screen.';

  @override
  String get favouriteRemoveConfirmTitle => 'Remove this favourite?';

  @override
  String get favouriteRemoveConfirmBody =>
      'Meals already in your log stay there.';

  @override
  String favouritesFull(int max) {
    return 'You can keep up to $max favourites. Remove one to add another.';
  }

  @override
  String get favouritesLoadFailed => 'Couldn\'t load your favourites.';

  @override
  String get favouritesNewerVersion =>
      'Your favourites were saved with a newer version of SnapCal. Update the app to see them.';

  @override
  String get manualAdd => 'Add manually';

  @override
  String get manualTitle => 'Add a meal';

  @override
  String get manualLabel => 'Your entry';

  @override
  String get manualName => 'Meal or item name';

  @override
  String get manualCalories => 'Calories (kcal)';

  @override
  String get manualProtein => 'Protein (g, optional)';

  @override
  String get manualCarbs => 'Carbs (g, optional)';

  @override
  String get manualFat => 'Fat (g, optional)';

  @override
  String get manualValue => 'Value or low end';

  @override
  String get manualHigh => 'High end (optional)';

  @override
  String get manualHint =>
      'Type one number, or a low and a high one. It is saved as a range.';

  @override
  String get manualNameRequired => 'Enter a name.';

  @override
  String get manualCaloriesRequired => 'Enter the calories.';

  @override
  String get manualNotNumber =>
      'Use digits, with at most two decimals and no thousands separators.';

  @override
  String manualOutOfRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Enter a number from 0 to $maxString.';
  }

  @override
  String get foodSearchTitle => 'Search foods';

  @override
  String get foodSearchHint => 'Food name';

  @override
  String get foodSearchNoResult =>
      'No food found. Try another name, or add it yourself.';

  @override
  String get foodSearchMore => 'Type more to narrow the list.';

  @override
  String get foodSearchLoadError => 'Couldn\'t load the food list.';

  @override
  String get foodSearchLanguageNote =>
      'Most foods are listed in English. Common foods also have a name in your language.';

  @override
  String get foodNameEnglish => 'English';

  @override
  String get foodNamePortuguese => 'Portuguese';

  @override
  String get foodAmount => 'Amount';

  @override
  String foodGramsRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Enter a number from 1 to $maxString.';
  }

  @override
  String foodUnitGrams(String unit, String grams) {
    return '$unit ($grams g)';
  }

  @override
  String get foodUnitTypical => 'Typical amount';

  @override
  String get foodUnitCup => '1 cup';

  @override
  String get foodUnitTbsp => '1 tablespoon';

  @override
  String get foodUnitTsp => '1 teaspoon';

  @override
  String get foodUnitFloz => '1 fl oz';

  @override
  String get foodUnitSmall => '1 small';

  @override
  String get foodUnitMedium => '1 medium';

  @override
  String get foodUnitLarge => '1 large';

  @override
  String get foodUnitPiece => '1 piece';

  @override
  String get foodUnitSlice => '1 slice';

  @override
  String get foodSourceCalculated => 'Calculated from a typical recipe';

  @override
  String get foodSourcesTitle => 'Food data sources';

  @override
  String get foodSourcesNote =>
      'SnapCal shortened the food names, translated some of them and rounded the values into ranges. These institutions do not endorse the app.';

  @override
  String get exportLogTitle => 'Export your log (CSV)';

  @override
  String get exportLogSubtitle =>
      'Save your meals and their estimated ranges as a file. You choose where it goes.';

  @override
  String get exportLogSubtitleHidden =>
      'Save your meals as a file, without calories or macros. You choose where it goes.';

  @override
  String get exportLogEmpty => 'There are no meals to export yet.';

  @override
  String get exportLogDone => 'Your log was saved as a file.';

  @override
  String get exportLogIncomplete =>
      'Your log was saved as a file, but some meals couldn\'t be read and are missing from it.';

  @override
  String get exportLogNotSaved =>
      'The file couldn\'t be saved, or is incomplete. Try again.';

  @override
  String get csvDate => 'Date';

  @override
  String get csvTimeUtc => 'Time eaten (UTC)';

  @override
  String get csvMealId => 'Meal ID';

  @override
  String get csvConfidence => 'Confidence';

  @override
  String get csvEstimatedFrom => 'Estimated from';

  @override
  String get csvFood => 'Food';

  @override
  String get csvPortion =>
      'Portion (1 = as estimated, amounts already include it)';

  @override
  String get csvWeight => 'Weight';

  @override
  String get csvCalories => 'Calories';

  @override
  String csvLowEstimate(String name, String unit) {
    return '$name: low estimate ($unit)';
  }

  @override
  String csvHighEstimate(String name, String unit) {
    return '$name: high estimate ($unit)';
  }
}
