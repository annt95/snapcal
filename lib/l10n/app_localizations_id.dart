// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get appTitle => 'SnapCal';

  @override
  String get actionSettings => 'Pengaturan';

  @override
  String get actionClose => 'Tutup';

  @override
  String get actionRetry => 'Coba lagi';

  @override
  String get homeGoPro => 'Jadi Pro';

  @override
  String get homeTodayTitle => 'Hari ini';

  @override
  String get homeNoMeals => 'Belum ada makanan';

  @override
  String get homeSnapMeal => 'Foto makanan';

  @override
  String homeScansLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sisa $count pindaian AI gratis hari ini',
    );
    return '$_temp0';
  }

  @override
  String get homeTakePhoto => 'Ambil foto';

  @override
  String get homeChooseFromGallery => 'Pilih dari galeri';

  @override
  String get photoUploadNotice =>
      'Your photo is sent to our server and Google Gemini to estimate the meal. It isn\'t stored.';

  @override
  String get mealPreviewTitle => 'Makanan Anda';

  @override
  String get mealPhotoSemantics => 'Foto makanan';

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
  String get paywallSubtitle => 'Pindai setiap makanan tanpa batas harian.';

  @override
  String get paywallBenefitUnlimited =>
      'Pindaian makanan AI tanpa batas setiap hari';

  @override
  String get paywallBenefitMacros =>
      'Perkiraan kalori untuk setiap makanan yang Anda foto';

  @override
  String get paywallPlanWeekly => 'Mingguan';

  @override
  String get paywallPlanYearly => 'Tahunan';

  @override
  String get paywallPlanLifetime => 'Seumur hidup';

  @override
  String paywallWeeklyPrice(String price) {
    return '$price/minggu';
  }

  @override
  String paywallYearlyPrice(String price) {
    return '$price/tahun';
  }

  @override
  String paywallTrialDaysPrice(int days, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Uji coba gratis $days hari, lalu $price',
      one: 'Uji coba gratis 1 hari, lalu $price',
    );
    return '$_temp0';
  }

  @override
  String paywallTrialGenericPrice(String price) {
    return 'Uji coba gratis, lalu $price';
  }

  @override
  String paywallLifetimePrice(String price) {
    return '$price sekali bayar';
  }

  @override
  String get paywallContinue => 'Lanjutkan';

  @override
  String get paywallRestore => 'Pulihkan pembelian';

  @override
  String get paywallAutoRenewNote =>
      'Langganan diperpanjang otomatis kecuali dibatalkan setidaknya 24 jam sebelum akhir periode berjalan di Google Play.';

  @override
  String get paywallUnavailable => 'Pembelian tidak tersedia di build ini.';

  @override
  String get paywallOffersLoadFailed =>
      'Tidak dapat memuat paket. Periksa koneksi lalu coba lagi.';

  @override
  String get paywallPurchasePending => 'Pembelian tertunda';

  @override
  String get paywallPurchaseFailed =>
      'Tidak dapat menyelesaikan pembelian. Coba lagi.';

  @override
  String get paywallAlreadyOwnedTitle => 'Sudah dimiliki';

  @override
  String get paywallAlreadyOwnedBody =>
      'Akun Google Play Anda sudah memiliki paket ini. Ketuk Pulihkan pembelian untuk mengaktifkan SnapCal Pro.';

  @override
  String get paywallNoEntitlementTitle => 'Pembayaran diterima';

  @override
  String get paywallNoEntitlementBody =>
      'Pembayaran Anda berhasil, tetapi SnapCal Pro belum aktif. Ketuk Pulihkan pembelian untuk memeriksa akses Anda, atau tunggu sebentar lalu periksa di Pengaturan.';

  @override
  String get paywallUnconfirmedTitle => 'Pembelian belum dikonfirmasi';

  @override
  String get paywallUnconfirmedBody =>
      'Kami tidak dapat mengonfirmasi pembelian Anda. Jika saldo Anda sudah terpotong, ketuk Pulihkan pembelian; Anda tidak perlu membeli lagi.';

  @override
  String get paywallRestoreNothing => 'Tidak ada pembelian ditemukan';

  @override
  String get paywallRestoreFailed =>
      'Tidak dapat memulihkan pembelian. Periksa koneksi lalu coba lagi.';

  @override
  String get paywallRestoreSuccess => 'SnapCal Pro dipulihkan';

  @override
  String get paywallPrivacyPolicy => 'Kebijakan privasi';

  @override
  String get paywallManageSubscription => 'Kelola langganan';

  @override
  String get manageSubscriptionFallback =>
      'Untuk mengelola atau membatalkan langganan, buka Google Play Store → Pembayaran & langganan.';

  @override
  String get settingsTitle => 'Pengaturan';

  @override
  String get settingsPlanSection => 'Langganan';

  @override
  String get settingsStatusFree => 'Paket gratis';

  @override
  String get settingsStatusPro => 'SnapCal Pro aktif';

  @override
  String settingsPlanDetail(String plan) {
    return 'Paket: $plan';
  }

  @override
  String settingsRenewsOn(String date) {
    return 'Diperpanjang pada $date';
  }

  @override
  String settingsExpiresOn(String date) {
    return 'Berakhir pada $date';
  }

  @override
  String get settingsLifetimeAccess => 'Akses seumur hidup';

  @override
  String get settingsUpgradeToPro => 'Upgrade ke SnapCal Pro';

  @override
  String get settingsAboutSection => 'Tentang';

  @override
  String get settingsVersion => 'Versi';

  @override
  String get settingsPaywallStatsTitle => 'Statistik layar Pro';

  @override
  String get settingsPaywallStatsSubtitle =>
      'Memberi tahu RevenueCat saat layar Pro ditampilkan dan fitur mana yang membukanya. Tanpa foto atau info file. Mematikannya tidak menghapus data yang sudah dikirim.';

  @override
  String get privacyPolicyTitle => 'Kebijakan privasi';

  @override
  String get privacyPolicyLoadFailed => 'Tidak dapat memuat kebijakan privasi.';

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
