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
  String get actionSettings => 'Configuración';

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
  String get homeTakePhoto => 'Tomar una foto';

  @override
  String get homeChooseFromGallery => 'Elegir de la galería';

  @override
  String get photoUploadNotice =>
      'Tu foto se envía a nuestro servidor y a Google Gemini para estimar la comida. Nosotros no la guardamos. Google puede conservarla hasta 55 días para detectar usos indebidos.';

  @override
  String get mealPreviewTitle => 'Tu comida';

  @override
  String get mealPhotoSemantics => 'Foto de la comida';

  @override
  String get capturePreparing => 'Preparando la foto…';

  @override
  String get captureUnreadable => 'No se pudo leer esta foto. Prueba con otra.';

  @override
  String get captureCancel => 'Cancelar';

  @override
  String get captureTooLarge =>
      'Esta foto es demasiado grande para escanearla. Prueba con otra.';

  @override
  String get estimateLabel => 'Estimación';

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
  String get estimateProtein => 'Proteínas';

  @override
  String get estimateCarbs => 'Carbohidratos';

  @override
  String get estimateFat => 'Grasas';

  @override
  String get estimateLoading => 'Estimando tu comida…';

  @override
  String get estimateCancel => 'Cancelar';

  @override
  String get estimateErrorNetwork =>
      'Sin conexión. Revisa tu internet e inténtalo de nuevo.';

  @override
  String get estimateErrorTimeout =>
      'Esto está tardando demasiado. Inténtalo de nuevo.';

  @override
  String get estimateErrorNotFood =>
      'No pudimos reconocer comida en esta foto. Prueba con una foto más clara de tu comida.';

  @override
  String get estimateErrorQuota => 'Ya usaste los escaneos gratis de hoy.';

  @override
  String get estimateErrorQuotaServer =>
      'Los escaneos gratis no están disponibles en este momento. Inténtalo más tarde. Puedes seguir usando la entrada manual y tus favoritos.';

  @override
  String estimateProFairUse(int perDay, int perMonth) {
    return 'Por ahora llegaste al límite de uso razonable de Pro (hasta $perDay escaneos al día y $perMonth al mes). Vuelve a escanear más tarde. Puedes seguir usando la entrada manual y tus favoritos.';
  }

  @override
  String get estimateErrorVerify =>
      'No se pudo verificar esta instalación, así que el escaneo de fotos no está disponible. Instalar o actualizar SnapCal desde Google Play puede ayudar. Puedes seguir usando la entrada manual y tus favoritos.';

  @override
  String get estimateErrorServer =>
      'Algo salió mal de nuestro lado. Inténtalo de nuevo en un momento.';

  @override
  String get estimateErrorUnavailable =>
      'Las estimaciones no están disponibles en esta versión.';

  @override
  String get disclaimerShort => 'Solo estimaciones. No es consejo médico.';

  @override
  String get portionSmall => 'Pequeña';

  @override
  String get portionRegular => 'Normal';

  @override
  String get portionLarge => 'Grande';

  @override
  String get portionGrams => 'Indicar gramos';

  @override
  String get portionGramsHint => 'Gramos de este alimento';

  @override
  String get itemRename => 'Cambiar nombre';

  @override
  String get itemRemove => 'Quitar';

  @override
  String get estimateTotal => 'Total (estimación)';

  @override
  String get confidenceLow =>
      'Es difícil saberlo con esta foto, por eso el rango es amplio.';

  @override
  String get disclaimerLong =>
      'SnapCal muestra estimaciones a partir de una foto o de una tabla de alimentos. Pueden ser incorrectas. SnapCal no es consejo médico y no diagnostica ni trata ninguna condición. Consulta a un profesional de la salud para recibir orientación sobre tu alimentación.';

  @override
  String get editReset => 'Deshacer cambios';

  @override
  String get actionDone => 'Listo';

  @override
  String get paywallTitle => 'SnapCal Pro';

  @override
  String get paywallSubtitle => 'Escanea más comidas cada día.';

  @override
  String paywallBenefitMoreScans(int perDay, int perMonth) {
    return 'Más escaneos de comidas con IA: uso razonable de hasta $perDay al día y $perMonth al mes';
  }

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
      'Tu pago se realizó correctamente, pero SnapCal Pro aún no está activo. Toca Restaurar compras para comprobar tu acceso o espera un momento y revisa Configuración.';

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
  String get settingsTitle => 'Configuración';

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
  String get logSave => 'Guardar en el registro';

  @override
  String get logSaved => 'Guardado en tu registro';

  @override
  String get logSaveChanges => 'Guardar cambios';

  @override
  String get logDelete => 'Eliminar';

  @override
  String get logDeleteConfirmTitle => '¿Eliminar esta comida?';

  @override
  String get logDeleteConfirmBody => 'Se quitará de tu registro.';

  @override
  String logMoreItems(int count) {
    return '+$count más';
  }

  @override
  String get logSaveFailed => 'No se pudo guardar. Inténtalo de nuevo.';

  @override
  String get logLoadFailed => 'No se pudo cargar tu registro.';

  @override
  String get logEntryGone => 'Esa comida ya no está en tu registro.';

  @override
  String get summaryTodayTitle => 'Hoy (estimación)';

  @override
  String summaryMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comidas',
      one: '1 comida',
      zero: 'Aún no hay comidas',
    );
    return '$_temp0';
  }

  @override
  String summaryMacrosPartial(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Macros de $count de $total comidas',
      one: 'Macros de $count de 1 comida',
    );
    return '$_temp0';
  }

  @override
  String get summaryMacrosPartialHidden => 'Macros de algunas comidas';

  @override
  String summaryTarget(String kcal) {
    return 'Tu objetivo: $kcal kcal';
  }

  @override
  String get settingsLogSection => 'Tu registro';

  @override
  String get settingsHideNumbersTitle => 'Ocultar números de calorías';

  @override
  String get settingsHideNumbersSubtitle =>
      'Muestra tus comidas sin calorías ni macros.';

  @override
  String get settingsSaveFailed =>
      'No se pudo guardar el ajuste. Inténtalo de nuevo.';

  @override
  String get onboardingAgeTitle => '¿Tienes 18 años o más?';

  @override
  String get onboardingAgeBody => 'SnapCal está hecha para personas adultas.';

  @override
  String get onboardingYes => 'Sí, tengo 18 años o más';

  @override
  String get onboardingNo => 'No';

  @override
  String get blockedTitle => 'SnapCal es para personas adultas';

  @override
  String get blockedBody =>
      'Gracias por tu interés. SnapCal es solo para personas de 18 años o más.';

  @override
  String get onboardingDisclaimerTitle => 'Antes de empezar';

  @override
  String get onboardingUnderstand => 'Entiendo';

  @override
  String get onboardingTargetTitle => 'Objetivo diario (opcional)';

  @override
  String get onboardingTargetBody =>
      'Puedes fijar un objetivo diario de calorías u omitir este paso. Puedes cambiarlo cuando quieras en Configuración.';

  @override
  String get onboardingSkip => 'Omitir';

  @override
  String get targetCustomHint => 'Tu propio número (kcal)';

  @override
  String get targetSave => 'Guardar objetivo';

  @override
  String get targetInvalid => 'Ingresa un número entero.';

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

    return 'Ingresa un número entre $minString y $maxString.';
  }

  @override
  String get targetLowCautionTitle => 'Este objetivo es muy bajo';

  @override
  String targetLowCautionBody(int min) {
    final intl.NumberFormat minNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String minString = minNumberFormat.format(min);

    return 'Los objetivos por debajo de $minString kcal al día están por debajo de lo que generalmente se recomienda para personas adultas. Habla con un profesional de la salud antes de usar un objetivo tan bajo. ¿Aun así quieres usarlo?';
  }

  @override
  String get targetUseAnyway => 'Usar este objetivo';

  @override
  String get targetChange => 'Cambiarlo';

  @override
  String get targetRemove => 'Quitar objetivo';

  @override
  String get settingsTarget => 'Objetivo diario';

  @override
  String get settingsTargetNone => 'Sin definir';

  @override
  String get settingsDisclaimer => 'No es consejo médico';

  @override
  String get settingsHelpResources => 'Ayuda y recursos de apoyo';

  @override
  String get settingsHelpResourcesSubtitle =>
      'Si la comida o el comer se siente difícil, hay apoyo disponible.';

  @override
  String get settingsHelpOpenFailed => 'No se pudo abrir el enlace.';

  @override
  String get closeLabel => 'Cerrar';

  @override
  String get historyTitle => 'Historial';

  @override
  String get historyPrevWeek => 'Semana anterior';

  @override
  String get historyNextWeek => 'Semana siguiente';

  @override
  String get historyChartTitle => 'Estimaciones por día';

  @override
  String get historyChartNote =>
      'Cada barra marca el punto medio del rango estimado de ese día. La línea fina muestra el rango completo.';

  @override
  String historyBarShown(String day, String range) {
    return '$day: $range, estimación';
  }

  @override
  String historyBarMeals(String day) {
    return '$day: comidas registradas';
  }

  @override
  String historyBarNone(String day) {
    return '$day: sin comidas';
  }

  @override
  String get favouritesTitle => 'Favoritos';

  @override
  String get favouriteSave => 'Guardar como favorito';

  @override
  String get favouriteSaved => 'Guardado en favoritos';

  @override
  String get favouriteAddAgain => 'Agregar de nuevo';

  @override
  String get favouritesEmpty =>
      'Todavía no tienes favoritos. Guarda una comida como favorita desde su pantalla.';

  @override
  String get favouriteRemoveConfirmTitle => '¿Quitar este favorito?';

  @override
  String get favouriteRemoveConfirmBody =>
      'Las comidas que ya están en tu registro se conservan.';

  @override
  String favouritesFull(int max) {
    return 'Puedes tener hasta $max favoritos. Quita uno para agregar otro.';
  }

  @override
  String get favouritesLoadFailed => 'No se pudieron cargar tus favoritos.';

  @override
  String get favouritesNewerVersion =>
      'Tus favoritos se guardaron con una versión más reciente de SnapCal. Actualiza la app para verlos.';

  @override
  String get manualAdd => 'Agregar a mano';

  @override
  String get manualTitle => 'Agregar una comida';

  @override
  String get manualLabel => 'Tu registro';

  @override
  String get manualName => 'Nombre de la comida o alimento';

  @override
  String get manualCalories => 'Calorías (kcal)';

  @override
  String get manualProtein => 'Proteína (g, opcional)';

  @override
  String get manualCarbs => 'Carbohidratos (g, opcional)';

  @override
  String get manualFat => 'Grasa (g, opcional)';

  @override
  String get manualValue => 'Valor o mínimo';

  @override
  String get manualHigh => 'Máximo (opcional)';

  @override
  String get manualHint =>
      'Escribe un número, o un mínimo y un máximo. Se guarda como un rango.';

  @override
  String get manualNameRequired => 'Escribe un nombre.';

  @override
  String get manualCaloriesRequired => 'Escribe las calorías.';

  @override
  String get manualNotNumber =>
      'Usa solo números, con dos decimales como máximo y sin separador de miles.';

  @override
  String manualOutOfRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Escribe un número de 0 a $maxString.';
  }

  @override
  String get foodSearchTitle => 'Buscar alimentos';

  @override
  String get foodSearchHint => 'Nombre del alimento';

  @override
  String get foodSearchNoResult =>
      'No se encontró ningún alimento. Prueba otro nombre o añádelo tú.';

  @override
  String get foodSearchMore => 'Escribe más para acortar la lista.';

  @override
  String get foodSearchLoadError => 'No se pudo cargar la lista de alimentos.';

  @override
  String get foodSearchLanguageNote =>
      'La mayoría de los alimentos están en inglés. Los alimentos comunes también tienen nombre en tu idioma.';

  @override
  String get foodNameEnglish => 'Inglés';

  @override
  String get foodNamePortuguese => 'Portugués';

  @override
  String get foodAmount => 'Cantidad';

  @override
  String foodGramsRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Introduce un número del 1 al $maxString.';
  }

  @override
  String foodUnitGrams(String unit, String grams) {
    return '$unit ($grams g)';
  }

  @override
  String get foodUnitTypical => 'Cantidad habitual';

  @override
  String get foodUnitCup => '1 taza';

  @override
  String get foodUnitTbsp => '1 cucharada';

  @override
  String get foodUnitTsp => '1 cucharadita';

  @override
  String get foodUnitFloz => '1 onza líquida';

  @override
  String get foodUnitSmall => '1 pequeño';

  @override
  String get foodUnitMedium => '1 mediano';

  @override
  String get foodUnitLarge => '1 grande';

  @override
  String get foodUnitPiece => '1 pieza';

  @override
  String get foodUnitSlice => '1 rebanada';

  @override
  String get foodSourceCalculated =>
      'Calculado a partir de una receta habitual';

  @override
  String get foodSourcesTitle => 'Fuentes de datos de alimentos';

  @override
  String get foodSourcesNote =>
      'SnapCal acortó los nombres, tradujo algunos y redondeó los valores en rangos. Estas instituciones no respaldan la aplicación.';

  @override
  String get exportLogTitle => 'Exportar tu registro (CSV)';

  @override
  String get exportLogSubtitle =>
      'Guarda tus comidas y sus rangos estimados en un archivo. Tú eliges dónde.';

  @override
  String get exportLogSubtitleHidden =>
      'Guarda tus comidas en un archivo, sin calorías ni macros. Tú eliges dónde.';

  @override
  String get exportLogEmpty => 'Aún no hay comidas para exportar.';

  @override
  String get exportLogDone => 'Tu registro se guardó en un archivo.';

  @override
  String get exportLogIncomplete =>
      'Tu registro se guardó en un archivo, pero algunas comidas no se pudieron leer y no están incluidas.';

  @override
  String get exportLogNotSaved =>
      'No se pudo guardar el archivo o está incompleto. Inténtalo de nuevo.';

  @override
  String get csvDate => 'Fecha';

  @override
  String get csvTimeUtc => 'Hora de la comida (UTC)';

  @override
  String get csvMealId => 'ID de la comida';

  @override
  String get csvConfidence => 'Confianza';

  @override
  String get csvEstimatedFrom => 'Origen de la estimación';

  @override
  String get csvFood => 'Alimento';

  @override
  String get csvPortion =>
      'Porción (1 = según la estimación, las cantidades ya la incluyen)';

  @override
  String get csvWeight => 'Peso';

  @override
  String get csvCalories => 'Calorías';

  @override
  String csvLowEstimate(String name, String unit) {
    return '$name: estimación baja ($unit)';
  }

  @override
  String csvHighEstimate(String name, String unit) {
    return '$name: estimación alta ($unit)';
  }
}
