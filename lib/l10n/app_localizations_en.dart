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
  String mealPhotoSize(String size, int width, int height) {
    return '$size, $width×$height';
  }

  @override
  String get mealComingSoonTitle => 'Coming soon: AI estimate';

  @override
  String get mealComingSoonBody =>
      'SnapCal will soon estimate the calories in this meal from your photo.';

  @override
  String get paywallTitle => 'SnapCal Pro';

  @override
  String get paywallSubtitle => 'Scan every meal with no daily limit.';

  @override
  String get paywallBenefitUnlimited => 'Unlimited AI meal scans every day';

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
}
