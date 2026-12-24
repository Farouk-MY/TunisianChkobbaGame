// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tunisian Arabic (`aeb`).
class AppLocalizationsAeb extends AppLocalizations {
  AppLocalizationsAeb([String locale = 'aeb']) : super(locale);

  @override
  String get appTitle => 'شكبة التونسية';

  @override
  String get brandName => 'شكبة';

  @override
  String get traditionalGameBadge => 'لعبة تونسية أصيلة';

  @override
  String get loadingShufflingCards => 'نخلّطو الكارطة...';

  @override
  String get loadingPreparingTable => 'نحضّرو الطاولة...';

  @override
  String get loadingWelcome => 'مرحبا بيك في الشكبة!';

  @override
  String get loginContinueGoogle => 'Google';

  @override
  String get loginOr => 'ولاّ';

  @override
  String get loginContinueGuest => 'كمّل كضيف';

  @override
  String get loginByContinuing => 'كي تكمّل، راك موافق على';

  @override
  String get loginTerms => 'الشروط';

  @override
  String get loginAnd => ' و ';

  @override
  String get loginPrivacy => 'سياسة الخصوصية';

  @override
  String get loginGoogleCancelled => 'تبطّلت كونيكسيون Google.';

  @override
  String loginConnectionError(String error) {
    return 'غلطة في الكونيكسيون: $error';
  }

  @override
  String get loginConnecting => 'قاعد يتصّل...';

  @override
  String get loginWithEmailButton => 'إيميل ومودباس';

  @override
  String get loginEmailTitle => 'دخول بالإيميل';

  @override
  String get loginRegisterTitle => 'اعمل حساب جديد';

  @override
  String get loginEmailHint => 'الإيميل متاعك';

  @override
  String get loginPasswordHint => 'كلمة السر (6 حروف على الأقل)';

  @override
  String get loginDisplayNameHint => 'اسمك في اللعبة';

  @override
  String get loginSubmitSignIn => 'ادخل';

  @override
  String get loginSubmitSignUp => 'سجّل حساب';

  @override
  String get loginSwitchToSignUp => 'ما عندكش حساب؟ اعمل واحد توا';

  @override
  String get loginSwitchToSignIn => 'عندك حساب؟ ادخل من هنا';

  @override
  String get loginUpgradeGuestBanner =>
      'اربط حساب الضيف متاعك باش تحفظ الإحصائيات والفلوس والصحاب أونلاين.';

  @override
  String get authErrDeveloperConfig =>
      'إعدادات Google Sign-In موش كاملة (SHA-1 / OAuth).';

  @override
  String get authErrNetwork =>
      'مشكل متاع أنترنت ولاّ سيرفر. ثبّت في الكونيكسيون.';

  @override
  String get authErrPlayServices =>
      'Google Play Services ما يخدمش على التليفون هذا.';

  @override
  String get authErrInvalidCredentials => 'الإيميل ولاّ كلمة السر غالطة.';

  @override
  String get homeGameModes => 'أنواع اللعب';

  @override
  String get homeQuickPlayTitle => 'طرح سريع';

  @override
  String get homeQuickPlaySubtitle => '1 ضد 1 ولاّ 2 ضد 2 • ذكاء اصطناعي';

  @override
  String get homeMultiplayerTitle => 'أونلاين';

  @override
  String get homeMultiplayerSubtitle => 'مع العباد';

  @override
  String get homeTutorialTitle => 'تعلّم';

  @override
  String get homeTutorialSubtitle => 'كيفاش تلعب';

  @override
  String get homeRulesTitle => 'القوانين';

  @override
  String get homeRulesSubtitle => 'الدليل الرسمي';

  @override
  String get homeComingSoon => 'قريب';

  @override
  String get homeMyProfile => 'بروفيلي';

  @override
  String homeEloLevelBadge(int elo, int level) {
    return '⚡ $elo ELO · مستوى $level';
  }

  @override
  String get homeStatMatches => 'طروحات';

  @override
  String get homeStatWins => 'ربح';

  @override
  String get homeStatBest => 'أحسن سكور';

  @override
  String get homeStatChkobbas => 'شكوبات';

  @override
  String get homeActionLeaderboard => 'الترتيب';

  @override
  String get homeActionHistory => 'الأرشيف';

  @override
  String get homeActionSettings => 'الإعدادات';

  @override
  String get homeActionHelp => 'مساعدة';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsSectionAudioVoice => 'الصوت والكلام';

  @override
  String get settingsBackgroundMusic => 'موسيقى الخلفية';

  @override
  String get settingsBackgroundMusicSubtitle => 'موسيقى اللعب';

  @override
  String get settingsMusicVolume => 'صوت الموسيقى';

  @override
  String get settingsSoundEffects => 'أصوات الكارطة';

  @override
  String get settingsSoundEffectsSubtitle => 'حسّ الكارطة والأكسيون';

  @override
  String get settingsEffectsVolume => 'صوت المؤثرات';

  @override
  String get settingsVoiceChkobbaHaya => 'صوت الشكبة والحيّة';

  @override
  String get settingsVoiceMale => '♂ راجل';

  @override
  String get settingsVoiceFemale => '♀ مرا';

  @override
  String get settingsVibration => 'الاهتزاز';

  @override
  String get settingsVibrationSubtitle => 'فيبراسيون كي تلعب';

  @override
  String get settingsSectionAppearance => 'المظهر';

  @override
  String get settingsThemeTitle => 'الثيم';

  @override
  String get settingsThemeRed => 'أحمر كلاسيك';

  @override
  String get settingsThemeWhite => 'أبيض سامبل';

  @override
  String get settingsLanguageTitle => 'اللغة';

  @override
  String get settingsLanguageSubtitle => 'اختار لغة الأبليكاسيون';

  @override
  String get languageNameEn => 'English';

  @override
  String get languageNameFr => 'Français';

  @override
  String get languageNameAeb => 'تونسي';

  @override
  String get settingsSectionAccount => 'الحساب';

  @override
  String get settingsAnonymousAccount => 'حساب ضيف';

  @override
  String get settingsLogoutButton => 'اخرج من الحساب';

  @override
  String get settingsLogoutDialogTitle => 'خروج';

  @override
  String get settingsLogoutDialogBody => 'متأكد تحب تخرج من حسابك؟';

  @override
  String get settingsLogoutConfirm => 'اخرج';

  @override
  String get settingsSectionGame => 'اللعب';

  @override
  String get settingsTurnTimer => 'الكرونو متاع الدور';

  @override
  String get settingsTurnTimerSubtitle => 'وقت محدود لكل دور';

  @override
  String get settingsTimerDuration => 'مدة الكرونو';

  @override
  String settingsTimerSeconds(int seconds) {
    return '$secondsث';
  }

  @override
  String get settingsDefaultAiDifficulty => 'مستوى الذكاء الاصطناعي';

  @override
  String get settingsDifficultyEasy => 'ساهل';

  @override
  String get settingsDifficultyMedium => 'متوسط';

  @override
  String get settingsDifficultyHard => 'قوي';

  @override
  String get settingsDifficultyExpert => 'معلم';

  @override
  String get settingsAiPersonality => 'طبع الذكاء الاصطناعي';

  @override
  String get personalityCalm => 'هادي';

  @override
  String get personalityCompetitive => 'متحدّي';

  @override
  String get personalityConfident => 'واثق';

  @override
  String get personalityPlayful => 'فدلكي';

  @override
  String get personalityRespectful => 'محترم';

  @override
  String get settingsReactionsEnabled => 'التفاعل بالماسكوت';

  @override
  String get settingsReactionsSubtitle => 'ورّي أنيماسيون الماسكوت 3D في اللعب';

  @override
  String get settingsMascotChoice => 'الماسكوت متاعي';

  @override
  String get settingsMascotKing => 'راي (King)';

  @override
  String get settingsMascotQueen => 'موجيرة (Queen)';

  @override
  String get settingsReducedMotion => 'تخفيف الحركة';

  @override
  String get settingsReducedMotionSubtitle =>
      'ورّي رموز ثابتة وهادية بلاش حركة برشا';

  @override
  String get settingsChatMute => 'سكّت التشات أونلاين';

  @override
  String get settingsChatMuteSubtitle => 'خبّي مساجات التشات وقت اللعب';

  @override
  String get settingsSectionData => 'البيانات';

  @override
  String get settingsResetStats => 'فسّخ الإحصائيات';

  @override
  String get settingsResetStatsSubtitle =>
      'نحّي تاريخ الطروحات ورجّع الكل لصفر';

  @override
  String get settingsResetDialogTitle => 'تفسّخ الكل؟';

  @override
  String get settingsResetDialogBody =>
      'كل الإحصائيات وتاريخ الطروحات متاعك باش يتفسخو وما تنجمش ترجّعهم.';

  @override
  String get settingsStatsResetDone => 'تفسّخت الإحصائيات';

  @override
  String get settingsSectionAbout => 'على التطبيق';

  @override
  String get settingsVersionLabel => 'النسخة';

  @override
  String get settingsDeveloperLabel => 'المطوّر';

  @override
  String get commonCancel => 'بطّل';

  @override
  String get commonConfirm => 'أكّد';

  @override
  String get commonDelete => 'فسّخ';

  @override
  String get commonRetry => 'عاود جرّب';

  @override
  String get commonLoading => 'قاعد يحمّل...';

  @override
  String get commonPlayNow => 'العب توا';

  @override
  String get commonClose => 'سكّر';

  @override
  String get commonRefresh => 'جدّد';

  @override
  String get commonEdit => 'بدّل';

  @override
  String get commonSave => 'احفظ';

  @override
  String commonErrorMessage(String error) {
    return 'غلطة: $error';
  }

  @override
  String get termGame => 'لعبة';

  @override
  String get termMatch => 'طرح';

  @override
  String get termPlayer => 'لاعب';

  @override
  String get termOpponent => 'الخصم';

  @override
  String get termScore => 'السكور';

  @override
  String get termTargetScore => 'سكور الربح';

  @override
  String get termRound => 'دور';

  @override
  String get termCapture => 'مأكلة';

  @override
  String get termChkobba => 'شكبة';

  @override
  String get termCards => 'الكارطة';

  @override
  String get termDinari => 'الديناري';

  @override
  String get termBermila => 'البرميلة';

  @override
  String get termElHaya => 'الحيّة (سبعة ديناري)';

  @override
  String get termCoins => 'فلوس اللعب';

  @override
  String get termStake => 'الرهان';

  @override
  String get termWallet => 'البزطام';

  @override
  String get termFriends => 'الصحاب';

  @override
  String get termInvitations => 'الدعوات';

  @override
  String get termNotifications => 'الإشعارات';

  @override
  String get termChat => 'التشات';

  @override
  String get termEmojiReactions => 'الإيموجي والتفاعل';

  @override
  String get termLosses => 'خسارة';

  @override
  String get termDraws => 'تعادل';

  @override
  String get termStatistics => 'الإحصائيات';

  @override
  String get termMatchHistory => 'أرشيف الطروحات';

  @override
  String get termAiOpponent => 'منافس الذكاء الاصطناعي';

  @override
  String get termAiReaction => 'تفاعل الذكاء الاصطناعي';

  @override
  String get termVictory => 'ربحت';

  @override
  String get termDefeat => 'خسرت';

  @override
  String get termRematch => 'عاود طرح';

  @override
  String get termDisconnect => 'تقصّت الكونيكسيون';

  @override
  String get termReconnection => 'قاعد يرجع الكونيكسيون...';

  @override
  String get reactionCelebration => 'صحّة!';

  @override
  String get reactionSurprise => 'يا لطيف!';

  @override
  String get reactionThinking => 'نخمّم...';

  @override
  String get reactionRespect => 'يعطيك الصحّة!';

  @override
  String get reactionApplause => 'برافو!';

  @override
  String get reactionDisappointed => 'آه خسارة!';

  @override
  String get reactionLaughing => 'هههه!';

  @override
  String get reactionCrying => 'يا حسرة!';

  @override
  String get reactionAngry => 'غشّشتني!';

  @override
  String get reactionPickerTitle => 'ابعث تفاعل الماسكوت';

  @override
  String reactionCooldownHint(int seconds) {
    return 'استنّى $secondsث';
  }

  @override
  String get liveScoreHudTitle => 'السكور المباشر';

  @override
  String hudRoundShort(int round) {
    return 'د$round';
  }

  @override
  String hudRoundLabel(int round) {
    return 'الدور $round';
  }

  @override
  String hudTargetScore(int score) {
    return 'الهدف $score';
  }

  @override
  String get hudConfirmedScoreLabel => 'سكور الطرح المؤكّد';

  @override
  String get hudRoundBreakdownTitle => 'تفاصيل الدور الحالي';

  @override
  String get hudStatusConfirmed => 'مؤكّد';

  @override
  String get hudStatusProvisional => 'مؤقّت (يتحسب في آخر الدور)';

  @override
  String get hudPreviousRoundsTitle => 'الأدوار الفايتة';

  @override
  String get categoryCarta => 'الكارطة';

  @override
  String get categoryDinari => 'الديناري (♦)';

  @override
  String get categorySevenDiamonds => 'الحيّة (7♦)';

  @override
  String get categoryBermila => 'البرميلة (7 و 6)';

  @override
  String get categoryChkobba => 'الشكبة';

  @override
  String get statisticsTitle => 'الإحصائيات متاعي';

  @override
  String get statisticsEmptyTitle => 'مازال ما فمّاش طروحات مسجّلة';

  @override
  String get statisticsEmptySubtitle =>
      'العب طرح أوفلاين ولاّ أونلاين باش تبع ربحك وشكوباتك.';

  @override
  String get statisticsRecentMatches => 'آخر الطروحات';

  @override
  String get statsFilterAll => 'الكل';

  @override
  String get statsFilterOffline => 'أوفلاين';

  @override
  String get statsFilterOnline => 'أونلاين';

  @override
  String get statsLoadMore => 'زيد ورّي';

  @override
  String get statsMatchesPlayed => 'الطروحات';

  @override
  String get statsWinRate => 'نسبة الربح';

  @override
  String get statsWinsLossesDraws => 'ر / خ / ت';

  @override
  String get statsStreaks => 'سلسلة (أحسن)';

  @override
  String get statsTotalChkobbas => 'شكوبات';

  @override
  String get statsHighScore => 'أعلى سكور';

  @override
  String get statsTotalCards => 'مأكلة';

  @override
  String get statsPlayTime => 'وقت اللعب';

  @override
  String get statsScoringBreakdownTitle => 'تفاصيل النقاط';

  @override
  String get statsRoundsPlayed => 'الأدوار';

  @override
  String get statsAbandoned => 'طروحات متروكة';

  @override
  String get statsModeComparisonTitle => 'مقارنة اللعب ومستوى الـ IA';

  @override
  String get walletTitle => 'البزطام الافتراضي';

  @override
  String get walletVirtualOnlyNotice =>
      'فلوس لعب افتراضية برك — ما تتبدّلش بفلوس حقيقية.';

  @override
  String get walletTotalCoins => 'الكل';

  @override
  String get walletAvailableCoins => 'متاح';

  @override
  String get walletReservedCoins => 'محجوز في طرح';

  @override
  String walletDailyRewardTitle(int amount) {
    return 'هديّة اليوم (+$amount قطعة)';
  }

  @override
  String get walletDailyClaimNow => 'خوذ هديّة اليوم';

  @override
  String get walletDailyClaimedNext => 'خذيت هديّة اليوم • ارجع غدوة (UTC)';

  @override
  String get walletTransactionsTitle => 'سجلّ الفلوس';

  @override
  String get walletEmptyTransactions => 'ما فمّاش حركات متاع فلوس لتوّا.';

  @override
  String get stakeFree => 'بلاش';

  @override
  String stakeCoinsLabel(int coins) {
    return '$coins قطعة';
  }

  @override
  String get friendsTitle => 'الصحاب والدعوات';

  @override
  String get friendsMyCodeLabel => 'كود الصداقة متاعي';

  @override
  String get friendsCodeCopied => 'تنْسخ كود الصداقة!';

  @override
  String get friendsSearchHint => 'لوّج بالكود (CHK-...) ولاّ بالاسم';

  @override
  String get friendsTabList => 'الصحاب';

  @override
  String get friendsTabRequests => 'الطلبات';

  @override
  String get friendsTabBlocked => 'المبلوكيين';

  @override
  String get friendsEmptyList => 'ما عندكش صحاب لتوّا. لوّج بالكود وابعث طلب!';

  @override
  String get friendsSendRequest => 'زيد صاحب';

  @override
  String get friendsAccept => 'اقبل';

  @override
  String get friendsDecline => 'ارفض';

  @override
  String get friendsCancel => 'بطّل';

  @override
  String get friendsRemove => 'نحّي';

  @override
  String get friendsBlock => 'بلوكي';

  @override
  String get friendsUnblock => 'نحّي البلوك';

  @override
  String get friendsInviteMatch => 'اعزم لطرح';

  @override
  String get notificationsTitle => 'الإشعارات';

  @override
  String get notificationsEmpty => 'ما فمّاش إشعارات جديدة.';

  @override
  String get notificationsMarkAllRead => 'اقرا الكل';

  @override
  String get notifFriendRequestTitle => 'طلب صداقة جديد';

  @override
  String notifFriendRequestBody(String name) {
    return '$name بعثلك طلب صداقة.';
  }

  @override
  String get notifFriendAcceptedTitle => 'تقْبل طلب الصداقة';

  @override
  String notifFriendAcceptedBody(String name) {
    return '$name ولاّ صاحبك توا.';
  }

  @override
  String get notifMatchInviteTitle => 'دعوة لطرح شكبة';

  @override
  String notifMatchInviteBody(String name, String mode, int target) {
    return '$name عزمك ($mode، $target نقطة).';
  }

  @override
  String get pushUnconfiguredNotice =>
      'الإشعارات في الخلفية تستحق ملف Firebase google-services.json؛ التنبيهات المباشرة في التطبيق تخدم.';

  @override
  String get chatTitle => 'تشات الطرح';

  @override
  String get chatInputHint => 'اكتب مساج (240 حرف ماكس)...';

  @override
  String get chatEmpty =>
      'ما فمّاش مساجات. التشات يتفسّخ أوتوماتيك كي يوفى الطرح.';

  @override
  String get chatMutedBanner => 'التشات مسكّت في الإعدادات.';

  @override
  String get chatSendError => 'ما نجّمش نبعث المساج توا.';

  @override
  String get setupTitle => 'طرح جديد';

  @override
  String get setupSubtitle => 'شكبة تونسية أصيلة';

  @override
  String get setupModeLabel => 'النوع';

  @override
  String get setupMode1v1 => '1 ضد 1';

  @override
  String get setupMode2v2 => '2 ضد 2';

  @override
  String get setupPlayerLabel => 'اللاعب';

  @override
  String get setupPlayerHint => 'اسمك';

  @override
  String get setupTimerLabel => 'الكرونو';

  @override
  String get setupTimerOff => 'بلاش';

  @override
  String get setupTargetLabel => 'سكور الربح';

  @override
  String get setupDifficultyLabel => 'مستوى الـ IA';

  @override
  String get setupStartButton => 'العب';

  @override
  String get gameYourTurn => 'دورك';

  @override
  String get gameOpponentTurn => 'دور الخصم';

  @override
  String get gamePartnerLabel => 'شريكك';

  @override
  String get gameExitTitle => 'تحب تخرج من الطرح؟';

  @override
  String get gameExitBody =>
      'الطرح الحالي باش ياقف والكرونو والذكاء الاصطناعي باش يتسكّرو.';

  @override
  String get gameContinueButton => 'كمّل';

  @override
  String get gameLeaveButton => 'اخرج';

  @override
  String get gameNextRoundButton => 'الدور الجاي';

  @override
  String get gamePlayAgainButton => 'عاود العب';

  @override
  String get gameBackHomeButton => 'الرئيسية';

  @override
  String get gameOpponentLeftTitle => 'الخصم خرج';

  @override
  String get gameOpponentLeftBody =>
      'الخصم خرج ولاّ فات الوقت متاعو. الربح ليك!';

  @override
  String get gameReconnectingBanner => 'قاعد يرجع الكونيكسيون مع السيرفر...';

  @override
  String get gameRematchWaiting => 'نستنّاو في الخصم...';

  @override
  String get gameWaitingRoomTitle => 'قاعة الانتظار أونلاين';

  @override
  String get gameWaitingShareCode => 'بارطاجي الكود هذا:';

  @override
  String get gameQuickMatch => 'طرح سريع';

  @override
  String get gameCreateRoom => 'اعمل صالة';

  @override
  String get gameJoinRoom => 'ادخل بكود';

  @override
  String get gameEnterCodeHint => 'اكتب الكود (6 حروف)';

  @override
  String get profileTitle => 'بروفيلي';

  @override
  String get profileViewStatsButton => 'شوف كل الإحصائيات';

  @override
  String get historyEmptyTitle => 'ما لعبت حتى طرح';

  @override
  String get historyEmptySubtitle => 'ابدا طرح سريع باش تعمل أرشيف!';

  @override
  String get leaderboardTitle => 'الترتيب';

  @override
  String get leaderboardLoadError => 'ما نجّمش نحمّل الترتيب.';

  @override
  String get leaderboardMeTag => 'أنا';

  @override
  String get rulesGoalTitle => 'الهدف متاع اللعبة';

  @override
  String get rulesGoalBody =>
      'لازم توصل لسكور الربح (11، 21 ولاّ 31 نقطة) بفارق نقطتين على الأقل كي تاكل الكارطة من الطاولة.';

  @override
  String get rulesDeckTitle => 'بوّتة 40 كارطة';

  @override
  String get rulesDeckBody =>
      'فيها 40 كارطة فرنسية (كوبة ♥، ديناري ♦، تريفل ♣، بيك ♠):\n• الآص (As) = 1\n• من 2 لـ 7 = نفس العدد\n• الموجيرة (Dame / Q) = 8\n• الكاول (Valet / J) = 9\n• الراي (Roi / K) = 10';

  @override
  String get rulesPlayTitle => 'كيفاش تلعب';

  @override
  String get rulesPlayBody =>
      '1. كل لاعب ياخو 3 كوارط و 4 على الطاولة.\n2. كان فما كارطة قدّ كارطتك بالضبط، المأكلة الفردية ديما أولى من الجمع.\n3. كان ما فماش، تاكل زوج كوارط ولاّ أكثر مجموعهم يساوي كارطتك.\n4. تطرح كارطتك كان كي ما تنجم تاكل شي.';

  @override
  String get rulesChkobbaTitle => 'شكوبة !';

  @override
  String get rulesChkobbaBody =>
      'كي تفرّغ الطاولة الكل بمأكلة وحدة، تربح +1 نقطة شكوبة! ملاحظة: آخر كارطة في الدور ما تتحسبش شكوبة.';

  @override
  String get rulesScoringTitle => 'حساب النقاط الرسمي';

  @override
  String get rulesScoringBody =>
      '• الكارطة (أكثر كوارط، 21+) : +1 ن\n• الديناري (أكثر ديناري، 6+) : +1 ن\n• الحيّة (سبعة ديناري 7♦) : +1 ن\n• البرميلة (أكثر سبعات، والتعادل بالستّات) : +1 ن\n• كل شكوبة : +1 ن';

  @override
  String get rulesVictoryTitle => 'ربح الطرح';

  @override
  String get rulesVictoryBody =>
      'أوّل لاعب ولاّ فريق (2 ضد 2) يوصل للسكور المطلوب (11، 21 ولاّ 31) بفرق 2 نقاط يربح الطرح!';

  @override
  String get tutorialStepLabel => 'أهم النقاط';

  @override
  String get tutorialPrev => 'السابق';

  @override
  String get tutorialNext => 'الجاي';

  @override
  String get tutorialFinish => 'كمّل';
}
