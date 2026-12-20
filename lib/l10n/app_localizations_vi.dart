// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'SnapCal';

  @override
  String get actionSettings => 'Cài đặt';

  @override
  String get actionClose => 'Đóng';

  @override
  String get actionRetry => 'Thử lại';

  @override
  String get homeGoPro => 'Nâng cấp Pro';

  @override
  String get homeTodayTitle => 'Hôm nay';

  @override
  String get homeNoMeals => 'Chưa có bữa ăn nào';

  @override
  String get homeSnapMeal => 'Chụp món ăn';

  @override
  String homeScansLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Còn $count lượt quét AI miễn phí hôm nay',
    );
    return '$_temp0';
  }

  @override
  String get homeTakePhoto => 'Chụp ảnh';

  @override
  String get homeChooseFromGallery => 'Chọn từ thư viện';

  @override
  String get photoUploadNotice =>
      'Your photo is sent to our server and Google Gemini to estimate the meal. It isn\'t stored.';

  @override
  String get mealPreviewTitle => 'Bữa ăn của bạn';

  @override
  String get mealPhotoSemantics => 'Ảnh món ăn';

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
  String get paywallSubtitle => 'Quét mọi bữa ăn, không giới hạn mỗi ngày.';

  @override
  String get paywallBenefitUnlimited =>
      'Quét món ăn bằng AI không giới hạn mỗi ngày';

  @override
  String get paywallBenefitMacros => 'Ước tính calo cho mọi bữa ăn bạn chụp';

  @override
  String get paywallPlanWeekly => 'Theo tuần';

  @override
  String get paywallPlanYearly => 'Theo năm';

  @override
  String get paywallPlanLifetime => 'Trọn đời';

  @override
  String paywallWeeklyPrice(String price) {
    return '$price/tuần';
  }

  @override
  String paywallYearlyPrice(String price) {
    return '$price/năm';
  }

  @override
  String paywallTrialDaysPrice(int days, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Dùng thử miễn phí $days ngày, sau đó $price',
      one: 'Dùng thử miễn phí 1 ngày, sau đó $price',
    );
    return '$_temp0';
  }

  @override
  String paywallTrialGenericPrice(String price) {
    return 'Dùng thử miễn phí, sau đó $price';
  }

  @override
  String paywallLifetimePrice(String price) {
    return '$price một lần';
  }

  @override
  String get paywallContinue => 'Tiếp tục';

  @override
  String get paywallRestore => 'Khôi phục giao dịch';

  @override
  String get paywallAutoRenewNote =>
      'Gói đăng ký tự động gia hạn trừ khi hủy ít nhất 24 giờ trước khi kết thúc chu kỳ hiện tại trên Google Play.';

  @override
  String get paywallUnavailable => 'Bản dựng này chưa hỗ trợ mua hàng.';

  @override
  String get paywallOffersLoadFailed =>
      'Không tải được các gói. Hãy kiểm tra kết nối và thử lại.';

  @override
  String get paywallPurchasePending => 'Giao dịch đang chờ xử lý';

  @override
  String get paywallPurchaseFailed =>
      'Không thể hoàn tất giao dịch. Vui lòng thử lại.';

  @override
  String get paywallAlreadyOwnedTitle => 'Đã sở hữu';

  @override
  String get paywallAlreadyOwnedBody =>
      'Tài khoản Google Play của bạn đã sở hữu gói này. Hãy chạm Khôi phục giao dịch để kích hoạt SnapCal Pro.';

  @override
  String get paywallNoEntitlementTitle => 'Đã nhận thanh toán';

  @override
  String get paywallNoEntitlementBody =>
      'Thanh toán của bạn đã hoàn tất nhưng SnapCal Pro chưa được kích hoạt. Hãy chạm Khôi phục giao dịch để kiểm tra quyền truy cập, hoặc đợi một lát rồi kiểm tra trong Cài đặt.';

  @override
  String get paywallUnconfirmedTitle => 'Chưa xác nhận giao dịch';

  @override
  String get paywallUnconfirmedBody =>
      'Chúng tôi chưa thể xác nhận giao dịch của bạn. Nếu bạn đã bị trừ tiền, hãy chạm Khôi phục giao dịch; bạn không cần mua lại.';

  @override
  String get paywallRestoreNothing => 'Không tìm thấy giao dịch nào';

  @override
  String get paywallRestoreFailed =>
      'Không thể khôi phục giao dịch. Hãy kiểm tra kết nối và thử lại.';

  @override
  String get paywallRestoreSuccess => 'Đã khôi phục SnapCal Pro';

  @override
  String get paywallPrivacyPolicy => 'Chính sách quyền riêng tư';

  @override
  String get paywallManageSubscription => 'Quản lý gói đăng ký';

  @override
  String get manageSubscriptionFallback =>
      'Để quản lý hoặc hủy gói đăng ký, hãy mở Google Play Store → Thanh toán và gói đăng ký.';

  @override
  String get settingsTitle => 'Cài đặt';

  @override
  String get settingsPlanSection => 'Gói đăng ký';

  @override
  String get settingsStatusFree => 'Gói miễn phí';

  @override
  String get settingsStatusPro => 'SnapCal Pro đang hoạt động';

  @override
  String settingsPlanDetail(String plan) {
    return 'Gói: $plan';
  }

  @override
  String settingsRenewsOn(String date) {
    return 'Gia hạn vào $date';
  }

  @override
  String settingsExpiresOn(String date) {
    return 'Hết hạn vào $date';
  }

  @override
  String get settingsLifetimeAccess => 'Quyền truy cập trọn đời';

  @override
  String get settingsUpgradeToPro => 'Nâng cấp lên SnapCal Pro';

  @override
  String get settingsAboutSection => 'Giới thiệu';

  @override
  String get settingsVersion => 'Phiên bản';

  @override
  String get settingsPaywallStatsTitle => 'Thống kê màn hình Pro';

  @override
  String get settingsPaywallStatsSubtitle =>
      'Cho RevenueCat biết khi màn hình Pro hiện ra và tính năng nào đã mở nó. Không gửi ảnh hay thông tin tệp. Tắt đi không xoá dữ liệu đã gửi.';

  @override
  String get privacyPolicyTitle => 'Chính sách quyền riêng tư';

  @override
  String get privacyPolicyLoadFailed =>
      'Không tải được chính sách quyền riêng tư.';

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
