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
      'Sua foto é enviada ao nosso servidor e ao Google Gemini para estimar a refeição. Nós não a armazenamos. O Google pode mantê-la por até 55 dias para verificar uso indevido.';

  @override
  String get mealPreviewTitle => 'Sua refeição';

  @override
  String get mealPhotoSemantics => 'Foto da refeição';

  @override
  String get capturePreparing => 'Preparando a foto…';

  @override
  String get captureUnreadable =>
      'Não foi possível ler esta foto. Tente outra.';

  @override
  String get captureCancel => 'Cancelar';

  @override
  String get captureTooLarge =>
      'Esta foto é grande demais para ser analisada. Tente outra.';

  @override
  String get estimateLabel => 'Estimativa';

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
  String get estimateCarbs => 'Carboidratos';

  @override
  String get estimateFat => 'Gorduras';

  @override
  String get estimateLoading => 'Estimando sua refeição…';

  @override
  String get estimateCancel => 'Cancelar';

  @override
  String get estimateErrorNetwork =>
      'Sem conexão. Verifique sua internet e tente novamente.';

  @override
  String get estimateErrorTimeout =>
      'Isto está demorando demais. Tente novamente.';

  @override
  String get estimateErrorNotFood =>
      'Não conseguimos reconhecer comida nesta foto. Tente uma foto mais nítida da sua refeição.';

  @override
  String get estimateErrorQuota => 'Você já usou as análises grátis de hoje.';

  @override
  String get estimateErrorQuotaServer =>
      'As análises grátis não estão disponíveis no momento. Tente novamente mais tarde. A entrada manual e os favoritos continuam funcionando.';

  @override
  String estimateProFairUse(int perDay, int perMonth) {
    return 'Por enquanto, você atingiu o limite de uso justo do Pro (até $perDay análises por dia e $perMonth por mês). Analise novamente mais tarde. A entrada manual e os favoritos continuam funcionando.';
  }

  @override
  String get estimateErrorVerify =>
      'Não foi possível verificar esta instalação, por isso a análise de fotos não está disponível. Instalar ou atualizar o SnapCal pelo Google Play pode ajudar. A entrada manual e os favoritos continuam funcionando.';

  @override
  String get estimateErrorServer =>
      'Algo deu errado do nosso lado. Tente novamente em instantes.';

  @override
  String get estimateErrorUnavailable =>
      'As estimativas não estão disponíveis nesta versão.';

  @override
  String get disclaimerShort =>
      'Apenas estimativas. Não é aconselhamento médico.';

  @override
  String get portionSmall => 'Pequena';

  @override
  String get portionRegular => 'Média';

  @override
  String get portionLarge => 'Grande';

  @override
  String get portionGrams => 'Definir gramas';

  @override
  String get portionGramsHint => 'Gramas deste item';

  @override
  String get itemRename => 'Renomear';

  @override
  String get itemRemove => 'Remover';

  @override
  String get estimateTotal => 'Total (estimativa)';

  @override
  String get confidenceLow =>
      'É difícil saber por esta foto, por isso a faixa é ampla.';

  @override
  String get disclaimerLong =>
      'O SnapCal mostra estimativas a partir de uma foto ou de uma tabela de alimentos. Elas podem estar erradas. O SnapCal não é aconselhamento médico e não diagnostica nem trata nenhuma condição. Converse com um profissional de saúde para receber orientação sobre sua alimentação.';

  @override
  String get editReset => 'Desfazer alterações';

  @override
  String get actionDone => 'Concluído';

  @override
  String get paywallTitle => 'SnapCal Pro';

  @override
  String get paywallSubtitle => 'Analise mais refeições todos os dias.';

  @override
  String paywallBenefitMoreScans(int perDay, int perMonth) {
    return 'Mais análises de refeições com IA: uso justo de até $perDay por dia e $perMonth por mês';
  }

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
      'Não foi possível concluir a compra. Tente novamente.';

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
  String get logSave => 'Salvar no registro';

  @override
  String get logSaved => 'Salvo no seu registro';

  @override
  String get logSaveChanges => 'Salvar alterações';

  @override
  String get logDelete => 'Excluir';

  @override
  String get logDeleteConfirmTitle => 'Excluir esta refeição?';

  @override
  String get logDeleteConfirmBody => 'Ela será removida do seu registro.';

  @override
  String logMoreItems(int count) {
    return '+$count mais';
  }

  @override
  String get logSaveFailed => 'Não foi possível salvar. Tente novamente.';

  @override
  String get logLoadFailed => 'Não foi possível carregar seu registro.';

  @override
  String get logEntryGone => 'Essa refeição não está mais no seu registro.';

  @override
  String get summaryTodayTitle => 'Hoje (estimativa)';

  @override
  String summaryMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count refeições',
      one: '1 refeição',
      zero: 'Nenhuma refeição ainda',
    );
    return '$_temp0';
  }

  @override
  String summaryMacrosPartial(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Macros de $count de $total refeições',
      one: 'Macros de $count de 1 refeição',
    );
    return '$_temp0';
  }

  @override
  String get summaryMacrosPartialHidden => 'Macros de algumas refeições';

  @override
  String summaryTarget(String kcal) {
    return 'Sua meta: $kcal kcal';
  }

  @override
  String get settingsLogSection => 'Seu registro';

  @override
  String get settingsHideNumbersTitle => 'Ocultar números de calorias';

  @override
  String get settingsHideNumbersSubtitle =>
      'Mostra suas refeições sem calorias nem macros.';

  @override
  String get settingsSaveFailed =>
      'Não foi possível salvar a configuração. Tente novamente.';

  @override
  String get onboardingAgeTitle => 'Você tem 18 anos ou mais?';

  @override
  String get onboardingAgeBody => 'O SnapCal foi feito para adultos.';

  @override
  String get onboardingYes => 'Sim, tenho 18 anos ou mais';

  @override
  String get onboardingNo => 'Não';

  @override
  String get blockedTitle => 'O SnapCal é para adultos';

  @override
  String get blockedBody =>
      'Agradecemos o seu interesse. O SnapCal é apenas para pessoas com 18 anos ou mais.';

  @override
  String get onboardingDisclaimerTitle => 'Antes de começar';

  @override
  String get onboardingUnderstand => 'Entendi';

  @override
  String get onboardingTargetTitle => 'Meta diária (opcional)';

  @override
  String get onboardingTargetBody =>
      'Você pode definir uma meta diária de calorias ou pular esta etapa. Você pode mudar isso quando quiser em Configurações.';

  @override
  String get onboardingSkip => 'Pular';

  @override
  String get targetCustomHint => 'Seu próprio número (kcal)';

  @override
  String get targetSave => 'Salvar meta';

  @override
  String get targetInvalid => 'Digite um número inteiro.';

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

    return 'Digite um número entre $minString e $maxString.';
  }

  @override
  String get targetLowCautionTitle => 'Esta meta é muito baixa';

  @override
  String targetLowCautionBody(int min) {
    final intl.NumberFormat minNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String minString = minNumberFormat.format(min);

    return 'Metas abaixo de $minString kcal por dia ficam abaixo do que geralmente é recomendado para adultos. Converse com um profissional de saúde antes de usar uma meta tão baixa. Você ainda quer usá-la?';
  }

  @override
  String get targetUseAnyway => 'Usar esta meta';

  @override
  String get targetChange => 'Alterar';

  @override
  String get targetRemove => 'Remover meta';

  @override
  String get settingsTarget => 'Meta diária';

  @override
  String get settingsTargetNone => 'Não definida';

  @override
  String get settingsDisclaimer => 'Não é aconselhamento médico';

  @override
  String get settingsHelpResources => 'Ajuda e recursos de apoio';

  @override
  String get settingsHelpResourcesSubtitle =>
      'Se comer ou a comida parecer difícil, há apoio disponível.';

  @override
  String get settingsHelpOpenFailed => 'Não foi possível abrir o link.';

  @override
  String get closeLabel => 'Fechar';

  @override
  String get historyTitle => 'Histórico';

  @override
  String get historyPrevWeek => 'Semana anterior';

  @override
  String get historyNextWeek => 'Próxima semana';

  @override
  String get historyChartTitle => 'Estimativas por dia';

  @override
  String get historyChartNote =>
      'Cada barra marca o ponto médio da faixa estimada daquele dia. A linha fina mostra a faixa completa.';

  @override
  String historyBarShown(String day, String range) {
    return '$day: $range, estimativa';
  }

  @override
  String historyBarMeals(String day) {
    return '$day: refeições registradas';
  }

  @override
  String historyBarNone(String day) {
    return '$day: sem refeições';
  }

  @override
  String get favouritesTitle => 'Favoritos';

  @override
  String get favouriteSave => 'Salvar como favorito';

  @override
  String get favouriteSaved => 'Salvo nos favoritos';

  @override
  String get favouriteAddAgain => 'Adicionar de novo';

  @override
  String get favouritesEmpty =>
      'Você ainda não tem favoritos. Salve uma refeição como favorita na tela dela.';

  @override
  String get favouriteRemoveConfirmTitle => 'Remover este favorito?';

  @override
  String get favouriteRemoveConfirmBody =>
      'As refeições que já estão no seu registro continuam lá.';

  @override
  String favouritesFull(int max) {
    return 'Você pode ter até $max favoritos. Remova um para adicionar outro.';
  }

  @override
  String get favouritesLoadFailed =>
      'Não foi possível carregar seus favoritos.';

  @override
  String get favouritesNewerVersion =>
      'Seus favoritos foram salvos com uma versão mais recente do SnapCal. Atualize o app para vê-los.';

  @override
  String get manualAdd => 'Adicionar manualmente';

  @override
  String get manualTitle => 'Adicionar uma refeição';

  @override
  String get manualLabel => 'Seu registro';

  @override
  String get manualName => 'Nome da refeição ou do item';

  @override
  String get manualCalories => 'Calorias (kcal)';

  @override
  String get manualProtein => 'Proteína (g, opcional)';

  @override
  String get manualCarbs => 'Carboidratos (g, opcional)';

  @override
  String get manualFat => 'Gordura (g, opcional)';

  @override
  String get manualValue => 'Valor ou mínimo';

  @override
  String get manualHigh => 'Máximo (opcional)';

  @override
  String get manualHint =>
      'Digite um número, ou um mínimo e um máximo. Ele é salvo como um intervalo.';

  @override
  String get manualNameRequired => 'Digite um nome.';

  @override
  String get manualCaloriesRequired => 'Digite as calorias.';

  @override
  String get manualNotNumber =>
      'Use apenas números, com no máximo duas casas decimais e sem separador de milhar.';

  @override
  String manualOutOfRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Digite um número de 0 a $maxString.';
  }

  @override
  String get foodSearchTitle => 'Buscar alimentos';

  @override
  String get foodSearchHint => 'Nome do alimento';

  @override
  String get foodSearchNoResult =>
      'Nenhum alimento encontrado. Tente outro nome ou adicione você.';

  @override
  String get foodSearchMore => 'Digite mais para reduzir a lista.';

  @override
  String get foodSearchLoadError =>
      'Não foi possível carregar a lista de alimentos.';

  @override
  String get foodSearchLanguageNote =>
      'A maioria dos alimentos está em inglês. Alimentos comuns também têm nome no seu idioma.';

  @override
  String get foodNameEnglish => 'Inglês';

  @override
  String get foodNamePortuguese => 'Português';

  @override
  String get foodAmount => 'Quantidade';

  @override
  String foodGramsRange(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Digite um número de 1 a $maxString.';
  }

  @override
  String foodUnitGrams(String unit, String grams) {
    return '$unit ($grams g)';
  }

  @override
  String get foodUnitTypical => 'Quantidade típica';

  @override
  String get foodUnitCup => '1 xícara';

  @override
  String get foodUnitTbsp => '1 colher de sopa';

  @override
  String get foodUnitTsp => '1 colher de chá';

  @override
  String get foodUnitFloz => '1 onça líquida';

  @override
  String get foodUnitSmall => '1 pequeno';

  @override
  String get foodUnitMedium => '1 médio';

  @override
  String get foodUnitLarge => '1 unidade grande';

  @override
  String get foodUnitPiece => '1 pedaço';

  @override
  String get foodUnitSlice => '1 fatia';

  @override
  String get foodSourceCalculated => 'Calculado a partir de uma receita comum';

  @override
  String get foodSourcesTitle => 'Fontes de dados de alimentos';

  @override
  String get foodSourcesNote =>
      'O SnapCal encurtou os nomes, traduziu alguns e arredondou os valores em faixas. Essas instituições não endossam o aplicativo.';

  @override
  String get exportLogTitle => 'Exportar seu registro (CSV)';

  @override
  String get exportLogSubtitle =>
      'Salve suas refeições e as faixas estimadas em um arquivo. Você escolhe onde.';

  @override
  String get exportLogSubtitleHidden =>
      'Salve suas refeições em um arquivo, sem calorias nem macros. Você escolhe onde.';

  @override
  String get exportLogEmpty => 'Ainda não há refeições para exportar.';

  @override
  String get exportLogDone => 'Seu registro foi salvo em um arquivo.';

  @override
  String get exportLogIncomplete =>
      'Seu registro foi salvo em um arquivo, mas algumas refeições não puderam ser lidas e não estão nele.';

  @override
  String get exportLogNotSaved =>
      'Não foi possível salvar o arquivo ou ele está incompleto. Tente novamente.';

  @override
  String get csvDate => 'Data';

  @override
  String get csvTimeUtc => 'Hora da refeição (UTC)';

  @override
  String get csvMealId => 'ID da refeição';

  @override
  String get csvConfidence => 'Confiança';

  @override
  String get csvEstimatedFrom => 'Origem da estimativa';

  @override
  String get csvFood => 'Alimento';

  @override
  String get csvPortion =>
      'Porção (1 = conforme a estimativa, as quantidades já a incluem)';

  @override
  String get csvWeight => 'Peso';

  @override
  String get csvCalories => 'Calorias';

  @override
  String csvLowEstimate(String name, String unit) {
    return '$name: estimativa baixa ($unit)';
  }

  @override
  String csvHighEstimate(String name, String unit) {
    return '$name: estimativa alta ($unit)';
  }
}
