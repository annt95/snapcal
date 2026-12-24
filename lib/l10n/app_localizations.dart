import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_id.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('id'),
    Locale('pt'),
    Locale('vi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'SnapCal'**
  String get appTitle;

  /// No description provided for @actionSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get actionSettings;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @homeGoPro.
  ///
  /// In en, this message translates to:
  /// **'Go Pro'**
  String get homeGoPro;

  /// No description provided for @homeTodayTitle.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get homeTodayTitle;

  /// No description provided for @homeNoMeals.
  ///
  /// In en, this message translates to:
  /// **'No meals yet'**
  String get homeNoMeals;

  /// No description provided for @homeSnapMeal.
  ///
  /// In en, this message translates to:
  /// **'Snap a meal'**
  String get homeSnapMeal;

  /// No description provided for @homeScansLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 free AI scan left today} other{{count} free AI scans left today}}'**
  String homeScansLeft(int count);

  /// No description provided for @homeTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get homeTakePhoto;

  /// No description provided for @homeChooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get homeChooseFromGallery;

  /// Shown under the camera / gallery choice: the photo leaves the phone to be estimated.
  ///
  /// In en, this message translates to:
  /// **'Your photo is sent to our server and Google Gemini to estimate the meal. We don\'t store it. Google may keep it for up to 55 days to check for misuse.'**
  String get photoUploadNotice;

  /// No description provided for @mealPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Your meal'**
  String get mealPreviewTitle;

  /// No description provided for @mealPhotoSemantics.
  ///
  /// In en, this message translates to:
  /// **'Meal photo'**
  String get mealPhotoSemantics;

  /// No description provided for @capturePreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing photo…'**
  String get capturePreparing;

  /// No description provided for @captureUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This photo couldn\'t be read. Try another one.'**
  String get captureUnreadable;

  /// No description provided for @captureCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get captureCancel;

  /// No description provided for @captureTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This photo is too large to scan. Try another one.'**
  String get captureTooLarge;

  /// No description provided for @estimateLabel.
  ///
  /// In en, this message translates to:
  /// **'Estimate'**
  String get estimateLabel;

  /// No description provided for @kcalRange.
  ///
  /// In en, this message translates to:
  /// **'{low}–{high} kcal'**
  String kcalRange(String low, String high);

  /// No description provided for @gramsRange.
  ///
  /// In en, this message translates to:
  /// **'{low}–{high} g'**
  String gramsRange(String low, String high);

  /// No description provided for @gramsZero.
  ///
  /// In en, this message translates to:
  /// **'0 g'**
  String get gramsZero;

  /// No description provided for @estimateProtein.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get estimateProtein;

  /// No description provided for @estimateCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get estimateCarbs;

  /// No description provided for @estimateFat.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get estimateFat;

  /// No description provided for @estimateLoading.
  ///
  /// In en, this message translates to:
  /// **'Estimating your meal…'**
  String get estimateLoading;

  /// No description provided for @estimateCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get estimateCancel;

  /// No description provided for @estimateErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet and try again.'**
  String get estimateErrorNetwork;

  /// No description provided for @estimateErrorTimeout.
  ///
  /// In en, this message translates to:
  /// **'This is taking too long. Try again.'**
  String get estimateErrorTimeout;

  /// No description provided for @estimateErrorNotFood.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t recognise food in this photo. Try a clearer photo of your meal.'**
  String get estimateErrorNotFood;

  /// No description provided for @estimateErrorQuota.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used today\'s free scans.'**
  String get estimateErrorQuota;

  /// No description provided for @estimateErrorQuotaServer.
  ///
  /// In en, this message translates to:
  /// **'Free scans aren\'t available right now. Try again later. Manual entry and favourites still work.'**
  String get estimateErrorQuotaServer;

  /// No description provided for @estimateProFairUse.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached the Pro fair use limit for now (up to {perDay} scans a day and {perMonth} a month). Please scan again later. Manual entry and favourites still work.'**
  String estimateProFairUse(int perDay, int perMonth);

  /// No description provided for @estimateErrorVerify.
  ///
  /// In en, this message translates to:
  /// **'This install couldn\'t be verified, so photo scans aren\'t available. Installing or updating SnapCal from Google Play may help. Manual entry and favourites still work.'**
  String get estimateErrorVerify;

  /// No description provided for @estimateErrorServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Try again in a moment.'**
  String get estimateErrorServer;

  /// No description provided for @estimateErrorUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Estimates aren\'t available in this build.'**
  String get estimateErrorUnavailable;

  /// No description provided for @disclaimerShort.
  ///
  /// In en, this message translates to:
  /// **'Estimates only. Not medical advice.'**
  String get disclaimerShort;

  /// No description provided for @portionSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get portionSmall;

  /// No description provided for @portionRegular.
  ///
  /// In en, this message translates to:
  /// **'Regular'**
  String get portionRegular;

  /// No description provided for @portionLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get portionLarge;

  /// No description provided for @portionGrams.
  ///
  /// In en, this message translates to:
  /// **'Set grams'**
  String get portionGrams;

  /// No description provided for @portionGramsHint.
  ///
  /// In en, this message translates to:
  /// **'Grams for this item'**
  String get portionGramsHint;

  /// No description provided for @itemRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get itemRename;

  /// No description provided for @itemRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get itemRemove;

  /// No description provided for @estimateTotal.
  ///
  /// In en, this message translates to:
  /// **'Total (estimate)'**
  String get estimateTotal;

  /// No description provided for @confidenceLow.
  ///
  /// In en, this message translates to:
  /// **'Hard to tell from this photo, so the range is wide.'**
  String get confidenceLow;

  /// No description provided for @disclaimerLong.
  ///
  /// In en, this message translates to:
  /// **'SnapCal shows estimates from a photo or a food table. They can be wrong. SnapCal is not medical advice and does not diagnose or treat any condition. Talk to a health professional for advice about your diet.'**
  String get disclaimerLong;

  /// No description provided for @editReset.
  ///
  /// In en, this message translates to:
  /// **'Undo changes'**
  String get editReset;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @paywallTitle.
  ///
  /// In en, this message translates to:
  /// **'SnapCal Pro'**
  String get paywallTitle;

  /// No description provided for @paywallSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scan more of your meals each day.'**
  String get paywallSubtitle;

  /// No description provided for @paywallBenefitMoreScans.
  ///
  /// In en, this message translates to:
  /// **'More AI meal scans: fair use of up to {perDay} a day and {perMonth} a month'**
  String paywallBenefitMoreScans(int perDay, int perMonth);

  /// No description provided for @paywallBenefitMacros.
  ///
  /// In en, this message translates to:
  /// **'A calorie estimate for every meal you snap'**
  String get paywallBenefitMacros;

  /// No description provided for @paywallPlanWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get paywallPlanWeekly;

  /// No description provided for @paywallPlanYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get paywallPlanYearly;

  /// No description provided for @paywallPlanLifetime.
  ///
  /// In en, this message translates to:
  /// **'Lifetime'**
  String get paywallPlanLifetime;

  /// No description provided for @paywallWeeklyPrice.
  ///
  /// In en, this message translates to:
  /// **'{price}/week'**
  String paywallWeeklyPrice(String price);

  /// No description provided for @paywallYearlyPrice.
  ///
  /// In en, this message translates to:
  /// **'{price}/year'**
  String paywallYearlyPrice(String price);

  /// No description provided for @paywallTrialDaysPrice.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1-day free trial, then {price}} other{{days}-day free trial, then {price}}}'**
  String paywallTrialDaysPrice(int days, String price);

  /// No description provided for @paywallTrialGenericPrice.
  ///
  /// In en, this message translates to:
  /// **'Free trial, then {price}'**
  String paywallTrialGenericPrice(String price);

  /// No description provided for @paywallLifetimePrice.
  ///
  /// In en, this message translates to:
  /// **'{price} one-time'**
  String paywallLifetimePrice(String price);

  /// No description provided for @paywallContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get paywallContinue;

  /// No description provided for @paywallRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get paywallRestore;

  /// No description provided for @paywallAutoRenewNote.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions renew automatically unless cancelled at least 24 hours before the end of the current period in Google Play.'**
  String get paywallAutoRenewNote;

  /// No description provided for @paywallUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Purchases aren\'t available in this build.'**
  String get paywallUnavailable;

  /// No description provided for @paywallOffersLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the plans. Check your connection and try again.'**
  String get paywallOffersLoadFailed;

  /// No description provided for @paywallPurchasePending.
  ///
  /// In en, this message translates to:
  /// **'Purchase pending'**
  String get paywallPurchasePending;

  /// No description provided for @paywallPurchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t complete the purchase. Try again.'**
  String get paywallPurchaseFailed;

  /// No description provided for @paywallAlreadyOwnedTitle.
  ///
  /// In en, this message translates to:
  /// **'Already owned'**
  String get paywallAlreadyOwnedTitle;

  /// No description provided for @paywallAlreadyOwnedBody.
  ///
  /// In en, this message translates to:
  /// **'Your Google Play account already owns this plan. Tap Restore purchases to activate SnapCal Pro.'**
  String get paywallAlreadyOwnedBody;

  /// No description provided for @paywallNoEntitlementTitle.
  ///
  /// In en, this message translates to:
  /// **'Purchase received'**
  String get paywallNoEntitlementTitle;

  /// No description provided for @paywallNoEntitlementBody.
  ///
  /// In en, this message translates to:
  /// **'Your payment went through, but SnapCal Pro isn\'t active yet. Tap Restore purchases to check your access, or wait a moment and check Settings.'**
  String get paywallNoEntitlementBody;

  /// No description provided for @paywallUnconfirmedTitle.
  ///
  /// In en, this message translates to:
  /// **'Purchase not confirmed'**
  String get paywallUnconfirmedTitle;

  /// No description provided for @paywallUnconfirmedBody.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t confirm your purchase. If you were charged, tap Restore purchases; you don\'t need to buy again.'**
  String get paywallUnconfirmedBody;

  /// No description provided for @paywallRestoreNothing.
  ///
  /// In en, this message translates to:
  /// **'No purchases found'**
  String get paywallRestoreNothing;

  /// No description provided for @paywallRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t restore purchases. Check your connection and try again.'**
  String get paywallRestoreFailed;

  /// No description provided for @paywallRestoreSuccess.
  ///
  /// In en, this message translates to:
  /// **'SnapCal Pro restored'**
  String get paywallRestoreSuccess;

  /// No description provided for @paywallPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get paywallPrivacyPolicy;

  /// No description provided for @paywallManageSubscription.
  ///
  /// In en, this message translates to:
  /// **'Manage subscription'**
  String get paywallManageSubscription;

  /// No description provided for @manageSubscriptionFallback.
  ///
  /// In en, this message translates to:
  /// **'To manage or cancel your subscription, open Google Play Store → Payments & subscriptions.'**
  String get manageSubscriptionFallback;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsPlanSection.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get settingsPlanSection;

  /// No description provided for @settingsStatusFree.
  ///
  /// In en, this message translates to:
  /// **'Free plan'**
  String get settingsStatusFree;

  /// No description provided for @settingsStatusPro.
  ///
  /// In en, this message translates to:
  /// **'SnapCal Pro active'**
  String get settingsStatusPro;

  /// No description provided for @settingsPlanDetail.
  ///
  /// In en, this message translates to:
  /// **'Plan: {plan}'**
  String settingsPlanDetail(String plan);

  /// No description provided for @settingsRenewsOn.
  ///
  /// In en, this message translates to:
  /// **'Renews on {date}'**
  String settingsRenewsOn(String date);

  /// No description provided for @settingsExpiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires on {date}'**
  String settingsExpiresOn(String date);

  /// No description provided for @settingsLifetimeAccess.
  ///
  /// In en, this message translates to:
  /// **'Lifetime access'**
  String get settingsLifetimeAccess;

  /// No description provided for @settingsUpgradeToPro.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to SnapCal Pro'**
  String get settingsUpgradeToPro;

  /// No description provided for @settingsAboutSection.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAboutSection;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get settingsVersion;

  /// Settings switch for paywall impression recording (FR-TRK-05)
  ///
  /// In en, this message translates to:
  /// **'Pro screen statistics'**
  String get settingsPaywallStatsTitle;

  /// No description provided for @settingsPaywallStatsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tells RevenueCat when the Pro screen is shown and which feature opened it. No photos or file info. Turning this off does not delete data already sent.'**
  String get settingsPaywallStatsSubtitle;

  /// No description provided for @privacyPolicyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicyTitle;

  /// No description provided for @privacyPolicyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the privacy policy.'**
  String get privacyPolicyLoadFailed;

  /// No description provided for @logSave.
  ///
  /// In en, this message translates to:
  /// **'Save to log'**
  String get logSave;

  /// No description provided for @logSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to your log'**
  String get logSaved;

  /// No description provided for @logSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get logSaveChanges;

  /// No description provided for @logDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get logDelete;

  /// No description provided for @logDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this meal?'**
  String get logDeleteConfirmTitle;

  /// No description provided for @logDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This removes it from your log.'**
  String get logDeleteConfirmBody;

  /// No description provided for @logMoreItems.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String logMoreItems(int count);

  /// No description provided for @logSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save. Try again.'**
  String get logSaveFailed;

  /// No description provided for @logLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your log.'**
  String get logLoadFailed;

  /// No description provided for @logEntryGone.
  ///
  /// In en, this message translates to:
  /// **'That meal is no longer in your log.'**
  String get logEntryGone;

  /// No description provided for @summaryTodayTitle.
  ///
  /// In en, this message translates to:
  /// **'Today (estimate)'**
  String get summaryTodayTitle;

  /// No description provided for @summaryMeals.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No meals yet} =1{1 meal} other{{count} meals}}'**
  String summaryMeals(int count);

  /// No description provided for @summaryMacrosPartial.
  ///
  /// In en, this message translates to:
  /// **'{total, plural, =1{Macros from {count} of 1 meal} other{Macros from {count} of {total} meals}}'**
  String summaryMacrosPartial(int count, int total);

  /// No description provided for @summaryMacrosPartialHidden.
  ///
  /// In en, this message translates to:
  /// **'Macros from some meals'**
  String get summaryMacrosPartialHidden;

  /// No description provided for @summaryTarget.
  ///
  /// In en, this message translates to:
  /// **'Your target: {kcal} kcal'**
  String summaryTarget(String kcal);

  /// No description provided for @settingsLogSection.
  ///
  /// In en, this message translates to:
  /// **'Your log'**
  String get settingsLogSection;

  /// No description provided for @settingsHideNumbersTitle.
  ///
  /// In en, this message translates to:
  /// **'Hide calorie numbers'**
  String get settingsHideNumbersTitle;

  /// No description provided for @settingsHideNumbersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show your meals without calories or macros.'**
  String get settingsHideNumbersSubtitle;

  /// No description provided for @settingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the setting. Try again.'**
  String get settingsSaveFailed;

  /// No description provided for @onboardingAgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Are you 18 or older?'**
  String get onboardingAgeTitle;

  /// No description provided for @onboardingAgeBody.
  ///
  /// In en, this message translates to:
  /// **'SnapCal is made for adults.'**
  String get onboardingAgeBody;

  /// No description provided for @onboardingYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, I\'m 18 or older'**
  String get onboardingYes;

  /// No description provided for @onboardingNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get onboardingNo;

  /// No description provided for @blockedTitle.
  ///
  /// In en, this message translates to:
  /// **'SnapCal is for adults'**
  String get blockedTitle;

  /// No description provided for @blockedBody.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your interest. SnapCal is only for people aged 18 and over.'**
  String get blockedBody;

  /// No description provided for @onboardingDisclaimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Before you start'**
  String get onboardingDisclaimerTitle;

  /// No description provided for @onboardingUnderstand.
  ///
  /// In en, this message translates to:
  /// **'I understand'**
  String get onboardingUnderstand;

  /// No description provided for @onboardingTargetTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily target (optional)'**
  String get onboardingTargetTitle;

  /// No description provided for @onboardingTargetBody.
  ///
  /// In en, this message translates to:
  /// **'You can set a daily calorie target, or skip this. You can change it any time in Settings.'**
  String get onboardingTargetBody;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @targetCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Your own number (kcal)'**
  String get targetCustomHint;

  /// No description provided for @targetSave.
  ///
  /// In en, this message translates to:
  /// **'Save target'**
  String get targetSave;

  /// No description provided for @targetInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number.'**
  String get targetInvalid;

  /// No description provided for @targetOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a number between {min} and {max}.'**
  String targetOutOfRange(int min, int max);

  /// No description provided for @targetLowCautionTitle.
  ///
  /// In en, this message translates to:
  /// **'This target is very low'**
  String get targetLowCautionTitle;

  /// No description provided for @targetLowCautionBody.
  ///
  /// In en, this message translates to:
  /// **'Targets under {min} kcal a day are below what is generally recommended for adults. Please talk to a health professional before using a target this low. Do you still want to use it?'**
  String targetLowCautionBody(int min);

  /// No description provided for @targetUseAnyway.
  ///
  /// In en, this message translates to:
  /// **'Use this target'**
  String get targetUseAnyway;

  /// No description provided for @targetChange.
  ///
  /// In en, this message translates to:
  /// **'Change it'**
  String get targetChange;

  /// No description provided for @targetRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove target'**
  String get targetRemove;

  /// No description provided for @settingsTarget.
  ///
  /// In en, this message translates to:
  /// **'Daily target'**
  String get settingsTarget;

  /// No description provided for @settingsTargetNone.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsTargetNone;

  /// No description provided for @settingsDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Not medical advice'**
  String get settingsDisclaimer;

  /// No description provided for @settingsHelpResources.
  ///
  /// In en, this message translates to:
  /// **'Help and support resources'**
  String get settingsHelpResources;

  /// No description provided for @settingsHelpResourcesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'If food or eating feels hard, support is available.'**
  String get settingsHelpResourcesSubtitle;

  /// No description provided for @settingsHelpOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the link.'**
  String get settingsHelpOpenFailed;

  /// No description provided for @closeLabel.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeLabel;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historyPrevWeek.
  ///
  /// In en, this message translates to:
  /// **'Earlier week'**
  String get historyPrevWeek;

  /// No description provided for @historyNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Later week'**
  String get historyNextWeek;

  /// No description provided for @historyChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Estimates by day'**
  String get historyChartTitle;

  /// No description provided for @historyChartNote.
  ///
  /// In en, this message translates to:
  /// **'Each bar marks the middle of that day\'s estimated range. The thin line shows the whole range.'**
  String get historyChartNote;

  /// No description provided for @historyBarShown.
  ///
  /// In en, this message translates to:
  /// **'{day}: {range}, estimate'**
  String historyBarShown(String day, String range);

  /// No description provided for @historyBarMeals.
  ///
  /// In en, this message translates to:
  /// **'{day}: meals logged'**
  String historyBarMeals(String day);

  /// No description provided for @historyBarNone.
  ///
  /// In en, this message translates to:
  /// **'{day}: no meals'**
  String historyBarNone(String day);

  /// No description provided for @favouritesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favourites'**
  String get favouritesTitle;

  /// No description provided for @favouriteSave.
  ///
  /// In en, this message translates to:
  /// **'Save as favourite'**
  String get favouriteSave;

  /// No description provided for @favouriteSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to favourites'**
  String get favouriteSaved;

  /// No description provided for @favouriteAddAgain.
  ///
  /// In en, this message translates to:
  /// **'Add again'**
  String get favouriteAddAgain;

  /// No description provided for @favouritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favourites yet. Save a meal as a favourite from its screen.'**
  String get favouritesEmpty;

  /// No description provided for @favouriteRemoveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this favourite?'**
  String get favouriteRemoveConfirmTitle;

  /// No description provided for @favouriteRemoveConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Meals already in your log stay there.'**
  String get favouriteRemoveConfirmBody;

  /// No description provided for @favouritesFull.
  ///
  /// In en, this message translates to:
  /// **'You can keep up to {max} favourites. Remove one to add another.'**
  String favouritesFull(int max);

  /// No description provided for @favouritesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your favourites.'**
  String get favouritesLoadFailed;

  /// No description provided for @favouritesNewerVersion.
  ///
  /// In en, this message translates to:
  /// **'Your favourites were saved with a newer version of SnapCal. Update the app to see them.'**
  String get favouritesNewerVersion;

  /// No description provided for @manualAdd.
  ///
  /// In en, this message translates to:
  /// **'Add manually'**
  String get manualAdd;

  /// No description provided for @manualTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a meal'**
  String get manualTitle;

  /// No description provided for @manualLabel.
  ///
  /// In en, this message translates to:
  /// **'Your entry'**
  String get manualLabel;

  /// No description provided for @manualName.
  ///
  /// In en, this message translates to:
  /// **'Meal or item name'**
  String get manualName;

  /// No description provided for @manualCalories.
  ///
  /// In en, this message translates to:
  /// **'Calories (kcal)'**
  String get manualCalories;

  /// No description provided for @manualProtein.
  ///
  /// In en, this message translates to:
  /// **'Protein (g, optional)'**
  String get manualProtein;

  /// No description provided for @manualCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbs (g, optional)'**
  String get manualCarbs;

  /// No description provided for @manualFat.
  ///
  /// In en, this message translates to:
  /// **'Fat (g, optional)'**
  String get manualFat;

  /// No description provided for @manualValue.
  ///
  /// In en, this message translates to:
  /// **'Value or low end'**
  String get manualValue;

  /// No description provided for @manualHigh.
  ///
  /// In en, this message translates to:
  /// **'High end (optional)'**
  String get manualHigh;

  /// No description provided for @manualHint.
  ///
  /// In en, this message translates to:
  /// **'Type one number, or a low and a high one. It is saved as a range.'**
  String get manualHint;

  /// No description provided for @manualNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get manualNameRequired;

  /// No description provided for @manualCaloriesRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the calories.'**
  String get manualCaloriesRequired;

  /// No description provided for @manualNotNumber.
  ///
  /// In en, this message translates to:
  /// **'Use digits, with at most two decimals and no thousands separators.'**
  String get manualNotNumber;

  /// No description provided for @manualOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 0 to {max}.'**
  String manualOutOfRange(int max);

  /// No description provided for @foodSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search foods'**
  String get foodSearchTitle;

  /// No description provided for @foodSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Food name'**
  String get foodSearchHint;

  /// No description provided for @foodSearchNoResult.
  ///
  /// In en, this message translates to:
  /// **'No food found. Try another name, or add it yourself.'**
  String get foodSearchNoResult;

  /// No description provided for @foodSearchMore.
  ///
  /// In en, this message translates to:
  /// **'Type more to narrow the list.'**
  String get foodSearchMore;

  /// No description provided for @foodSearchLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the food list.'**
  String get foodSearchLoadError;

  /// No description provided for @foodSearchLanguageNote.
  ///
  /// In en, this message translates to:
  /// **'Most foods are listed in English. Common foods also have a name in your language.'**
  String get foodSearchLanguageNote;

  /// No description provided for @foodNameEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get foodNameEnglish;

  /// No description provided for @foodNamePortuguese.
  ///
  /// In en, this message translates to:
  /// **'Portuguese'**
  String get foodNamePortuguese;

  /// No description provided for @foodAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get foodAmount;

  /// No description provided for @foodGramsRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 1 to {max}.'**
  String foodGramsRange(int max);

  /// No description provided for @foodUnitGrams.
  ///
  /// In en, this message translates to:
  /// **'{unit} ({grams} g)'**
  String foodUnitGrams(String unit, String grams);

  /// No description provided for @foodUnitTypical.
  ///
  /// In en, this message translates to:
  /// **'Typical amount'**
  String get foodUnitTypical;

  /// No description provided for @foodUnitCup.
  ///
  /// In en, this message translates to:
  /// **'1 cup'**
  String get foodUnitCup;

  /// No description provided for @foodUnitTbsp.
  ///
  /// In en, this message translates to:
  /// **'1 tablespoon'**
  String get foodUnitTbsp;

  /// No description provided for @foodUnitTsp.
  ///
  /// In en, this message translates to:
  /// **'1 teaspoon'**
  String get foodUnitTsp;

  /// No description provided for @foodUnitFloz.
  ///
  /// In en, this message translates to:
  /// **'1 fl oz'**
  String get foodUnitFloz;

  /// No description provided for @foodUnitSmall.
  ///
  /// In en, this message translates to:
  /// **'1 small'**
  String get foodUnitSmall;

  /// No description provided for @foodUnitMedium.
  ///
  /// In en, this message translates to:
  /// **'1 medium'**
  String get foodUnitMedium;

  /// No description provided for @foodUnitLarge.
  ///
  /// In en, this message translates to:
  /// **'1 large'**
  String get foodUnitLarge;

  /// No description provided for @foodUnitPiece.
  ///
  /// In en, this message translates to:
  /// **'1 piece'**
  String get foodUnitPiece;

  /// No description provided for @foodUnitSlice.
  ///
  /// In en, this message translates to:
  /// **'1 slice'**
  String get foodUnitSlice;

  /// No description provided for @foodSourceCalculated.
  ///
  /// In en, this message translates to:
  /// **'Calculated from a typical recipe'**
  String get foodSourceCalculated;

  /// No description provided for @foodSourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'Food data sources'**
  String get foodSourcesTitle;

  /// No description provided for @foodSourcesNote.
  ///
  /// In en, this message translates to:
  /// **'SnapCal shortened the food names, translated some of them and rounded the values into ranges. These institutions do not endorse the app.'**
  String get foodSourcesNote;

  /// No description provided for @exportLogTitle.
  ///
  /// In en, this message translates to:
  /// **'Export your log (CSV)'**
  String get exportLogTitle;

  /// No description provided for @exportLogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save your meals and their estimated ranges as a file. You choose where it goes.'**
  String get exportLogSubtitle;

  /// No description provided for @exportLogSubtitleHidden.
  ///
  /// In en, this message translates to:
  /// **'Save your meals as a file, without calories or macros. You choose where it goes.'**
  String get exportLogSubtitleHidden;

  /// No description provided for @exportLogEmpty.
  ///
  /// In en, this message translates to:
  /// **'There are no meals to export yet.'**
  String get exportLogEmpty;

  /// No description provided for @exportLogDone.
  ///
  /// In en, this message translates to:
  /// **'Your log was saved as a file.'**
  String get exportLogDone;

  /// No description provided for @exportLogIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Your log was saved as a file, but some meals couldn\'t be read and are missing from it.'**
  String get exportLogIncomplete;

  /// No description provided for @exportLogNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The file couldn\'t be saved, or is incomplete. Try again.'**
  String get exportLogNotSaved;

  /// No description provided for @csvDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get csvDate;

  /// No description provided for @csvTimeUtc.
  ///
  /// In en, this message translates to:
  /// **'Time eaten (UTC)'**
  String get csvTimeUtc;

  /// No description provided for @csvMealId.
  ///
  /// In en, this message translates to:
  /// **'Meal ID'**
  String get csvMealId;

  /// No description provided for @csvConfidence.
  ///
  /// In en, this message translates to:
  /// **'Confidence'**
  String get csvConfidence;

  /// No description provided for @csvEstimatedFrom.
  ///
  /// In en, this message translates to:
  /// **'Estimated from'**
  String get csvEstimatedFrom;

  /// No description provided for @csvFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get csvFood;

  /// No description provided for @csvPortion.
  ///
  /// In en, this message translates to:
  /// **'Portion (1 = as estimated, amounts already include it)'**
  String get csvPortion;

  /// No description provided for @csvWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get csvWeight;

  /// No description provided for @csvCalories.
  ///
  /// In en, this message translates to:
  /// **'Calories'**
  String get csvCalories;

  /// CSV column header, e.g. Protein: low estimate (g).
  ///
  /// In en, this message translates to:
  /// **'{name}: low estimate ({unit})'**
  String csvLowEstimate(String name, String unit);

  /// CSV column header, e.g. Protein: high estimate (g).
  ///
  /// In en, this message translates to:
  /// **'{name}: high estimate ({unit})'**
  String csvHighEstimate(String name, String unit);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es', 'id', 'pt', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'id':
      return AppLocalizationsId();
    case 'pt':
      return AppLocalizationsPt();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
