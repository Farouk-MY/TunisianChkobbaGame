// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Tunisian Chkobba';

  @override
  String get brandName => 'CHKOBA';

  @override
  String get traditionalGameBadge => 'Traditional Tunisian Game';

  @override
  String get loadingShufflingCards => 'Shuffling cards...';

  @override
  String get loadingPreparingTable => 'Preparing the table...';

  @override
  String get loadingWelcome => 'Welcome to Chkobba!';

  @override
  String get loginContinueGoogle => 'Google';

  @override
  String get loginOr => 'OR';

  @override
  String get loginContinueGuest => 'Continue as Guest';

  @override
  String get loginByContinuing => 'By continuing, you agree to our';

  @override
  String get loginTerms => 'Terms';

  @override
  String get loginAnd => ' and ';

  @override
  String get loginPrivacy => 'Privacy Policy';

  @override
  String get loginGoogleCancelled => 'Google sign-in cancelled.';

  @override
  String loginConnectionError(String error) {
    return 'Sign-in error: $error';
  }

  @override
  String get loginConnecting => 'Connecting...';

  @override
  String get loginWithEmailButton => 'Email & Password';

  @override
  String get loginEmailTitle => 'Sign In with Email';

  @override
  String get loginRegisterTitle => 'Create Account';

  @override
  String get loginEmailHint => 'Email address';

  @override
  String get loginPasswordHint => 'Password (min. 6 chars)';

  @override
  String get loginDisplayNameHint => 'Player nickname';

  @override
  String get loginSubmitSignIn => 'Sign In';

  @override
  String get loginSubmitSignUp => 'Create Account';

  @override
  String get loginSwitchToSignUp => 'No account yet? Create one';

  @override
  String get loginSwitchToSignIn => 'Already have an account? Sign in';

  @override
  String get loginUpgradeGuestBanner =>
      'Upgrade your Guest account to save career stats, coins, and friends online.';

  @override
  String get authErrDeveloperConfig =>
      'Google Sign-In setup incomplete (SHA-1 / OAuth client).';

  @override
  String get authErrNetwork =>
      'Network or server error. Check your Internet connection.';

  @override
  String get authErrPlayServices =>
      'Google Play Services unavailable on this device.';

  @override
  String get authErrInvalidCredentials => 'Invalid email or password.';

  @override
  String get homeGameModes => 'Game Modes';

  @override
  String get homeQuickPlayTitle => 'Quick Match';

  @override
  String get homeQuickPlaySubtitle => '1v1 or 2v2 • AI';

  @override
  String get homeMultiplayerTitle => 'Multiplayer';

  @override
  String get homeMultiplayerSubtitle => 'Online';

  @override
  String get homeTutorialTitle => 'Tutorial';

  @override
  String get homeTutorialSubtitle => 'Learn';

  @override
  String get homeRulesTitle => 'Rules';

  @override
  String get homeRulesSubtitle => 'Official Guide';

  @override
  String get homeComingSoon => 'Soon';

  @override
  String get homeMyProfile => 'My Profile';

  @override
  String homeEloLevelBadge(int elo, int level) {
    return '⚡ $elo ELO · Lvl. $level';
  }

  @override
  String get homeStatMatches => 'Matches';

  @override
  String get homeStatWins => 'Wins';

  @override
  String get homeStatBest => 'Best';

  @override
  String get homeStatChkobbas => 'Chkobbas';

  @override
  String get homeActionLeaderboard => 'Leaderboard';

  @override
  String get homeActionHistory => 'History';

  @override
  String get homeActionSettings => 'Settings';

  @override
  String get homeActionHelp => 'Help';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionAudioVoice => 'Audio & Voice';

  @override
  String get settingsBackgroundMusic => 'Background Music';

  @override
  String get settingsBackgroundMusicSubtitle => 'Musical ambience';

  @override
  String get settingsMusicVolume => 'Music Volume';

  @override
  String get settingsSoundEffects => 'Sound Effects';

  @override
  String get settingsSoundEffectsSubtitle => 'Card and action sounds';

  @override
  String get settingsEffectsVolume => 'Effects Volume';

  @override
  String get settingsVoiceChkobbaHaya => 'Chkobba & El Haya Voice';

  @override
  String get settingsVoiceMale => '♂ Male';

  @override
  String get settingsVoiceFemale => '♀ Female';

  @override
  String get settingsVibration => 'Vibration';

  @override
  String get settingsVibrationSubtitle => 'Haptic feedback on actions';

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsThemeTitle => 'Theme';

  @override
  String get settingsThemeRed => 'Classic Red';

  @override
  String get settingsThemeWhite => 'Minimal White';

  @override
  String get settingsLanguageTitle => 'Language';

  @override
  String get settingsLanguageSubtitle => 'Choose app language';

  @override
  String get languageNameEn => 'English';

  @override
  String get languageNameFr => 'Français';

  @override
  String get languageNameAeb => 'تونسي';

  @override
  String get settingsSectionAccount => 'Account';

  @override
  String get settingsAnonymousAccount => 'Guest Account';

  @override
  String get settingsLogoutButton => 'Sign Out';

  @override
  String get settingsLogoutDialogTitle => 'Sign Out';

  @override
  String get settingsLogoutDialogBody => 'Are you sure you want to sign out?';

  @override
  String get settingsLogoutConfirm => 'Sign Out';

  @override
  String get settingsSectionGame => 'Gameplay';

  @override
  String get settingsTurnTimer => 'Turn Timer';

  @override
  String get settingsTurnTimerSubtitle => 'Time limit per turn';

  @override
  String get settingsTimerDuration => 'Timer duration';

  @override
  String settingsTimerSeconds(int seconds) {
    return '${seconds}s';
  }

  @override
  String get settingsDefaultAiDifficulty => 'Default AI Difficulty';

  @override
  String get settingsDifficultyEasy => 'Easy';

  @override
  String get settingsDifficultyMedium => 'Medium';

  @override
  String get settingsDifficultyHard => 'Hard';

  @override
  String get settingsDifficultyExpert => 'Expert';

  @override
  String get settingsAiPersonality => 'AI Personality';

  @override
  String get personalityCalm => 'Calm';

  @override
  String get personalityCompetitive => 'Competitive';

  @override
  String get personalityConfident => 'Confident';

  @override
  String get personalityPlayful => 'Playful';

  @override
  String get personalityRespectful => 'Respectful';

  @override
  String get settingsReactionsEnabled => 'Animated Reactions';

  @override
  String get settingsReactionsSubtitle =>
      'Show 3D mascot reactions during matches';

  @override
  String get settingsMascotChoice => 'My Mascot Character';

  @override
  String get settingsMascotKing => 'King (Ray)';

  @override
  String get settingsMascotQueen => 'Queen (Moujira)';

  @override
  String get settingsReducedMotion => 'Reduced Motion';

  @override
  String get settingsReducedMotionSubtitle => 'Use calm static reaction badges';

  @override
  String get settingsChatMute => 'Mute Online Chat';

  @override
  String get settingsChatMuteSubtitle => 'Hide incoming match chat messages';

  @override
  String get settingsSectionData => 'Data';

  @override
  String get settingsResetStats => 'Reset Statistics';

  @override
  String get settingsResetStatsSubtitle =>
      'Delete match history and reset stats to zero';

  @override
  String get settingsResetDialogTitle => 'Reset?';

  @override
  String get settingsResetDialogBody =>
      'All your local statistics and match history will be deleted. This action cannot be undone.';

  @override
  String get settingsStatsResetDone => 'Statistics reset';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsVersionLabel => 'Version';

  @override
  String get settingsDeveloperLabel => 'Developer';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonLoading => 'Loading...';

  @override
  String get commonPlayNow => 'Play Now';

  @override
  String get commonClose => 'Close';

  @override
  String get commonRefresh => 'Refresh';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonSave => 'Save';

  @override
  String commonErrorMessage(String error) {
    return 'Error: $error';
  }

  @override
  String get termGame => 'Game';

  @override
  String get termMatch => 'Match';

  @override
  String get termPlayer => 'Player';

  @override
  String get termOpponent => 'Opponent';

  @override
  String get termScore => 'Score';

  @override
  String get termTargetScore => 'Target Score';

  @override
  String get termRound => 'Round';

  @override
  String get termCapture => 'Capture';

  @override
  String get termChkobba => 'Chkobba';

  @override
  String get termCards => 'Cards';

  @override
  String get termDinari => 'Diamonds (Dinari)';

  @override
  String get termBermila => 'Bermila (Most 7s)';

  @override
  String get termElHaya => '7 of Diamonds (El Haya)';

  @override
  String get termCoins => 'Coins';

  @override
  String get termStake => 'Stake';

  @override
  String get termWallet => 'Wallet';

  @override
  String get termFriends => 'Friends';

  @override
  String get termInvitations => 'Invitations';

  @override
  String get termNotifications => 'Notifications';

  @override
  String get termChat => 'Chat';

  @override
  String get termEmojiReactions => 'Reactions';

  @override
  String get termLosses => 'Losses';

  @override
  String get termDraws => 'Draws';

  @override
  String get termStatistics => 'Statistics';

  @override
  String get termMatchHistory => 'Match History';

  @override
  String get termAiOpponent => 'AI Opponent';

  @override
  String get termAiReaction => 'AI Reaction';

  @override
  String get termVictory => 'Victory';

  @override
  String get termDefeat => 'Defeat';

  @override
  String get termRematch => 'Rematch';

  @override
  String get termDisconnect => 'Disconnected';

  @override
  String get termReconnection => 'Reconnecting...';

  @override
  String get reactionCelebration => 'Celebrate!';

  @override
  String get reactionSurprise => 'Whoa!';

  @override
  String get reactionThinking => 'Thinking...';

  @override
  String get reactionRespect => 'Respect!';

  @override
  String get reactionApplause => 'Well played!';

  @override
  String get reactionDisappointed => 'Ouch!';

  @override
  String get reactionLaughing => 'Haha!';

  @override
  String get reactionCrying => 'Oh no!';

  @override
  String get reactionAngry => 'Grrr!';

  @override
  String get reactionPickerTitle => 'Send Mascot Reaction';

  @override
  String reactionCooldownHint(int seconds) {
    return 'Wait ${seconds}s';
  }

  @override
  String get liveScoreHudTitle => 'Live Scoreboard';

  @override
  String hudRoundShort(int round) {
    return 'R$round';
  }

  @override
  String hudRoundLabel(int round) {
    return 'Round $round';
  }

  @override
  String hudTargetScore(int score) {
    return 'Target $score';
  }

  @override
  String get hudConfirmedScoreLabel => 'Confirmed Match Score';

  @override
  String get hudRoundBreakdownTitle => 'Current Round Breakdown';

  @override
  String get hudStatusConfirmed => 'Confirmed';

  @override
  String get hudStatusProvisional => 'Provisional (ends at round end)';

  @override
  String get hudPreviousRoundsTitle => 'Previous Rounds';

  @override
  String get categoryCarta => 'Carta (Cards)';

  @override
  String get categoryDinari => 'Dinari (♦)';

  @override
  String get categorySevenDiamonds => 'El Haya (7♦)';

  @override
  String get categoryBermila => 'Bermila (7s/6s)';

  @override
  String get categoryChkobba => 'Chkobba';

  @override
  String get statisticsTitle => 'Career Statistics';

  @override
  String get statisticsEmptyTitle => 'No matches recorded yet';

  @override
  String get statisticsEmptySubtitle =>
      'Play an offline or online match to track your win rate, Chkobbas, and scoring categories.';

  @override
  String get statisticsRecentMatches => 'Recent Matches';

  @override
  String get statsFilterAll => 'All';

  @override
  String get statsFilterOffline => 'Offline';

  @override
  String get statsFilterOnline => 'Online';

  @override
  String get statsLoadMore => 'Load More';

  @override
  String get statsMatchesPlayed => 'Matches';

  @override
  String get statsWinRate => 'Win Rate';

  @override
  String get statsWinsLossesDraws => 'W / L / D';

  @override
  String get statsStreaks => 'Streak (Best)';

  @override
  String get statsTotalChkobbas => 'Chkobbas';

  @override
  String get statsHighScore => 'Best Match (Rnd)';

  @override
  String get statsTotalCards => 'Captured';

  @override
  String get statsPlayTime => 'Play Time';

  @override
  String get statsScoringBreakdownTitle => 'Scoring Categories Won';

  @override
  String get statsRoundsPlayed => 'Rounds';

  @override
  String get statsAbandoned => 'Abandoned';

  @override
  String get statsModeComparisonTitle => 'Mode & AI Breakdown';

  @override
  String get walletTitle => 'Virtual Coin Wallet';

  @override
  String get walletVirtualOnlyNotice =>
      'Virtual game coins only — non-cashable, no real money.';

  @override
  String get walletTotalCoins => 'Total';

  @override
  String get walletAvailableCoins => 'Available';

  @override
  String get walletReservedCoins => 'In Escrow';

  @override
  String walletDailyRewardTitle(int amount) {
    return 'Daily Reward (+$amount coins)';
  }

  @override
  String get walletDailyClaimNow => 'Claim Daily Coins';

  @override
  String get walletDailyClaimedNext =>
      'Claimed today • Come back tomorrow (UTC)';

  @override
  String get walletTransactionsTitle => 'Coin Ledger History';

  @override
  String get walletEmptyTransactions => 'No coin transactions yet.';

  @override
  String get stakeFree => 'Free';

  @override
  String stakeCoinsLabel(int coins) {
    return '$coins coins';
  }

  @override
  String get friendsTitle => 'Friends & Social';

  @override
  String get friendsMyCodeLabel => 'My Friend Code';

  @override
  String get friendsCodeCopied => 'Friend code copied!';

  @override
  String get friendsSearchHint => 'Search by code (CHK-...) or nickname';

  @override
  String get friendsTabList => 'Friends';

  @override
  String get friendsTabRequests => 'Requests';

  @override
  String get friendsTabBlocked => 'Blocked';

  @override
  String get friendsEmptyList =>
      'No friends yet. Search by friend code to add players!';

  @override
  String get friendsSendRequest => 'Add Friend';

  @override
  String get friendsAccept => 'Accept';

  @override
  String get friendsDecline => 'Decline';

  @override
  String get friendsCancel => 'Cancel';

  @override
  String get friendsRemove => 'Remove';

  @override
  String get friendsBlock => 'Block';

  @override
  String get friendsUnblock => 'Unblock';

  @override
  String get friendsInviteMatch => 'Invite to Match';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'No notifications right now.';

  @override
  String get notificationsMarkAllRead => 'Mark all read';

  @override
  String get notifFriendRequestTitle => 'New Friend Request';

  @override
  String notifFriendRequestBody(String name) {
    return '$name sent you a friend request.';
  }

  @override
  String get notifFriendAcceptedTitle => 'Friend Request Accepted';

  @override
  String notifFriendAcceptedBody(String name) {
    return '$name is now your friend.';
  }

  @override
  String get notifMatchInviteTitle => 'Match Invitation';

  @override
  String notifMatchInviteBody(String name, String mode, int target) {
    return '$name invited you ($mode, $target pts).';
  }

  @override
  String get pushUnconfiguredNotice =>
      'Background push requires Firebase google-services.json; in-app Realtime notifications are active.';

  @override
  String get chatTitle => 'Match Chat';

  @override
  String get chatInputHint => 'Write a message (max 240)...';

  @override
  String get chatEmpty =>
      'No messages yet. Ephemeral chat clears automatically when the match ends.';

  @override
  String get chatMutedBanner => 'Online chat is muted in Settings.';

  @override
  String get chatSendError => 'Unable to send message right now.';

  @override
  String get setupTitle => 'NEW MATCH';

  @override
  String get setupSubtitle => 'Authentic Tunisian Chkobba';

  @override
  String get setupModeLabel => 'MODE';

  @override
  String get setupMode1v1 => '1 VS 1';

  @override
  String get setupMode2v2 => '2 VS 2';

  @override
  String get setupPlayerLabel => 'PLAYER';

  @override
  String get setupPlayerHint => 'Your nickname';

  @override
  String get setupTimerLabel => 'TURN TIMER';

  @override
  String get setupTimerOff => 'Off';

  @override
  String get setupTargetLabel => 'TARGET SCORE';

  @override
  String get setupDifficultyLabel => 'AI DIFFICULTY';

  @override
  String get setupStartButton => 'PLAY';

  @override
  String get gameYourTurn => 'Your Turn';

  @override
  String get gameOpponentTurn => 'Opponent\'s Turn';

  @override
  String get gamePartnerLabel => 'Partner';

  @override
  String get gameExitTitle => 'Leave Match?';

  @override
  String get gameExitBody =>
      'The current match will end and active timers/AI will stop.';

  @override
  String get gameContinueButton => 'Continue';

  @override
  String get gameLeaveButton => 'Leave';

  @override
  String get gameNextRoundButton => 'Next Round';

  @override
  String get gamePlayAgainButton => 'Play Again';

  @override
  String get gameBackHomeButton => 'Home';

  @override
  String get gameOpponentLeftTitle => 'Opponent Left';

  @override
  String get gameOpponentLeftBody =>
      'Your opponent left or timed out. Victory awarded to you.';

  @override
  String get gameReconnectingBanner => 'Reconnecting to server...';

  @override
  String get gameRematchWaiting => 'Waiting for opponent...';

  @override
  String get gameWaitingRoomTitle => 'Online Waiting Room';

  @override
  String get gameWaitingShareCode => 'Share this match code:';

  @override
  String get gameQuickMatch => 'QUICK MATCH';

  @override
  String get gameCreateRoom => 'CREATE ROOM';

  @override
  String get gameJoinRoom => 'JOIN BY CODE';

  @override
  String get gameEnterCodeHint => 'Enter 6-char code';

  @override
  String get profileTitle => 'My Profile';

  @override
  String get profileViewStatsButton => 'View Detailed Career Statistics';

  @override
  String get historyEmptyTitle => 'No matches played';

  @override
  String get historyEmptySubtitle =>
      'Start a quick match to build your history!';

  @override
  String get leaderboardTitle => 'Leaderboard';

  @override
  String get leaderboardLoadError => 'Could not load leaderboard.';

  @override
  String get leaderboardMeTag => 'You';

  @override
  String get rulesGoalTitle => 'Objective';

  @override
  String get rulesGoalBody =>
      'Reach the target score (11, 21, or 31 points) with at least a 2-point lead by capturing cards on the table.';

  @override
  String get rulesDeckTitle => 'The 40-Card Deck';

  @override
  String get rulesDeckBody =>
      'Uses 40 French-suited cards (Hearts ♥, Diamonds ♦, Clubs ♣, Spades ♠):\n• Ace = 1\n• 2 to 7 = face value\n• Queen (Moujira / Q) = 8\n• Jack (Kawel / J) = 9\n• King (Ray / K) = 10';

  @override
  String get rulesPlayTitle => 'How to Play';

  @override
  String get rulesPlayBody =>
      '1. Each player is dealt 3 cards and 4 cards start on the table.\n2. Single-card match has priority over sum combinations.\n3. If no single card matches, capture 2+ cards summing to your card\'s value.\n4. Only drop your card if no capture is legal.';

  @override
  String get rulesChkobbaTitle => 'CHKOBBA!';

  @override
  String get rulesChkobbaBody =>
      'Clearing every card on the table scores +1 Chkobba point! Note: clearing the table on the very last card played in the round does not score a Chkobba.';

  @override
  String get rulesScoringTitle => 'Official 5-Category Scoring';

  @override
  String get rulesScoringBody =>
      '• Carta (Most cards, 21+): +1 pt\n• Dinari (Most Diamonds, 6+): +1 pt\n• 7 of Diamonds (El Haya): +1 pt\n• Bermila (Most 7s, tiebreak most 6s): +1 pt\n• Each Chkobba: +1 pt';

  @override
  String get rulesVictoryTitle => 'Winning the Match';

  @override
  String get rulesVictoryBody =>
      'The first player or 2v2 team to reach the target score (11, 21, or 31) with at least a 2-point lead wins!';

  @override
  String get tutorialStepLabel => 'KEY POINTS';

  @override
  String get tutorialPrev => 'Previous';

  @override
  String get tutorialNext => 'Next';

  @override
  String get tutorialFinish => 'Finish';
}
