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
      'Ảnh của bạn được gửi tới máy chủ của chúng tôi và Google Gemini để ước tính bữa ăn. Chúng tôi không lưu ảnh. Google có thể giữ ảnh tối đa 55 ngày để kiểm tra việc lạm dụng.';

  @override
  String get mealPreviewTitle => 'Bữa ăn của bạn';

  @override
  String get mealPhotoSemantics => 'Ảnh món ăn';

  @override
  String get capturePreparing => 'Đang chuẩn bị ảnh…';

  @override
  String get captureUnreadable => 'Không đọc được ảnh này. Hãy thử ảnh khác.';

  @override
  String get captureCancel => 'Hủy';

  @override
  String get captureTooLarge => 'Ảnh này quá lớn để quét. Hãy thử ảnh khác.';

  @override
  String get estimateLabel => 'Ước tính';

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
  String get estimateProtein => 'Chất đạm';

  @override
  String get estimateCarbs => 'Carb';

  @override
  String get estimateFat => 'Chất béo';

  @override
  String get estimateLoading => 'Đang ước tính bữa ăn của bạn…';

  @override
  String get estimateCancel => 'Hủy';

  @override
  String get estimateErrorNetwork =>
      'Không có kết nối. Hãy kiểm tra internet và thử lại.';

  @override
  String get estimateErrorTimeout =>
      'Việc này mất nhiều thời gian. Hãy thử lại.';

  @override
  String get estimateErrorNotFood =>
      'Chúng tôi không nhận ra món ăn trong ảnh này. Hãy thử ảnh rõ hơn về bữa ăn của bạn.';

  @override
  String get estimateErrorQuota =>
      'Bạn đã dùng hết lượt quét miễn phí hôm nay.';

  @override
  String get estimateErrorQuotaServer =>
      'Hiện chưa dùng được lượt quét miễn phí. Bạn hãy thử lại sau. Bạn vẫn có thể nhập tay và dùng mục yêu thích.';

  @override
  String estimateProFairUse(int perDay, int perMonth) {
    return 'Bạn đã đạt giới hạn sử dụng hợp lý của Pro (tối đa $perDay lượt quét mỗi ngày và $perMonth lượt mỗi tháng). Bạn hãy quét lại sau. Bạn vẫn có thể nhập tay và dùng mục yêu thích.';
  }

  @override
  String get estimateErrorVerify =>
      'Chưa xác minh được bản cài đặt này nên chưa dùng được tính năng quét ảnh. Cài đặt hoặc cập nhật SnapCal từ Google Play có thể giúp ích. Bạn vẫn có thể nhập tay và dùng mục yêu thích.';

  @override
  String get estimateErrorServer =>
      'Đã có sự cố từ phía chúng tôi. Hãy thử lại sau ít phút.';

  @override
  String get estimateErrorUnavailable => 'Bản này chưa có tính năng ước tính.';

  @override
  String get disclaimerShort => 'Chỉ là ước tính. Không phải lời khuyên y tế.';

  @override
  String get portionSmall => 'Nhỏ';

  @override
  String get portionRegular => 'Vừa';

  @override
  String get portionLarge => 'Lớn';

  @override
  String get portionGrams => 'Nhập số gam';

  @override
  String get portionGramsHint => 'Số gam cho món này';

  @override
  String get itemRename => 'Đổi tên';

  @override
  String get itemRemove => 'Xóa';

  @override
  String get estimateTotal => 'Tổng (ước tính)';

  @override
  String get confidenceLow =>
      'Khó xác định từ ảnh này nên khoảng ước tính khá rộng.';

  @override
  String get disclaimerLong =>
      'SnapCal đưa ra ước tính từ một bức ảnh hoặc bảng dữ liệu thực phẩm. Ước tính có thể chưa chính xác. SnapCal không phải lời khuyên y tế và không chẩn đoán hay điều trị bất kỳ bệnh lý nào. Hãy hỏi chuyên gia y tế để được tư vấn về chế độ ăn của bạn.';

  @override
  String get editReset => 'Hoàn tác thay đổi';

  @override
  String get actionDone => 'Xong';

  @override
  String get paywallTitle => 'SnapCal Pro';

  @override
  String get paywallSubtitle => 'Quét được nhiều bữa ăn hơn mỗi ngày.';

  @override
  String paywallBenefitMoreScans(int perDay, int perMonth) {
    return 'Thêm lượt quét món ăn bằng AI: sử dụng hợp lý, tối đa $perDay lượt mỗi ngày và $perMonth lượt mỗi tháng';
  }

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
      'Cho RevenueCat biết khi màn hình Pro hiện ra và tính năng nào đã mở nó. Không gửi ảnh hay thông tin tệp. Tắt đi không xóa dữ liệu đã gửi.';

  @override
  String get privacyPolicyTitle => 'Chính sách quyền riêng tư';

  @override
  String get privacyPolicyLoadFailed =>
      'Không tải được chính sách quyền riêng tư.';

  @override
  String get logSave => 'Lưu vào nhật ký';

  @override
  String get logSaved => 'Đã lưu vào nhật ký của bạn';

  @override
  String get logSaveChanges => 'Lưu thay đổi';

  @override
  String get logDelete => 'Xóa';

  @override
  String get logDeleteConfirmTitle => 'Xóa bữa ăn này?';

  @override
  String get logDeleteConfirmBody => 'Bữa ăn sẽ bị xóa khỏi nhật ký của bạn.';

  @override
  String logMoreItems(int count) {
    return '+$count món nữa';
  }

  @override
  String get logSaveFailed => 'Không lưu được. Hãy thử lại.';

  @override
  String get logLoadFailed => 'Không tải được nhật ký của bạn.';

  @override
  String get logEntryGone => 'Bữa ăn đó không còn trong nhật ký của bạn.';

  @override
  String get summaryTodayTitle => 'Hôm nay (ước tính)';

  @override
  String summaryMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bữa',
      one: '1 bữa',
      zero: 'Chưa có bữa nào',
    );
    return '$_temp0';
  }

  @override
  String summaryMacrosPartial(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Chất đa lượng từ $count/$total bữa',
      one: 'Chất đa lượng từ $count/1 bữa',
    );
    return '$_temp0';
  }

  @override
  String get summaryMacrosPartialHidden => 'Chất đa lượng chỉ từ một số bữa';

  @override
  String summaryTarget(String kcal) {
    return 'Mục tiêu của bạn: $kcal kcal';
  }

  @override
  String get settingsLogSection => 'Nhật ký của bạn';

  @override
  String get settingsHideNumbersTitle => 'Ẩn số calo';

  @override
  String get settingsHideNumbersSubtitle =>
      'Hiển thị bữa ăn của bạn mà không có calo hay chất dinh dưỡng.';

  @override
  String get settingsSaveFailed => 'Không lưu được cài đặt. Hãy thử lại.';

  @override
  String get onboardingAgeTitle => 'Bạn từ 18 tuổi trở lên chứ?';

  @override
  String get onboardingAgeBody => 'SnapCal dành cho người trưởng thành.';

  @override
  String get onboardingYes => 'Có, tôi từ 18 tuổi trở lên';

  @override
  String get onboardingNo => 'Không';

  @override
  String get blockedTitle => 'SnapCal dành cho người trưởng thành';

  @override
  String get blockedBody =>
      'Cảm ơn bạn đã quan tâm. SnapCal chỉ dành cho người từ 18 tuổi trở lên.';

  @override
  String get onboardingDisclaimerTitle => 'Trước khi bắt đầu';

  @override
  String get onboardingUnderstand => 'Tôi hiểu';

  @override
  String get onboardingTargetTitle => 'Mục tiêu mỗi ngày (không bắt buộc)';

  @override
  String get onboardingTargetBody =>
      'Bạn có thể đặt mục tiêu calo mỗi ngày hoặc bỏ qua. Bạn có thể thay đổi bất cứ lúc nào trong Cài đặt.';

  @override
  String get onboardingSkip => 'Bỏ qua';

  @override
  String get targetCustomHint => 'Số của riêng bạn (kcal)';

  @override
  String get targetSave => 'Lưu mục tiêu';

  @override
  String get targetInvalid => 'Hãy nhập một số nguyên.';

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

    return 'Hãy nhập một số từ $minString đến $maxString.';
  }

  @override
  String get targetLowCautionTitle => 'Mục tiêu này rất thấp';

  @override
  String targetLowCautionBody(int min) {
    final intl.NumberFormat minNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String minString = minNumberFormat.format(min);

    return 'Mục tiêu dưới $minString kcal mỗi ngày thấp hơn mức thường được khuyến nghị cho người trưởng thành. Hãy trao đổi với chuyên gia y tế trước khi dùng mục tiêu thấp như vậy. Bạn vẫn muốn dùng mục tiêu này chứ?';
  }

  @override
  String get targetUseAnyway => 'Dùng mục tiêu này';

  @override
  String get targetChange => 'Đổi lại';

  @override
  String get targetRemove => 'Xóa mục tiêu';

  @override
  String get settingsTarget => 'Mục tiêu mỗi ngày';

  @override
  String get settingsTargetNone => 'Chưa đặt';

  @override
  String get settingsDisclaimer => 'Không phải lời khuyên y tế';

  @override
  String get settingsHelpResources => 'Hỗ trợ và nguồn trợ giúp';

  @override
  String get settingsHelpResourcesSubtitle =>
      'Nếu việc ăn uống khiến bạn thấy khó khăn, luôn có nơi để bạn tìm sự hỗ trợ.';

  @override
  String get settingsHelpOpenFailed => 'Không mở được liên kết.';

  @override
  String get closeLabel => 'Đóng';

  @override
  String get historyTitle => 'Lịch sử';

  @override
  String get historyPrevWeek => 'Tuần trước';

  @override
  String get historyNextWeek => 'Tuần sau';

  @override
  String get historyChartTitle => 'Ước tính theo ngày';

  @override
  String get historyChartNote =>
      'Mỗi cột đánh dấu điểm giữa của khoảng ước tính trong ngày. Đường mảnh thể hiện toàn bộ khoảng.';

  @override
  String historyBarShown(String day, String range) {
    return '$day: $range, ước tính';
  }

  @override
  String historyBarMeals(String day) {
    return '$day: đã ghi bữa ăn';
  }

  @override
  String historyBarNone(String day) {
    return '$day: chưa có bữa ăn';
  }

  @override
  String get favouritesTitle => 'Yêu thích';

  @override
  String get favouriteSave => 'Lưu vào yêu thích';

  @override
  String get favouriteSaved => 'Đã lưu vào yêu thích';

  @override
  String get favouriteAddAgain => 'Thêm lại';

  @override
  String get favouritesEmpty =>
      'Bạn chưa có món yêu thích nào. Hãy lưu một bữa ăn vào yêu thích từ màn hình của bữa đó.';

  @override
  String get favouriteRemoveConfirmTitle => 'Xóa mục yêu thích này?';

  @override
  String get favouriteRemoveConfirmBody =>
      'Các bữa đã có trong nhật ký của bạn vẫn được giữ nguyên.';

  @override
  String favouritesFull(int max) {
    return 'Bạn có thể giữ tối đa $max mục yêu thích. Hãy xóa một mục để thêm mục khác.';
  }

  @override
  String get favouritesLoadFailed =>
      'Không tải được danh sách yêu thích của bạn.';

  @override
  String get favouritesNewerVersion =>
      'Danh sách yêu thích của bạn được lưu bằng phiên bản SnapCal mới hơn. Hãy cập nhật ứng dụng để xem.';

  @override
  String get manualAdd => 'Nhập thủ công';

  @override
  String get manualTitle => 'Thêm bữa ăn';

  @override
  String get manualLabel => 'Bạn tự nhập';

  @override
  String get manualName => 'Tên bữa ăn hoặc món';

  @override
  String get manualCalories => 'Năng lượng (kcal)';

  @override
  String get manualProtein => 'Chất đạm (g, không bắt buộc)';

  @override
  String get manualCarbs => 'Carb (g, không bắt buộc)';

  @override
  String get manualFat => 'Chất béo (g, không bắt buộc)';

  @override
  String get manualValue => 'Giá trị hoặc mức thấp';

  @override
  String get manualHigh => 'Mức cao (không bắt buộc)';

  @override
  String get manualHint =>
      'Bạn nhập một số, hoặc một mức thấp và một mức cao. Kết quả được lưu dưới dạng khoảng.';

  @override
  String get manualNameRequired => 'Bạn hãy nhập tên.';

  @override
  String get manualCaloriesRequired => 'Bạn hãy nhập lượng calo.';

  @override
  String get manualNotNumber =>
      'Chỉ dùng chữ số, tối đa hai chữ số thập phân, không dùng dấu phân cách hàng nghìn.';

  @override
  String manualOutOfRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Bạn hãy nhập số từ 0 đến $maxString.';
  }

  @override
  String get foodSearchTitle => 'Tìm món ăn';

  @override
  String get foodSearchHint => 'Tên món ăn';

  @override
  String get foodSearchNoResult =>
      'Không tìm thấy món nào. Hãy thử tên khác hoặc tự nhập.';

  @override
  String get foodSearchMore => 'Gõ thêm để thu hẹp danh sách.';

  @override
  String get foodSearchLoadError => 'Không tải được danh sách món ăn.';

  @override
  String get foodSearchLanguageNote =>
      'Phần lớn món ăn được ghi bằng tiếng Anh. Các món phổ biến còn có tên bằng ngôn ngữ của bạn.';

  @override
  String get foodNameEnglish => 'Tiếng Anh';

  @override
  String get foodNamePortuguese => 'Tiếng Bồ Đào Nha';

  @override
  String get foodAmount => 'Lượng ăn';

  @override
  String foodGramsRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Nhập một số từ 1 đến $maxString.';
  }

  @override
  String foodUnitGrams(String unit, String grams) {
    return '$unit ($grams g)';
  }

  @override
  String get foodUnitTypical => 'Lượng thường dùng';

  @override
  String get foodUnitCup => '1 cốc';

  @override
  String get foodUnitTbsp => '1 thìa canh';

  @override
  String get foodUnitTsp => '1 thìa cà phê';

  @override
  String get foodUnitFloz => '1 ounce chất lỏng';

  @override
  String get foodUnitSmall => '1 phần nhỏ';

  @override
  String get foodUnitMedium => '1 phần vừa';

  @override
  String get foodUnitLarge => '1 phần lớn';

  @override
  String get foodUnitPiece => '1 miếng';

  @override
  String get foodUnitSlice => '1 lát';

  @override
  String get foodSourceCalculated => 'Tính từ công thức thông thường';

  @override
  String get foodSourcesTitle => 'Nguồn dữ liệu thực phẩm';

  @override
  String get foodSourcesNote =>
      'SnapCal đã rút gọn tên món, dịch một số tên và làm tròn số liệu thành khoảng. Các tổ chức này không bảo trợ hay chứng thực ứng dụng.';

  @override
  String get exportLogTitle => 'Xuất nhật ký (CSV)';

  @override
  String get exportLogSubtitle =>
      'Lưu các bữa ăn và khoảng ước tính của chúng thành một tệp. Bạn chọn nơi lưu.';

  @override
  String get exportLogSubtitleHidden =>
      'Lưu các bữa ăn thành một tệp, không kèm calo hay chất dinh dưỡng. Bạn chọn nơi lưu.';

  @override
  String get exportLogEmpty => 'Chưa có bữa ăn nào để xuất.';

  @override
  String get exportLogDone => 'Đã lưu nhật ký của bạn thành tệp.';

  @override
  String get exportLogIncomplete =>
      'Đã lưu nhật ký thành tệp, nhưng một số bữa ăn không đọc được nên không có trong tệp.';

  @override
  String get exportLogNotSaved =>
      'Không lưu được tệp, hoặc tệp chưa đầy đủ. Hãy thử lại.';

  @override
  String get csvDate => 'Ngày';

  @override
  String get csvTimeUtc => 'Giờ ăn (UTC)';

  @override
  String get csvMealId => 'Mã bữa ăn';

  @override
  String get csvConfidence => 'Độ tin cậy';

  @override
  String get csvEstimatedFrom => 'Nguồn ước tính';

  @override
  String get csvFood => 'Món ăn';

  @override
  String get csvPortion =>
      'Khẩu phần (1 = như ước tính, các lượng đã tính theo khẩu phần này)';

  @override
  String get csvWeight => 'Khối lượng';

  @override
  String get csvCalories => 'Calo';

  @override
  String csvLowEstimate(String name, String unit) {
    return '$name: ước tính thấp ($unit)';
  }

  @override
  String csvHighEstimate(String name, String unit) {
    return '$name: ước tính cao ($unit)';
  }
}
