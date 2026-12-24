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
      'Foto Anda dikirim ke server kami dan Google Gemini untuk memperkirakan makanan. Kami tidak menyimpannya. Google dapat menyimpannya hingga 55 hari untuk memeriksa penyalahgunaan.';

  @override
  String get mealPreviewTitle => 'Makanan Anda';

  @override
  String get mealPhotoSemantics => 'Foto makanan';

  @override
  String get capturePreparing => 'Menyiapkan foto…';

  @override
  String get captureUnreadable =>
      'Foto ini tidak dapat dibaca. Coba foto lain.';

  @override
  String get captureCancel => 'Batal';

  @override
  String get captureTooLarge =>
      'Foto ini terlalu besar untuk dipindai. Coba foto lain.';

  @override
  String get estimateLabel => 'Estimasi';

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
  String get estimateCarbs => 'Karbohidrat';

  @override
  String get estimateFat => 'Lemak';

  @override
  String get estimateLoading => 'Memperkirakan makanan Anda…';

  @override
  String get estimateCancel => 'Batal';

  @override
  String get estimateErrorNetwork =>
      'Tidak ada koneksi. Periksa internet Anda dan coba lagi.';

  @override
  String get estimateErrorTimeout =>
      'Proses ini memakan waktu lama. Coba lagi.';

  @override
  String get estimateErrorNotFood =>
      'Kami tidak dapat mengenali makanan di foto ini. Coba foto makanan Anda yang lebih jelas.';

  @override
  String get estimateErrorQuota =>
      'Anda telah menggunakan pemindaian gratis hari ini.';

  @override
  String get estimateErrorQuotaServer =>
      'Pemindaian gratis belum bisa digunakan saat ini. Coba lagi nanti. Entri manual dan favorit tetap bisa digunakan.';

  @override
  String estimateProFairUse(int perDay, int perMonth) {
    return 'Anda telah mencapai batas pemakaian wajar Pro untuk saat ini (hingga $perDay pemindaian per hari dan $perMonth per bulan). Silakan memindai lagi nanti. Entri manual dan favorit tetap bisa digunakan.';
  }

  @override
  String get estimateErrorVerify =>
      'Instalasi ini belum dapat diverifikasi, jadi pemindaian foto belum bisa digunakan. Menginstal atau memperbarui SnapCal dari Google Play mungkin membantu. Entri manual dan favorit tetap bisa digunakan.';

  @override
  String get estimateErrorServer =>
      'Terjadi masalah di pihak kami. Coba lagi sebentar lagi.';

  @override
  String get estimateErrorUnavailable =>
      'Estimasi belum tersedia di versi ini.';

  @override
  String get disclaimerShort => 'Hanya estimasi. Bukan saran medis.';

  @override
  String get portionSmall => 'Kecil';

  @override
  String get portionRegular => 'Sedang';

  @override
  String get portionLarge => 'Besar';

  @override
  String get portionGrams => 'Atur gram';

  @override
  String get portionGramsHint => 'Gram untuk item ini';

  @override
  String get itemRename => 'Ganti nama';

  @override
  String get itemRemove => 'Hapus';

  @override
  String get estimateTotal => 'Total (estimasi)';

  @override
  String get confidenceLow =>
      'Sulit dipastikan dari foto ini, sehingga rentangnya lebar.';

  @override
  String get disclaimerLong =>
      'SnapCal menampilkan estimasi dari sebuah foto atau tabel makanan. Estimasi bisa saja keliru. SnapCal bukan saran medis dan tidak mendiagnosis atau mengobati kondisi apa pun. Bicaralah dengan tenaga kesehatan untuk mendapatkan saran tentang pola makan Anda.';

  @override
  String get editReset => 'Batalkan perubahan';

  @override
  String get actionDone => 'Selesai';

  @override
  String get paywallTitle => 'SnapCal Pro';

  @override
  String get paywallSubtitle => 'Pindai lebih banyak makanan setiap hari.';

  @override
  String paywallBenefitMoreScans(int perDay, int perMonth) {
    return 'Lebih banyak pindaian makanan AI: pemakaian wajar hingga $perDay per hari dan $perMonth per bulan';
  }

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
      'Kami tidak dapat mengonfirmasi pembelian Anda. Jika Anda sudah ditagih, ketuk Pulihkan pembelian; Anda tidak perlu membeli lagi.';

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
  String get settingsUpgradeToPro => 'Tingkatkan ke SnapCal Pro';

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
  String get logSave => 'Simpan ke catatan';

  @override
  String get logSaved => 'Disimpan ke catatan Anda';

  @override
  String get logSaveChanges => 'Simpan perubahan';

  @override
  String get logDelete => 'Hapus';

  @override
  String get logDeleteConfirmTitle => 'Hapus makanan ini?';

  @override
  String get logDeleteConfirmBody =>
      'Makanan ini akan dihapus dari catatan Anda.';

  @override
  String logMoreItems(int count) {
    return '+$count lagi';
  }

  @override
  String get logSaveFailed => 'Tidak dapat menyimpan. Coba lagi.';

  @override
  String get logLoadFailed => 'Tidak dapat memuat catatan Anda.';

  @override
  String get logEntryGone => 'Makanan itu sudah tidak ada di catatan Anda.';

  @override
  String get summaryTodayTitle => 'Hari ini (estimasi)';

  @override
  String summaryMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count makanan',
      one: '1 makanan',
      zero: 'Belum ada makanan',
    );
    return '$_temp0';
  }

  @override
  String summaryMacrosPartial(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Makro dari $count dari $total makanan',
      one: 'Makro dari $count dari 1 makanan',
    );
    return '$_temp0';
  }

  @override
  String get summaryMacrosPartialHidden => 'Makro dari sebagian makanan';

  @override
  String summaryTarget(String kcal) {
    return 'Target Anda: $kcal kcal';
  }

  @override
  String get settingsLogSection => 'Catatan Anda';

  @override
  String get settingsHideNumbersTitle => 'Sembunyikan angka kalori';

  @override
  String get settingsHideNumbersSubtitle =>
      'Tampilkan makanan Anda tanpa kalori atau makro.';

  @override
  String get settingsSaveFailed =>
      'Tidak dapat menyimpan pengaturan. Coba lagi.';

  @override
  String get onboardingAgeTitle => 'Apakah Anda berusia 18 tahun ke atas?';

  @override
  String get onboardingAgeBody => 'SnapCal dibuat untuk orang dewasa.';

  @override
  String get onboardingYes => 'Ya, saya berusia 18 tahun ke atas';

  @override
  String get onboardingNo => 'Tidak';

  @override
  String get blockedTitle => 'SnapCal untuk orang dewasa';

  @override
  String get blockedBody =>
      'Terima kasih atas minat Anda. SnapCal hanya untuk orang berusia 18 tahun ke atas.';

  @override
  String get onboardingDisclaimerTitle => 'Sebelum memulai';

  @override
  String get onboardingUnderstand => 'Saya mengerti';

  @override
  String get onboardingTargetTitle => 'Target harian (opsional)';

  @override
  String get onboardingTargetBody =>
      'Anda dapat menetapkan target kalori harian, atau lewati langkah ini. Anda dapat mengubahnya kapan saja di Pengaturan.';

  @override
  String get onboardingSkip => 'Lewati';

  @override
  String get targetCustomHint => 'Angka Anda sendiri (kcal)';

  @override
  String get targetSave => 'Simpan target';

  @override
  String get targetInvalid => 'Masukkan bilangan bulat.';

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

    return 'Masukkan angka antara $minString dan $maxString.';
  }

  @override
  String get targetLowCautionTitle => 'Target ini sangat rendah';

  @override
  String targetLowCautionBody(int min) {
    final intl.NumberFormat minNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String minString = minNumberFormat.format(min);

    return 'Target di bawah $minString kcal per hari berada di bawah yang umumnya dianjurkan untuk orang dewasa. Bicaralah dengan tenaga kesehatan sebelum menggunakan target serendah ini. Apakah Anda tetap ingin menggunakannya?';
  }

  @override
  String get targetUseAnyway => 'Gunakan target ini';

  @override
  String get targetChange => 'Ubah';

  @override
  String get targetRemove => 'Hapus target';

  @override
  String get settingsTarget => 'Target harian';

  @override
  String get settingsTargetNone => 'Belum diatur';

  @override
  String get settingsDisclaimer => 'Bukan saran medis';

  @override
  String get settingsHelpResources => 'Bantuan dan sumber dukungan';

  @override
  String get settingsHelpResourcesSubtitle =>
      'Jika soal makanan atau makan terasa sulit, dukungan tersedia untuk Anda.';

  @override
  String get settingsHelpOpenFailed => 'Tidak dapat membuka tautan.';

  @override
  String get closeLabel => 'Tutup';

  @override
  String get historyTitle => 'Riwayat';

  @override
  String get historyPrevWeek => 'Minggu sebelumnya';

  @override
  String get historyNextWeek => 'Minggu berikutnya';

  @override
  String get historyChartTitle => 'Perkiraan per hari';

  @override
  String get historyChartNote =>
      'Setiap batang menandai titik tengah rentang perkiraan hari itu. Garis tipis menunjukkan seluruh rentang.';

  @override
  String historyBarShown(String day, String range) {
    return '$day: $range, perkiraan';
  }

  @override
  String historyBarMeals(String day) {
    return '$day: makanan tercatat';
  }

  @override
  String historyBarNone(String day) {
    return '$day: belum ada makanan';
  }

  @override
  String get favouritesTitle => 'Favorit';

  @override
  String get favouriteSave => 'Simpan sebagai favorit';

  @override
  String get favouriteSaved => 'Tersimpan di favorit';

  @override
  String get favouriteAddAgain => 'Tambahkan lagi';

  @override
  String get favouritesEmpty =>
      'Belum ada favorit. Simpan makanan sebagai favorit dari layarnya.';

  @override
  String get favouriteRemoveConfirmTitle => 'Hapus favorit ini?';

  @override
  String get favouriteRemoveConfirmBody =>
      'Makanan yang sudah ada di catatan Anda tetap tersimpan.';

  @override
  String favouritesFull(int max) {
    return 'Anda bisa menyimpan hingga $max favorit. Hapus satu untuk menambahkan yang lain.';
  }

  @override
  String get favouritesLoadFailed => 'Favorit Anda tidak dapat dimuat.';

  @override
  String get favouritesNewerVersion =>
      'Favorit Anda disimpan dengan versi SnapCal yang lebih baru. Perbarui aplikasi untuk melihatnya.';

  @override
  String get manualAdd => 'Tambah manual';

  @override
  String get manualTitle => 'Tambah makanan';

  @override
  String get manualLabel => 'Isian Anda';

  @override
  String get manualName => 'Nama makanan atau item';

  @override
  String get manualCalories => 'Kalori (kkal)';

  @override
  String get manualProtein => 'Protein (g, opsional)';

  @override
  String get manualCarbs => 'Karbohidrat (g, opsional)';

  @override
  String get manualFat => 'Lemak (g, opsional)';

  @override
  String get manualValue => 'Nilai atau batas bawah';

  @override
  String get manualHigh => 'Batas atas (opsional)';

  @override
  String get manualHint =>
      'Ketik satu angka, atau batas bawah dan batas atas. Hasilnya disimpan sebagai rentang.';

  @override
  String get manualNameRequired => 'Masukkan nama.';

  @override
  String get manualCaloriesRequired => 'Masukkan jumlah kalori.';

  @override
  String get manualNotNumber =>
      'Gunakan angka, paling banyak dua desimal dan tanpa pemisah ribuan.';

  @override
  String manualOutOfRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Masukkan angka dari 0 sampai $maxString.';
  }

  @override
  String get foodSearchTitle => 'Cari makanan';

  @override
  String get foodSearchHint => 'Nama makanan';

  @override
  String get foodSearchNoResult =>
      'Makanan tidak ditemukan. Coba nama lain, atau tambahkan sendiri.';

  @override
  String get foodSearchMore => 'Ketik lebih banyak untuk mempersempit daftar.';

  @override
  String get foodSearchLoadError => 'Daftar makanan tidak bisa dimuat.';

  @override
  String get foodSearchLanguageNote =>
      'Sebagian besar makanan tercantum dalam bahasa Inggris. Makanan umum juga punya nama dalam bahasa Anda.';

  @override
  String get foodNameEnglish => 'Bahasa Inggris';

  @override
  String get foodNamePortuguese => 'Bahasa Portugis';

  @override
  String get foodAmount => 'Jumlah';

  @override
  String foodGramsRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Masukkan angka dari 1 sampai $maxString.';
  }

  @override
  String foodUnitGrams(String unit, String grams) {
    return '$unit ($grams g)';
  }

  @override
  String get foodUnitTypical => 'Porsi umum';

  @override
  String get foodUnitCup => '1 cangkir';

  @override
  String get foodUnitTbsp => '1 sendok makan';

  @override
  String get foodUnitTsp => '1 sendok teh';

  @override
  String get foodUnitFloz => '1 ons cairan';

  @override
  String get foodUnitSmall => '1 ukuran kecil';

  @override
  String get foodUnitMedium => '1 ukuran sedang';

  @override
  String get foodUnitLarge => '1 ukuran besar';

  @override
  String get foodUnitPiece => '1 potong';

  @override
  String get foodUnitSlice => '1 iris';

  @override
  String get foodSourceCalculated => 'Dihitung dari resep umum';

  @override
  String get foodSourcesTitle => 'Sumber data makanan';

  @override
  String get foodSourcesNote =>
      'SnapCal menyingkat nama makanan, menerjemahkan sebagian, dan membulatkan nilai menjadi rentang. Lembaga-lembaga ini tidak mendukung atau mengesahkan aplikasi ini.';

  @override
  String get exportLogTitle => 'Ekspor catatan Anda (CSV)';

  @override
  String get exportLogSubtitle =>
      'Simpan makanan Anda beserta rentang estimasinya sebagai file. Anda memilih lokasinya.';

  @override
  String get exportLogSubtitleHidden =>
      'Simpan makanan Anda sebagai file, tanpa kalori atau makro. Anda memilih lokasinya.';

  @override
  String get exportLogEmpty => 'Belum ada makanan untuk diekspor.';

  @override
  String get exportLogDone => 'Catatan Anda telah disimpan sebagai file.';

  @override
  String get exportLogIncomplete =>
      'Catatan Anda telah disimpan sebagai file, tetapi sebagian makanan tidak dapat dibaca dan tidak ada di dalamnya.';

  @override
  String get exportLogNotSaved =>
      'File tidak dapat disimpan, atau tidak lengkap. Coba lagi.';

  @override
  String get csvDate => 'Tanggal';

  @override
  String get csvTimeUtc => 'Waktu makan (UTC)';

  @override
  String get csvMealId => 'ID catatan makan';

  @override
  String get csvConfidence => 'Tingkat keyakinan';

  @override
  String get csvEstimatedFrom => 'Sumber estimasi';

  @override
  String get csvFood => 'Makanan';

  @override
  String get csvPortion =>
      'Porsi (1 = sesuai estimasi, jumlah sudah memperhitungkan porsi ini)';

  @override
  String get csvWeight => 'Berat';

  @override
  String get csvCalories => 'Kalori';

  @override
  String csvLowEstimate(String name, String unit) {
    return '$name: estimasi rendah ($unit)';
  }

  @override
  String csvHighEstimate(String name, String unit) {
    return '$name: estimasi tinggi ($unit)';
  }
}
