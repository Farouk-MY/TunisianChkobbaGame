import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_aeb.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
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
    Locale('aeb'),
    Locale('en'),
    Locale('fr')
  ];

  /// Application window title
  ///
  /// In en, this message translates to:
  /// **'Tunisian Chkobba'**
  String get appTitle;

  /// No description provided for @brandName.
  ///
  /// In en, this message translates to:
  /// **'CHKOBA'**
  String get brandName;

  /// No description provided for @traditionalGameBadge.
  ///
  /// In en, this message translates to:
  /// **'Traditional Tunisian Game'**
  String get traditionalGameBadge;

  /// No description provided for @loadingShufflingCards.
  ///
  /// In en, this message translates to:
  /// **'Shuffling cards...'**
  String get loadingShufflingCards;

  /// No description provided for @loadingPreparingTable.
  ///
  /// In en, this message translates to:
  /// **'Preparing the table...'**
  String get loadingPreparingTable;

  /// No description provided for @loadingWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Chkobba!'**
  String get loadingWelcome;

  /// No description provided for @loginContinueGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google'**
  String get loginContinueGoogle;

  /// No description provided for @loginOr.
  ///
  /// In en, this message translates to:
  /// **'OR'**
  String get loginOr;

  /// No description provided for @loginContinueGuest.
  ///
  /// In en, this message translates to:
  /// **'Continue as Guest'**
  String get loginContinueGuest;

  /// No description provided for @loginByContinuing.
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to our'**
  String get loginByContinuing;

  /// No description provided for @loginTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get loginTerms;

  /// No description provided for @loginAnd.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get loginAnd;

  /// No description provided for @loginPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get loginPrivacy;

  /// No description provided for @loginGoogleCancelled.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in cancelled.'**
  String get loginGoogleCancelled;

  /// No description provided for @loginConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Sign-in error: {error}'**
  String loginConnectionError(String error);

  /// No description provided for @loginConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get loginConnecting;

  /// No description provided for @loginWithEmailButton.
  ///
  /// In en, this message translates to:
  /// **'Email & Password'**
  String get loginWithEmailButton;

  /// No description provided for @loginEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign In with Email'**
  String get loginEmailTitle;

  /// No description provided for @loginRegisterTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get loginRegisterTitle;

  /// No description provided for @loginEmailHint.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get loginEmailHint;

  /// No description provided for @loginPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Password (min. 6 chars)'**
  String get loginPasswordHint;

  /// No description provided for @loginDisplayNameHint.
  ///
  /// In en, this message translates to:
  /// **'Player nickname'**
  String get loginDisplayNameHint;

  /// No description provided for @loginSubmitSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginSubmitSignIn;

  /// No description provided for @loginSubmitSignUp.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get loginSubmitSignUp;

  /// No description provided for @loginSwitchToSignUp.
  ///
  /// In en, this message translates to:
  /// **'No account yet? Create one'**
  String get loginSwitchToSignUp;

  /// No description provided for @loginSwitchToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get loginSwitchToSignIn;

  /// No description provided for @loginUpgradeGuestBanner.
  ///
  /// In en, this message translates to:
  /// **'Upgrade your Guest account to save career stats, coins, and friends online.'**
  String get loginUpgradeGuestBanner;

  /// No description provided for @authErrDeveloperConfig.
  ///
  /// In en, this message translates to:
  /// **'Google Sign-In setup incomplete (SHA-1 / OAuth client).'**
  String get authErrDeveloperConfig;

  /// No description provided for @authErrNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network or server error. Check your Internet connection.'**
  String get authErrNetwork;

  /// No description provided for @authErrPlayServices.
  ///
  /// In en, this message translates to:
  /// **'Google Play Services unavailable on this device.'**
  String get authErrPlayServices;

  /// No description provided for @authErrInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Invalid email or password.'**
  String get authErrInvalidCredentials;

  /// No description provided for @homeGameModes.
  ///
  /// In en, this message translates to:
  /// **'Game Modes'**
  String get homeGameModes;

  /// No description provided for @homeQuickPlayTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Match'**
  String get homeQuickPlayTitle;

  /// No description provided for @homeQuickPlaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'1v1 or 2v2 • AI'**
  String get homeQuickPlaySubtitle;

  /// No description provided for @homeMultiplayerTitle.
  ///
  /// In en, this message translates to:
  /// **'Multiplayer'**
  String get homeMultiplayerTitle;

  /// No description provided for @homeMultiplayerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get homeMultiplayerSubtitle;

  /// No description provided for @homeTutorialTitle.
  ///
  /// In en, this message translates to:
  /// **'Tutorial'**
  String get homeTutorialTitle;

  /// No description provided for @homeTutorialSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Learn'**
  String get homeTutorialSubtitle;

  /// No description provided for @homeRulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get homeRulesTitle;

  /// No description provided for @homeRulesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Official Guide'**
  String get homeRulesSubtitle;

  /// No description provided for @homeComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Soon'**
  String get homeComingSoon;

  /// No description provided for @homeMyProfile.
  ///
  /// In en, this message translates to:
  /// **'My Profile'**
  String get homeMyProfile;

  /// No description provided for @homeEloLevelBadge.
  ///
  /// In en, this message translates to:
  /// **'⚡ {elo} ELO · Lvl. {level}'**
  String homeEloLevelBadge(int elo, int level);

  /// No description provided for @homeStatMatches.
  ///
  /// In en, this message translates to:
  /// **'Matches'**
  String get homeStatMatches;

  /// No description provided for @homeStatWins.
  ///
  /// In en, this message translates to:
  /// **'Wins'**
  String get homeStatWins;

  /// No description provided for @homeStatBest.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get homeStatBest;

  /// No description provided for @homeStatChkobbas.
  ///
  /// In en, this message translates to:
  /// **'Chkobbas'**
  String get homeStatChkobbas;

  /// No description provided for @homeActionLeaderboard.
  ///
  /// In en, this message translates to:
  /// **'Leaderboard'**
  String get homeActionLeaderboard;

  /// No description provided for @homeActionHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get homeActionHistory;

  /// No description provided for @homeActionSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homeActionSettings;

  /// No description provided for @homeActionHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get homeActionHelp;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSectionAudioVoice.
  ///
  /// In en, this message translates to:
  /// **'Audio & Voice'**
  String get settingsSectionAudioVoice;

  /// No description provided for @settingsBackgroundMusic.
  ///
  /// In en, this message translates to:
  /// **'Background Music'**
  String get settingsBackgroundMusic;

  /// No description provided for @settingsBackgroundMusicSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Musical ambience'**
  String get settingsBackgroundMusicSubtitle;

  /// No description provided for @settingsMusicVolume.
  ///
  /// In en, this message translates to:
  /// **'Music Volume'**
  String get settingsMusicVolume;

  /// No description provided for @settingsSoundEffects.
  ///
  /// In en, this message translates to:
  /// **'Sound Effects'**
  String get settingsSoundEffects;

  /// No description provided for @settingsSoundEffectsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Card and action sounds'**
  String get settingsSoundEffectsSubtitle;

  /// No description provided for @settingsEffectsVolume.
  ///
  /// In en, this message translates to:
  /// **'Effects Volume'**
  String get settingsEffectsVolume;

  /// No description provided for @settingsVoiceChkobbaHaya.
  ///
  /// In en, this message translates to:
  /// **'Chkobba & El Haya Voice'**
  String get settingsVoiceChkobbaHaya;

  /// No description provided for @settingsVoiceMale.
  ///
  /// In en, this message translates to:
  /// **'♂ Male'**
  String get settingsVoiceMale;

  /// No description provided for @settingsVoiceFemale.
  ///
  /// In en, this message translates to:
  /// **'♀ Female'**
  String get settingsVoiceFemale;

  /// No description provided for @settingsVibration.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get settingsVibration;

  /// No description provided for @settingsVibrationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback on actions'**
  String get settingsVibrationSubtitle;

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsThemeTitle;

  /// No description provided for @settingsThemeRed.
  ///
  /// In en, this message translates to:
  /// **'Classic Red'**
  String get settingsThemeRed;

  /// No description provided for @settingsThemeWhite.
  ///
  /// In en, this message translates to:
  /// **'Minimal White'**
  String get settingsThemeWhite;

  /// No description provided for @settingsLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageTitle;

  /// No description provided for @settingsLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose app language'**
  String get settingsLanguageSubtitle;

  /// No description provided for @languageNameEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageNameEn;

  /// No description provided for @languageNameFr.
  ///
  /// In en, this message translates to:
  /// **'Français'**
  String get languageNameFr;

  /// No description provided for @languageNameAeb.
  ///
  /// In en, this message translates to:
  /// **'تونسي'**
  String get languageNameAeb;

  /// No description provided for @settingsSectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsSectionAccount;

  /// No description provided for @settingsAnonymousAccount.
  ///
  /// In en, this message translates to:
  /// **'Guest Account'**
  String get settingsAnonymousAccount;

  /// No description provided for @settingsLogoutButton.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get settingsLogoutButton;

  /// No description provided for @settingsLogoutDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get settingsLogoutDialogTitle;

  /// No description provided for @settingsLogoutDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to sign out?'**
  String get settingsLogoutDialogBody;

  /// No description provided for @settingsLogoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get settingsLogoutConfirm;

  /// No description provided for @settingsSectionGame.
  ///
  /// In en, this message translates to:
  /// **'Gameplay'**
  String get settingsSectionGame;

  /// No description provided for @settingsTurnTimer.
  ///
  /// In en, this message translates to:
  /// **'Turn Timer'**
  String get settingsTurnTimer;

  /// No description provided for @settingsTurnTimerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Time limit per turn'**
  String get settingsTurnTimerSubtitle;

  /// No description provided for @settingsTimerDuration.
  ///
  /// In en, this message translates to:
  /// **'Timer duration'**
  String get settingsTimerDuration;

  /// No description provided for @settingsTimerSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String settingsTimerSeconds(int seconds);

  /// No description provided for @settingsDefaultAiDifficulty.
  ///
  /// In en, this message translates to:
  /// **'Default AI Difficulty'**
  String get settingsDefaultAiDifficulty;

  /// No description provided for @settingsDifficultyEasy.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get settingsDifficultyEasy;

  /// No description provided for @settingsDifficultyMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get settingsDifficultyMedium;

  /// No description provided for @settingsDifficultyHard.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get settingsDifficultyHard;

  /// No description provided for @settingsDifficultyExpert.
  ///
  /// In en, this message translates to:
  /// **'Expert'**
  String get settingsDifficultyExpert;

  /// No description provided for @settingsAiPersonality.
  ///
  /// In en, this message translates to:
  /// **'AI Personality'**
  String get settingsAiPersonality;

  /// No description provided for @personalityCalm.
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get personalityCalm;

  /// No description provided for @personalityCompetitive.
  ///
  /// In en, this message translates to:
  /// **'Competitive'**
  String get personalityCompetitive;

  /// No description provided for @personalityConfident.
  ///
  /// In en, this message translates to:
  /// **'Confident'**
  String get personalityConfident;

  /// No description provided for @personalityPlayful.
  ///
  /// In en, this message translates to:
  /// **'Playful'**
  String get personalityPlayful;

  /// No description provided for @personalityRespectful.
  ///
  /// In en, this message translates to:
  /// **'Respectful'**
  String get personalityRespectful;

  /// No description provided for @settingsReactionsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Animated Reactions'**
  String get settingsReactionsEnabled;

  /// No description provided for @settingsReactionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show 3D mascot reactions during matches'**
  String get settingsReactionsSubtitle;

  /// No description provided for @settingsMascotChoice.
  ///
  /// In en, this message translates to:
  /// **'My Mascot Character'**
  String get settingsMascotChoice;

  /// No description provided for @settingsMascotKing.
  ///
  /// In en, this message translates to:
  /// **'King (Ray)'**
  String get settingsMascotKing;

  /// No description provided for @settingsMascotQueen.
  ///
  /// In en, this message translates to:
  /// **'Queen (Moujira)'**
  String get settingsMascotQueen;

  /// No description provided for @settingsReducedMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduced Motion'**
  String get settingsReducedMotion;

  /// No description provided for @settingsReducedMotionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use calm static reaction badges'**
  String get settingsReducedMotionSubtitle;

  /// No description provided for @settingsChatMute.
  ///
  /// In en, this message translates to:
  /// **'Mute Online Chat'**
  String get settingsChatMute;

  /// No description provided for @settingsChatMuteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hide incoming match chat messages'**
  String get settingsChatMuteSubtitle;

  /// No description provided for @settingsSectionData.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get settingsSectionData;

  /// No description provided for @settingsResetStats.
  ///
  /// In en, this message translates to:
  /// **'Reset Statistics'**
  String get settingsResetStats;

  /// No description provided for @settingsResetStatsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Delete match history and reset stats to zero'**
  String get settingsResetStatsSubtitle;

  /// No description provided for @settingsResetDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset?'**
  String get settingsResetDialogTitle;

  /// No description provided for @settingsResetDialogBody.
  ///
  /// In en, this message translates to:
  /// **'All your local statistics and match history will be deleted. This action cannot be undone.'**
  String get settingsResetDialogBody;

  /// No description provided for @settingsStatsResetDone.
  ///
  /// In en, this message translates to:
  /// **'Statistics reset'**
  String get settingsStatsResetDone;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsSectionAbout;

  /// No description provided for @settingsVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get settingsVersionLabel;

  /// No description provided for @settingsDeveloperLabel.
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get settingsDeveloperLabel;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get commonConfirm;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get commonLoading;

  /// No description provided for @commonPlayNow.
  ///
  /// In en, this message translates to:
  /// **'Play Now'**
  String get commonPlayNow;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get commonRefresh;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String commonErrorMessage(String error);

  /// No description provided for @termGame.
  ///
  /// In en, this message translates to:
  /// **'Game'**
  String get termGame;

  /// No description provided for @termMatch.
  ///
  /// In en, this message translates to:
  /// **'Match'**
  String get termMatch;

  /// No description provided for @termPlayer.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get termPlayer;

  /// No description provided for @termOpponent.
  ///
  /// In en, this message translates to:
  /// **'Opponent'**
  String get termOpponent;

  /// No description provided for @termScore.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get termScore;

  /// No description provided for @termTargetScore.
  ///
  /// In en, this message translates to:
  /// **'Target Score'**
  String get termTargetScore;

  /// No description provided for @termRound.
  ///
  /// In en, this message translates to:
  /// **'Round'**
  String get termRound;

  /// No description provided for @termCapture.
  ///
  /// In en, this message translates to:
  /// **'Capture'**
  String get termCapture;

  /// No description provided for @termChkobba.
  ///
  /// In en, this message translates to:
  /// **'Chkobba'**
  String get termChkobba;

  /// No description provided for @termCards.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get termCards;

  /// No description provided for @termDinari.
  ///
  /// In en, this message translates to:
  /// **'Diamonds (Dinari)'**
  String get termDinari;

  /// No description provided for @termBermila.
  ///
  /// In en, this message translates to:
  /// **'Bermila (Most 7s)'**
  String get termBermila;

  /// No description provided for @termElHaya.
  ///
  /// In en, this message translates to:
  /// **'7 of Diamonds (El Haya)'**
  String get termElHaya;

  /// No description provided for @termCoins.
  ///
  /// In en, this message translates to:
  /// **'Coins'**
  String get termCoins;

  /// No description provided for @termStake.
  ///
  /// In en, this message translates to:
  /// **'Stake'**
  String get termStake;

  /// No description provided for @termWallet.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get termWallet;

  /// No description provided for @termFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get termFriends;

  /// No description provided for @termInvitations.
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get termInvitations;

  /// No description provided for @termNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get termNotifications;

  /// No description provided for @termChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get termChat;

  /// No description provided for @termEmojiReactions.
  ///
  /// In en, this message translates to:
  /// **'Reactions'**
  String get termEmojiReactions;

  /// No description provided for @termLosses.
  ///
  /// In en, this message translates to:
  /// **'Losses'**
  String get termLosses;

  /// No description provided for @termDraws.
  ///
  /// In en, this message translates to:
  /// **'Draws'**
  String get termDraws;

  /// No description provided for @termStatistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get termStatistics;

  /// No description provided for @termMatchHistory.
  ///
  /// In en, this message translates to:
  /// **'Match History'**
  String get termMatchHistory;

  /// No description provided for @termAiOpponent.
  ///
  /// In en, this message translates to:
  /// **'AI Opponent'**
  String get termAiOpponent;

  /// No description provided for @termAiReaction.
  ///
  /// In en, this message translates to:
  /// **'AI Reaction'**
  String get termAiReaction;

  /// No description provided for @termVictory.
  ///
  /// In en, this message translates to:
  /// **'Victory'**
  String get termVictory;

  /// No description provided for @termDefeat.
  ///
  /// In en, this message translates to:
  /// **'Defeat'**
  String get termDefeat;

  /// No description provided for @termRematch.
  ///
  /// In en, this message translates to:
  /// **'Rematch'**
  String get termRematch;

  /// No description provided for @termDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get termDisconnect;

  /// No description provided for @termReconnection.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting...'**
  String get termReconnection;

  /// No description provided for @reactionCelebration.
  ///
  /// In en, this message translates to:
  /// **'Celebrate!'**
  String get reactionCelebration;

  /// No description provided for @reactionSurprise.
  ///
  /// In en, this message translates to:
  /// **'Whoa!'**
  String get reactionSurprise;

  /// No description provided for @reactionThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking...'**
  String get reactionThinking;

  /// No description provided for @reactionRespect.
  ///
  /// In en, this message translates to:
  /// **'Respect!'**
  String get reactionRespect;

  /// No description provided for @reactionApplause.
  ///
  /// In en, this message translates to:
  /// **'Well played!'**
  String get reactionApplause;

  /// No description provided for @reactionDisappointed.
  ///
  /// In en, this message translates to:
  /// **'Ouch!'**
  String get reactionDisappointed;

  /// No description provided for @reactionLaughing.
  ///
  /// In en, this message translates to:
  /// **'Haha!'**
  String get reactionLaughing;

  /// No description provided for @reactionCrying.
  ///
  /// In en, this message translates to:
  /// **'Oh no!'**
  String get reactionCrying;

  /// No description provided for @reactionAngry.
  ///
  /// In en, this message translates to:
  /// **'Grrr!'**
  String get reactionAngry;

  /// No description provided for @reactionPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Send Mascot Reaction'**
  String get reactionPickerTitle;

  /// No description provided for @reactionCooldownHint.
  ///
  /// In en, this message translates to:
  /// **'Wait {seconds}s'**
  String reactionCooldownHint(int seconds);

  /// No description provided for @liveScoreHudTitle.
  ///
  /// In en, this message translates to:
  /// **'Live Scoreboard'**
  String get liveScoreHudTitle;

  /// No description provided for @hudRoundShort.
  ///
  /// In en, this message translates to:
  /// **'R{round}'**
  String hudRoundShort(int round);

  /// No description provided for @hudRoundLabel.
  ///
  /// In en, this message translates to:
  /// **'Round {round}'**
  String hudRoundLabel(int round);

  /// No description provided for @hudTargetScore.
  ///
  /// In en, this message translates to:
  /// **'Target {score}'**
  String hudTargetScore(int score);

  /// No description provided for @hudConfirmedScoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirmed Match Score'**
  String get hudConfirmedScoreLabel;

  /// No description provided for @hudRoundBreakdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Current Round Breakdown'**
  String get hudRoundBreakdownTitle;

  /// No description provided for @hudStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get hudStatusConfirmed;

  /// No description provided for @hudStatusProvisional.
  ///
  /// In en, this message translates to:
  /// **'Provisional (ends at round end)'**
  String get hudStatusProvisional;

  /// No description provided for @hudPreviousRoundsTitle.
  ///
  /// In en, this message translates to:
  /// **'Previous Rounds'**
  String get hudPreviousRoundsTitle;

  /// No description provided for @categoryCarta.
  ///
  /// In en, this message translates to:
  /// **'Carta (Cards)'**
  String get categoryCarta;

  /// No description provided for @categoryDinari.
  ///
  /// In en, this message translates to:
  /// **'Dinari (♦)'**
  String get categoryDinari;

  /// No description provided for @categorySevenDiamonds.
  ///
  /// In en, this message translates to:
  /// **'El Haya (7♦)'**
  String get categorySevenDiamonds;

  /// No description provided for @categoryBermila.
  ///
  /// In en, this message translates to:
  /// **'Bermila (7s/6s)'**
  String get categoryBermila;

  /// No description provided for @categoryChkobba.
  ///
  /// In en, this message translates to:
  /// **'Chkobba'**
  String get categoryChkobba;

  /// No description provided for @statisticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Career Statistics'**
  String get statisticsTitle;

  /// No description provided for @statisticsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No matches recorded yet'**
  String get statisticsEmptyTitle;

  /// No description provided for @statisticsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Play an offline or online match to track your win rate, Chkobbas, and scoring categories.'**
  String get statisticsEmptySubtitle;

  /// No description provided for @statisticsRecentMatches.
  ///
  /// In en, this message translates to:
  /// **'Recent Matches'**
  String get statisticsRecentMatches;

  /// No description provided for @statsFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get statsFilterAll;

  /// No description provided for @statsFilterOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get statsFilterOffline;

  /// No description provided for @statsFilterOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get statsFilterOnline;

  /// No description provided for @statsLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get statsLoadMore;

  /// No description provided for @statsMatchesPlayed.
  ///
  /// In en, this message translates to:
  /// **'Matches'**
  String get statsMatchesPlayed;

  /// No description provided for @statsWinRate.
  ///
  /// In en, this message translates to:
  /// **'Win Rate'**
  String get statsWinRate;

  /// No description provided for @statsWinsLossesDraws.
  ///
  /// In en, this message translates to:
  /// **'W / L / D'**
  String get statsWinsLossesDraws;

  /// No description provided for @statsStreaks.
  ///
  /// In en, this message translates to:
  /// **'Streak (Best)'**
  String get statsStreaks;

  /// No description provided for @statsTotalChkobbas.
  ///
  /// In en, this message translates to:
  /// **'Chkobbas'**
  String get statsTotalChkobbas;

  /// No description provided for @statsHighScore.
  ///
  /// In en, this message translates to:
  /// **'Best Match (Rnd)'**
  String get statsHighScore;

  /// No description provided for @statsTotalCards.
  ///
  /// In en, this message translates to:
  /// **'Captured'**
  String get statsTotalCards;

  /// No description provided for @statsPlayTime.
  ///
  /// In en, this message translates to:
  /// **'Play Time'**
  String get statsPlayTime;

  /// No description provided for @statsScoringBreakdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Scoring Categories Won'**
  String get statsScoringBreakdownTitle;

  /// No description provided for @statsRoundsPlayed.
  ///
  /// In en, this message translates to:
  /// **'Rounds'**
  String get statsRoundsPlayed;

  /// No description provided for @statsAbandoned.
  ///
  /// In en, this message translates to:
  /// **'Abandoned'**
  String get statsAbandoned;

  /// No description provided for @statsModeComparisonTitle.
  ///
  /// In en, this message translates to:
  /// **'Mode & AI Breakdown'**
  String get statsModeComparisonTitle;

  /// No description provided for @walletTitle.
  ///
  /// In en, this message translates to:
  /// **'Virtual Coin Wallet'**
  String get walletTitle;

  /// No description provided for @walletVirtualOnlyNotice.
  ///
  /// In en, this message translates to:
  /// **'Virtual game coins only — non-cashable, no real money.'**
  String get walletVirtualOnlyNotice;

  /// No description provided for @walletTotalCoins.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get walletTotalCoins;

  /// No description provided for @walletAvailableCoins.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get walletAvailableCoins;

  /// No description provided for @walletReservedCoins.
  ///
  /// In en, this message translates to:
  /// **'In Escrow'**
  String get walletReservedCoins;

  /// No description provided for @walletDailyRewardTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Reward (+{amount} coins)'**
  String walletDailyRewardTitle(int amount);

  /// No description provided for @walletDailyClaimNow.
  ///
  /// In en, this message translates to:
  /// **'Claim Daily Coins'**
  String get walletDailyClaimNow;

  /// No description provided for @walletDailyClaimedNext.
  ///
  /// In en, this message translates to:
  /// **'Claimed today • Come back tomorrow (UTC)'**
  String get walletDailyClaimedNext;

  /// No description provided for @walletTransactionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Coin Ledger History'**
  String get walletTransactionsTitle;

  /// No description provided for @walletEmptyTransactions.
  ///
  /// In en, this message translates to:
  /// **'No coin transactions yet.'**
  String get walletEmptyTransactions;

  /// No description provided for @stakeFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get stakeFree;

  /// No description provided for @stakeCoinsLabel.
  ///
  /// In en, this message translates to:
  /// **'{coins} coins'**
  String stakeCoinsLabel(int coins);

  /// No description provided for @friendsTitle.
  ///
  /// In en, this message translates to:
  /// **'Friends & Social'**
  String get friendsTitle;

  /// No description provided for @friendsMyCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'My Friend Code'**
  String get friendsMyCodeLabel;

  /// No description provided for @friendsCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Friend code copied!'**
  String get friendsCodeCopied;

  /// No description provided for @friendsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by code (CHK-...) or nickname'**
  String get friendsSearchHint;

  /// No description provided for @friendsTabList.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get friendsTabList;

  /// No description provided for @friendsTabRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get friendsTabRequests;

  /// No description provided for @friendsTabBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get friendsTabBlocked;

  /// No description provided for @friendsEmptyList.
  ///
  /// In en, this message translates to:
  /// **'No friends yet. Search by friend code to add players!'**
  String get friendsEmptyList;

  /// No description provided for @friendsSendRequest.
  ///
  /// In en, this message translates to:
  /// **'Add Friend'**
  String get friendsSendRequest;

  /// No description provided for @friendsAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get friendsAccept;

  /// No description provided for @friendsDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get friendsDecline;

  /// No description provided for @friendsCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get friendsCancel;

  /// No description provided for @friendsRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get friendsRemove;

  /// No description provided for @friendsBlock.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get friendsBlock;

  /// No description provided for @friendsUnblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get friendsUnblock;

  /// No description provided for @friendsInviteMatch.
  ///
  /// In en, this message translates to:
  /// **'Invite to Match'**
  String get friendsInviteMatch;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @notificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications right now.'**
  String get notificationsEmpty;

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get notificationsMarkAllRead;

  /// No description provided for @notifFriendRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'New Friend Request'**
  String get notifFriendRequestTitle;

  /// No description provided for @notifFriendRequestBody.
  ///
  /// In en, this message translates to:
  /// **'{name} sent you a friend request.'**
  String notifFriendRequestBody(String name);

  /// No description provided for @notifFriendAcceptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Friend Request Accepted'**
  String get notifFriendAcceptedTitle;

  /// No description provided for @notifFriendAcceptedBody.
  ///
  /// In en, this message translates to:
  /// **'{name} is now your friend.'**
  String notifFriendAcceptedBody(String name);

  /// No description provided for @notifMatchInviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Match Invitation'**
  String get notifMatchInviteTitle;

  /// No description provided for @notifMatchInviteBody.
  ///
  /// In en, this message translates to:
  /// **'{name} invited you ({mode}, {target} pts).'**
  String notifMatchInviteBody(String name, String mode, int target);

  /// No description provided for @pushUnconfiguredNotice.
  ///
  /// In en, this message translates to:
  /// **'Background push requires Firebase google-services.json; in-app Realtime notifications are active.'**
  String get pushUnconfiguredNotice;

  /// No description provided for @chatTitle.
  ///
  /// In en, this message translates to:
  /// **'Match Chat'**
  String get chatTitle;

  /// No description provided for @chatInputHint.
  ///
  /// In en, this message translates to:
  /// **'Write a message (max 240)...'**
  String get chatInputHint;

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Ephemeral chat clears automatically when the match ends.'**
  String get chatEmpty;

  /// No description provided for @chatMutedBanner.
  ///
  /// In en, this message translates to:
  /// **'Online chat is muted in Settings.'**
  String get chatMutedBanner;

  /// No description provided for @chatSendError.
  ///
  /// In en, this message translates to:
  /// **'Unable to send message right now.'**
  String get chatSendError;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'NEW MATCH'**
  String get setupTitle;

  /// No description provided for @setupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Authentic Tunisian Chkobba'**
  String get setupSubtitle;

  /// No description provided for @setupModeLabel.
  ///
  /// In en, this message translates to:
  /// **'MODE'**
  String get setupModeLabel;

  /// No description provided for @setupMode1v1.
  ///
  /// In en, this message translates to:
  /// **'1 VS 1'**
  String get setupMode1v1;

  /// No description provided for @setupMode2v2.
  ///
  /// In en, this message translates to:
  /// **'2 VS 2'**
  String get setupMode2v2;

  /// No description provided for @setupPlayerLabel.
  ///
  /// In en, this message translates to:
  /// **'PLAYER'**
  String get setupPlayerLabel;

  /// No description provided for @setupPlayerHint.
  ///
  /// In en, this message translates to:
  /// **'Your nickname'**
  String get setupPlayerHint;

  /// No description provided for @setupTimerLabel.
  ///
  /// In en, this message translates to:
  /// **'TURN TIMER'**
  String get setupTimerLabel;

  /// No description provided for @setupTimerOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get setupTimerOff;

  /// No description provided for @setupTargetLabel.
  ///
  /// In en, this message translates to:
  /// **'TARGET SCORE'**
  String get setupTargetLabel;

  /// No description provided for @setupDifficultyLabel.
  ///
  /// In en, this message translates to:
  /// **'AI DIFFICULTY'**
  String get setupDifficultyLabel;

  /// No description provided for @setupStartButton.
  ///
  /// In en, this message translates to:
  /// **'PLAY'**
  String get setupStartButton;

  /// No description provided for @gameYourTurn.
  ///
  /// In en, this message translates to:
  /// **'Your Turn'**
  String get gameYourTurn;

  /// No description provided for @gameOpponentTurn.
  ///
  /// In en, this message translates to:
  /// **'Opponent\'s Turn'**
  String get gameOpponentTurn;

  /// No description provided for @gamePartnerLabel.
  ///
  /// In en, this message translates to:
  /// **'Partner'**
  String get gamePartnerLabel;

  /// No description provided for @gameExitTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave Match?'**
  String get gameExitTitle;

  /// No description provided for @gameExitBody.
  ///
  /// In en, this message translates to:
  /// **'The current match will end and active timers/AI will stop.'**
  String get gameExitBody;

  /// No description provided for @gameContinueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get gameContinueButton;

  /// No description provided for @gameLeaveButton.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get gameLeaveButton;

  /// No description provided for @gameNextRoundButton.
  ///
  /// In en, this message translates to:
  /// **'Next Round'**
  String get gameNextRoundButton;

  /// No description provided for @gamePlayAgainButton.
  ///
  /// In en, this message translates to:
  /// **'Play Again'**
  String get gamePlayAgainButton;

  /// No description provided for @gameBackHomeButton.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get gameBackHomeButton;

  /// No description provided for @gameOpponentLeftTitle.
  ///
  /// In en, this message translates to:
  /// **'Opponent Left'**
  String get gameOpponentLeftTitle;

  /// No description provided for @gameOpponentLeftBody.
  ///
  /// In en, this message translates to:
  /// **'Your opponent left or timed out. Victory awarded to you.'**
  String get gameOpponentLeftBody;

  /// No description provided for @gameReconnectingBanner.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting to server...'**
  String get gameReconnectingBanner;

  /// No description provided for @gameRematchWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for opponent...'**
  String get gameRematchWaiting;

  /// No description provided for @gameWaitingRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'Online Waiting Room'**
  String get gameWaitingRoomTitle;

  /// No description provided for @gameWaitingShareCode.
  ///
  /// In en, this message translates to:
  /// **'Share this match code:'**
  String get gameWaitingShareCode;

  /// No description provided for @gameQuickMatch.
  ///
  /// In en, this message translates to:
  /// **'QUICK MATCH'**
  String get gameQuickMatch;

  /// No description provided for @gameCreateRoom.
  ///
  /// In en, this message translates to:
  /// **'CREATE ROOM'**
  String get gameCreateRoom;

  /// No description provided for @gameJoinRoom.
  ///
  /// In en, this message translates to:
  /// **'JOIN BY CODE'**
  String get gameJoinRoom;

  /// No description provided for @gameEnterCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter 6-char code'**
  String get gameEnterCodeHint;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'My Profile'**
  String get profileTitle;

  /// No description provided for @profileViewStatsButton.
  ///
  /// In en, this message translates to:
  /// **'View Detailed Career Statistics'**
  String get profileViewStatsButton;

  /// No description provided for @historyEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No matches played'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start a quick match to build your history!'**
  String get historyEmptySubtitle;

  /// No description provided for @leaderboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Leaderboard'**
  String get leaderboardTitle;

  /// No description provided for @leaderboardLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load leaderboard.'**
  String get leaderboardLoadError;

  /// No description provided for @leaderboardMeTag.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get leaderboardMeTag;

  /// No description provided for @rulesGoalTitle.
  ///
  /// In en, this message translates to:
  /// **'Objective'**
  String get rulesGoalTitle;

  /// No description provided for @rulesGoalBody.
  ///
  /// In en, this message translates to:
  /// **'Reach the target score (11, 21, or 31 points) with at least a 2-point lead by capturing cards on the table.'**
  String get rulesGoalBody;

  /// No description provided for @rulesDeckTitle.
  ///
  /// In en, this message translates to:
  /// **'The 40-Card Deck'**
  String get rulesDeckTitle;

  /// No description provided for @rulesDeckBody.
  ///
  /// In en, this message translates to:
  /// **'Uses 40 French-suited cards (Hearts ♥, Diamonds ♦, Clubs ♣, Spades ♠):\n• Ace = 1\n• 2 to 7 = face value\n• Queen (Moujira / Q) = 8\n• Jack (Kawel / J) = 9\n• King (Ray / K) = 10'**
  String get rulesDeckBody;

  /// No description provided for @rulesPlayTitle.
  ///
  /// In en, this message translates to:
  /// **'How to Play'**
  String get rulesPlayTitle;

  /// No description provided for @rulesPlayBody.
  ///
  /// In en, this message translates to:
  /// **'1. Each player is dealt 3 cards and 4 cards start on the table.\n2. Single-card match has priority over sum combinations.\n3. If no single card matches, capture 2+ cards summing to your card\'s value.\n4. Only drop your card if no capture is legal.'**
  String get rulesPlayBody;

  /// No description provided for @rulesChkobbaTitle.
  ///
  /// In en, this message translates to:
  /// **'CHKOBBA!'**
  String get rulesChkobbaTitle;

  /// No description provided for @rulesChkobbaBody.
  ///
  /// In en, this message translates to:
  /// **'Clearing every card on the table scores +1 Chkobba point! Note: clearing the table on the very last card played in the round does not score a Chkobba.'**
  String get rulesChkobbaBody;

  /// No description provided for @rulesScoringTitle.
  ///
  /// In en, this message translates to:
  /// **'Official 5-Category Scoring'**
  String get rulesScoringTitle;

  /// No description provided for @rulesScoringBody.
  ///
  /// In en, this message translates to:
  /// **'• Carta (Most cards, 21+): +1 pt\n• Dinari (Most Diamonds, 6+): +1 pt\n• 7 of Diamonds (El Haya): +1 pt\n• Bermila (Most 7s, tiebreak most 6s): +1 pt\n• Each Chkobba: +1 pt'**
  String get rulesScoringBody;

  /// No description provided for @rulesVictoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Winning the Match'**
  String get rulesVictoryTitle;

  /// No description provided for @rulesVictoryBody.
  ///
  /// In en, this message translates to:
  /// **'The first player or 2v2 team to reach the target score (11, 21, or 31) with at least a 2-point lead wins!'**
  String get rulesVictoryBody;

  /// No description provided for @tutorialStepLabel.
  ///
  /// In en, this message translates to:
  /// **'KEY POINTS'**
  String get tutorialStepLabel;

  /// No description provided for @tutorialPrev.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get tutorialPrev;

  /// No description provided for @tutorialNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get tutorialNext;

  /// No description provided for @tutorialFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get tutorialFinish;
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
      <String>['aeb', 'en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'aeb':
      return AppLocalizationsAeb();
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
