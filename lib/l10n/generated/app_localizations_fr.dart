// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Chkobba Tunisienne';

  @override
  String get brandName => 'CHKOBA';

  @override
  String get traditionalGameBadge => 'Jeu Traditionnel Tunisien';

  @override
  String get loadingShufflingCards => 'Mélange des cartes...';

  @override
  String get loadingPreparingTable => 'Préparation du jeu...';

  @override
  String get loadingWelcome => 'Bienvenue dans Chkoba!';

  @override
  String get loginContinueGoogle => 'Google';

  @override
  String get loginOr => 'OU';

  @override
  String get loginContinueGuest => 'Continuer en tant qu\'invité';

  @override
  String get loginByContinuing => 'En continuant, vous acceptez nos';

  @override
  String get loginTerms => 'Conditions';

  @override
  String get loginAnd => ' et ';

  @override
  String get loginPrivacy => 'Confidentialité';

  @override
  String get loginGoogleCancelled => 'Connexion Google annulée.';

  @override
  String loginConnectionError(String error) {
    return 'Erreur de connexion: $error';
  }

  @override
  String get loginConnecting => 'Connexion...';

  @override
  String get loginWithEmailButton => 'E-mail & Mot de passe';

  @override
  String get loginEmailTitle => 'Connexion par E-mail';

  @override
  String get loginRegisterTitle => 'Créer un compte';

  @override
  String get loginEmailHint => 'Adresse e-mail';

  @override
  String get loginPasswordHint => 'Mot de passe (min. 6 caractères)';

  @override
  String get loginDisplayNameHint => 'Pseudo du joueur';

  @override
  String get loginSubmitSignIn => 'Se connecter';

  @override
  String get loginSubmitSignUp => 'Créer le compte';

  @override
  String get loginSwitchToSignUp => 'Pas encore de compte ? Créer un compte';

  @override
  String get loginSwitchToSignIn => 'Déjà inscrit ? Se connecter';

  @override
  String get loginUpgradeGuestBanner =>
      'Liez votre compte invité pour conserver vos statistiques, pièces et amis en ligne.';

  @override
  String get authErrDeveloperConfig =>
      'Configuration Google Sign-In incomplète (SHA-1 / client OAuth).';

  @override
  String get authErrNetwork =>
      'Erreur réseau ou serveur. Vérifiez votre connexion Internet.';

  @override
  String get authErrPlayServices =>
      'Google Play Services indisponible sur cet appareil.';

  @override
  String get authErrInvalidCredentials => 'E-mail ou mot de passe incorrect.';

  @override
  String get homeGameModes => 'Modes de Jeu';

  @override
  String get homeQuickPlayTitle => 'Partie Rapide';

  @override
  String get homeQuickPlaySubtitle => '1v1 ou 2v2 • IA';

  @override
  String get homeMultiplayerTitle => 'Multijoueur';

  @override
  String get homeMultiplayerSubtitle => 'En ligne';

  @override
  String get homeTutorialTitle => 'Tutoriel';

  @override
  String get homeTutorialSubtitle => 'Apprendre';

  @override
  String get homeRulesTitle => 'Règles';

  @override
  String get homeRulesSubtitle => 'Guide officiel';

  @override
  String get homeComingSoon => 'Bientôt';

  @override
  String get homeMyProfile => 'Mon Profil';

  @override
  String homeEloLevelBadge(int elo, int level) {
    return '⚡ $elo ELO · Niv. $level';
  }

  @override
  String get homeStatMatches => 'Parties';

  @override
  String get homeStatWins => 'Victoires';

  @override
  String get homeStatBest => 'Meilleur';

  @override
  String get homeStatChkobbas => 'Chkobbas';

  @override
  String get homeActionLeaderboard => 'Classement';

  @override
  String get homeActionHistory => 'Historique';

  @override
  String get homeActionSettings => 'Paramètres';

  @override
  String get homeActionHelp => 'Aide';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get settingsSectionAudioVoice => 'Audio & Voix';

  @override
  String get settingsBackgroundMusic => 'Musique de fond';

  @override
  String get settingsBackgroundMusicSubtitle => 'Ambiance musicale';

  @override
  String get settingsMusicVolume => 'Volume musique';

  @override
  String get settingsSoundEffects => 'Effets sonores';

  @override
  String get settingsSoundEffectsSubtitle => 'Sons des cartes et actions';

  @override
  String get settingsEffectsVolume => 'Volume effets';

  @override
  String get settingsVoiceChkobbaHaya => 'Voix Chkobba & El Haya';

  @override
  String get settingsVoiceMale => '♂ Homme';

  @override
  String get settingsVoiceFemale => '♀ Femme';

  @override
  String get settingsVibration => 'Vibrations';

  @override
  String get settingsVibrationSubtitle => 'Retour haptique sur les actions';

  @override
  String get settingsSectionAppearance => 'Apparence';

  @override
  String get settingsThemeTitle => 'Thème';

  @override
  String get settingsThemeRed => 'Rouge Classique';

  @override
  String get settingsThemeWhite => 'Blanc Minimal';

  @override
  String get settingsLanguageTitle => 'Langue';

  @override
  String get settingsLanguageSubtitle => 'Choisir la langue de l\'application';

  @override
  String get languageNameEn => 'English';

  @override
  String get languageNameFr => 'Français';

  @override
  String get languageNameAeb => 'تونسي';

  @override
  String get settingsSectionAccount => 'Compte';

  @override
  String get settingsAnonymousAccount => 'Compte anonyme';

  @override
  String get settingsLogoutButton => 'Se déconnecter';

  @override
  String get settingsLogoutDialogTitle => 'Déconnexion';

  @override
  String get settingsLogoutDialogBody =>
      'Voulez-vous vraiment vous déconnecter ?';

  @override
  String get settingsLogoutConfirm => 'Déconnecter';

  @override
  String get settingsSectionGame => 'Jeu';

  @override
  String get settingsTurnTimer => 'Timer par tour';

  @override
  String get settingsTurnTimerSubtitle => 'Limite de temps pour chaque tour';

  @override
  String get settingsTimerDuration => 'Durée du timer';

  @override
  String settingsTimerSeconds(int seconds) {
    return '${seconds}s';
  }

  @override
  String get settingsDefaultAiDifficulty => 'Difficulté IA par défaut';

  @override
  String get settingsDifficultyEasy => 'Facile';

  @override
  String get settingsDifficultyMedium => 'Moyen';

  @override
  String get settingsDifficultyHard => 'Difficile';

  @override
  String get settingsDifficultyExpert => 'Expert';

  @override
  String get settingsAiPersonality => 'Personnalité de l\'IA';

  @override
  String get personalityCalm => 'Calme';

  @override
  String get personalityCompetitive => 'Compétitive';

  @override
  String get personalityConfident => 'Confiante';

  @override
  String get personalityPlayful => 'Joueuse';

  @override
  String get personalityRespectful => 'Respectueuse';

  @override
  String get settingsReactionsEnabled => 'Réactions animées';

  @override
  String get settingsReactionsSubtitle =>
      'Afficher les mascottes 3D pendant la partie';

  @override
  String get settingsMascotChoice => 'Ma mascotte';

  @override
  String get settingsMascotKing => 'Roi (Ray)';

  @override
  String get settingsMascotQueen => 'Dame (Moujira)';

  @override
  String get settingsReducedMotion => 'Animations réduites';

  @override
  String get settingsReducedMotionSubtitle =>
      'Afficher des badges calmes sans mouvement rapide';

  @override
  String get settingsChatMute => 'Couper le chat en ligne';

  @override
  String get settingsChatMuteSubtitle =>
      'Masquer les messages du chat en partie';

  @override
  String get settingsSectionData => 'Données';

  @override
  String get settingsResetStats => 'Réinitialiser les statistiques';

  @override
  String get settingsResetStatsSubtitle =>
      'Supprimer l\'historique et remettre les stats à zéro';

  @override
  String get settingsResetDialogTitle => 'Réinitialiser ?';

  @override
  String get settingsResetDialogBody =>
      'Toutes vos statistiques et votre historique de parties seront supprimés. Cette action est irréversible.';

  @override
  String get settingsStatsResetDone => 'Statistiques réinitialisées';

  @override
  String get settingsSectionAbout => 'À propos';

  @override
  String get settingsVersionLabel => 'Version';

  @override
  String get settingsDeveloperLabel => 'Développeur';

  @override
  String get commonCancel => 'Annuler';

  @override
  String get commonConfirm => 'Confirmer';

  @override
  String get commonDelete => 'Supprimer';

  @override
  String get commonRetry => 'Réessayer';

  @override
  String get commonLoading => 'Chargement...';

  @override
  String get commonPlayNow => 'Jouer maintenant';

  @override
  String get commonClose => 'Fermer';

  @override
  String get commonRefresh => 'Actualiser';

  @override
  String get commonEdit => 'Modifier';

  @override
  String get commonSave => 'Enregistrer';

  @override
  String commonErrorMessage(String error) {
    return 'Erreur: $error';
  }

  @override
  String get termGame => 'Jeu';

  @override
  String get termMatch => 'Partie';

  @override
  String get termPlayer => 'Joueur';

  @override
  String get termOpponent => 'Adversaire';

  @override
  String get termScore => 'Score';

  @override
  String get termTargetScore => 'Score cible';

  @override
  String get termRound => 'Manche';

  @override
  String get termCapture => 'Capture';

  @override
  String get termChkobba => 'Chkobba';

  @override
  String get termCards => 'Cartes';

  @override
  String get termDinari => 'Dinari (Carreaux)';

  @override
  String get termBermila => 'Bermila (Plus de 7)';

  @override
  String get termElHaya => '7 de Dinari (El Haya)';

  @override
  String get termCoins => 'Pièces';

  @override
  String get termStake => 'Mise';

  @override
  String get termWallet => 'Portefeuille';

  @override
  String get termFriends => 'Amis';

  @override
  String get termInvitations => 'Invitations';

  @override
  String get termNotifications => 'Notifications';

  @override
  String get termChat => 'Discussion';

  @override
  String get termEmojiReactions => 'Réactions';

  @override
  String get termLosses => 'Défaites';

  @override
  String get termDraws => 'Égalités';

  @override
  String get termStatistics => 'Statistiques';

  @override
  String get termMatchHistory => 'Historique des parties';

  @override
  String get termAiOpponent => 'Adversaire IA';

  @override
  String get termAiReaction => 'Réaction IA';

  @override
  String get termVictory => 'Victoire';

  @override
  String get termDefeat => 'Défaite';

  @override
  String get termRematch => 'Revanche';

  @override
  String get termDisconnect => 'Déconnecté';

  @override
  String get termReconnection => 'Reconnexion...';

  @override
  String get reactionCelebration => 'Bravo !';

  @override
  String get reactionSurprise => 'Oh !';

  @override
  String get reactionThinking => 'Réflexion...';

  @override
  String get reactionRespect => 'Respect !';

  @override
  String get reactionApplause => 'Bien joué !';

  @override
  String get reactionDisappointed => 'Dommage !';

  @override
  String get reactionLaughing => 'Haha !';

  @override
  String get reactionCrying => 'Trop triste !';

  @override
  String get reactionAngry => 'Grrr !';

  @override
  String get reactionPickerTitle => 'Envoyer une réaction';

  @override
  String reactionCooldownHint(int seconds) {
    return 'Patientez ${seconds}s';
  }

  @override
  String get liveScoreHudTitle => 'Tableau des scores';

  @override
  String hudRoundShort(int round) {
    return 'M$round';
  }

  @override
  String hudRoundLabel(int round) {
    return 'Manche $round';
  }

  @override
  String hudTargetScore(int score) {
    return 'Cible $score';
  }

  @override
  String get hudConfirmedScoreLabel => 'Score confirmé du match';

  @override
  String get hudRoundBreakdownTitle => 'Détail de la manche en cours';

  @override
  String get hudStatusConfirmed => 'Confirmé';

  @override
  String get hudStatusProvisional => 'Provisoire (attribué en fin de manche)';

  @override
  String get hudPreviousRoundsTitle => 'Manches précédentes';

  @override
  String get categoryCarta => 'Carta (Cartes)';

  @override
  String get categoryDinari => 'Dinari (♦)';

  @override
  String get categorySevenDiamonds => 'El Haya (7♦)';

  @override
  String get categoryBermila => 'Bermila (7 / 6)';

  @override
  String get categoryChkobba => 'Chkobba';

  @override
  String get statisticsTitle => 'Statistiques de Carrière';

  @override
  String get statisticsEmptyTitle => 'Aucune partie enregistrée';

  @override
  String get statisticsEmptySubtitle =>
      'Jouez hors ligne ou en ligne pour suivre vos victoires, Chkobbas et catégories.';

  @override
  String get statisticsRecentMatches => 'Parties récentes';

  @override
  String get statsFilterAll => 'Tout';

  @override
  String get statsFilterOffline => 'Hors ligne';

  @override
  String get statsFilterOnline => 'En ligne';

  @override
  String get statsLoadMore => 'Charger plus';

  @override
  String get statsMatchesPlayed => 'Parties';

  @override
  String get statsWinRate => 'Taux';

  @override
  String get statsWinsLossesDraws => 'V / D / N';

  @override
  String get statsStreaks => 'Série (Record)';

  @override
  String get statsTotalChkobbas => 'Chkobbas';

  @override
  String get statsHighScore => 'Record (Manche)';

  @override
  String get statsTotalCards => 'Capturées';

  @override
  String get statsPlayTime => 'Temps de jeu';

  @override
  String get statsScoringBreakdownTitle => 'Catégories remportées';

  @override
  String get statsRoundsPlayed => 'Manches';

  @override
  String get statsAbandoned => 'Abandonnées';

  @override
  String get statsModeComparisonTitle => 'Modes & Niveaux IA';

  @override
  String get walletTitle => 'Portefeuille Virtuel';

  @override
  String get walletVirtualOnlyNotice =>
      'Pièces virtuelles uniquement — aucune valeur financière réelle.';

  @override
  String get walletTotalCoins => 'Total';

  @override
  String get walletAvailableCoins => 'Disponibles';

  @override
  String get walletReservedCoins => 'Réservées';

  @override
  String walletDailyRewardTitle(int amount) {
    return 'Récompense Quotidienne (+$amount pièces)';
  }

  @override
  String get walletDailyClaimNow => 'Récupérer mes pièces';

  @override
  String get walletDailyClaimedNext =>
      'Récupérée aujourd\'hui • Revenez demain (UTC)';

  @override
  String get walletTransactionsTitle => 'Historique des transactions';

  @override
  String get walletEmptyTransactions => 'Aucune transaction pour le moment.';

  @override
  String get stakeFree => 'Gratuit';

  @override
  String stakeCoinsLabel(int coins) {
    return '$coins pièces';
  }

  @override
  String get friendsTitle => 'Amis & Social';

  @override
  String get friendsMyCodeLabel => 'Mon Code Ami';

  @override
  String get friendsCodeCopied => 'Code ami copié !';

  @override
  String get friendsSearchHint => 'Rechercher par code (CHK-...) ou pseudo';

  @override
  String get friendsTabList => 'Amis';

  @override
  String get friendsTabRequests => 'Demandes';

  @override
  String get friendsTabBlocked => 'Bloqués';

  @override
  String get friendsEmptyList =>
      'Aucun ami pour l\'instant. Cherchez un code ami pour commencer !';

  @override
  String get friendsSendRequest => 'Ajouter';

  @override
  String get friendsAccept => 'Accepter';

  @override
  String get friendsDecline => 'Refuser';

  @override
  String get friendsCancel => 'Annuler';

  @override
  String get friendsRemove => 'Retirer';

  @override
  String get friendsBlock => 'Bloquer';

  @override
  String get friendsUnblock => 'Débloquer';

  @override
  String get friendsInviteMatch => 'Inviter à jouer';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'Aucune notification pour le moment.';

  @override
  String get notificationsMarkAllRead => 'Tout marquer lu';

  @override
  String get notifFriendRequestTitle => 'Nouvelle demande d\'ami';

  @override
  String notifFriendRequestBody(String name) {
    return '$name vous a envoyé une demande d\'ami.';
  }

  @override
  String get notifFriendAcceptedTitle => 'Demande d\'ami acceptée';

  @override
  String notifFriendAcceptedBody(String name) {
    return '$name fait désormais partie de vos amis.';
  }

  @override
  String get notifMatchInviteTitle => 'Invitation à une partie';

  @override
  String notifMatchInviteBody(String name, String mode, int target) {
    return '$name vous invite ($mode, $target pts).';
  }

  @override
  String get pushUnconfiguredNotice =>
      'Les notifications push arrière-plan nécessitent Firebase google-services.json ; les alertes Realtime sont actives.';

  @override
  String get chatTitle => 'Discussion de partie';

  @override
  String get chatInputHint => 'Écrire un message (240 car. max)...';

  @override
  String get chatEmpty =>
      'Aucun message. Cette discussion éphémère est effacée en fin de partie.';

  @override
  String get chatMutedBanner =>
      'Le chat en ligne est désactivé dans les Paramètres.';

  @override
  String get chatSendError => 'Impossible d\'envoyer le message.';

  @override
  String get setupTitle => 'NOUVELLE PARTIE';

  @override
  String get setupSubtitle => 'Chkobba Tunisienne Authentique';

  @override
  String get setupModeLabel => 'MODE';

  @override
  String get setupMode1v1 => '1 VS 1';

  @override
  String get setupMode2v2 => '2 VS 2';

  @override
  String get setupPlayerLabel => 'JOUEUR';

  @override
  String get setupPlayerHint => 'Votre pseudo';

  @override
  String get setupTimerLabel => 'CHRONO';

  @override
  String get setupTimerOff => 'Sans';

  @override
  String get setupTargetLabel => 'SCORE CIBLE';

  @override
  String get setupDifficultyLabel => 'DIFFICULTÉ IA';

  @override
  String get setupStartButton => 'JOUER';

  @override
  String get gameYourTurn => 'Votre tour';

  @override
  String get gameOpponentTurn => 'Tour adverse';

  @override
  String get gamePartnerLabel => 'Partenaire';

  @override
  String get gameExitTitle => 'Quitter la partie ?';

  @override
  String get gameExitBody =>
      'La partie en cours sera interrompue et les timers/IA arrêtés.';

  @override
  String get gameContinueButton => 'Continuer';

  @override
  String get gameLeaveButton => 'Quitter';

  @override
  String get gameNextRoundButton => 'Manche suivante';

  @override
  String get gamePlayAgainButton => 'Rejouer';

  @override
  String get gameBackHomeButton => 'Accueil';

  @override
  String get gameOpponentLeftTitle => 'Adversaire parti';

  @override
  String get gameOpponentLeftBody =>
      'Votre adversaire a quitté la partie ou expiré. Victoire attribuée.';

  @override
  String get gameReconnectingBanner => 'Reconnexion au serveur...';

  @override
  String get gameRematchWaiting => 'En attente de l\'adversaire...';

  @override
  String get gameWaitingRoomTitle => 'Salle d\'attente en ligne';

  @override
  String get gameWaitingShareCode => 'Partagez ce code :';

  @override
  String get gameQuickMatch => 'MATCH RAPIDE';

  @override
  String get gameCreateRoom => 'CRÉER UNE SALLE';

  @override
  String get gameJoinRoom => 'REJOINDRE PAR CODE';

  @override
  String get gameEnterCodeHint => 'Code à 6 caractères';

  @override
  String get profileTitle => 'Mon Profil';

  @override
  String get profileViewStatsButton => 'Voir les statistiques détaillées';

  @override
  String get historyEmptyTitle => 'Aucune partie jouée';

  @override
  String get historyEmptySubtitle =>
      'Lancez une partie rapide pour démarrer votre historique !';

  @override
  String get leaderboardTitle => 'Classement';

  @override
  String get leaderboardLoadError => 'Impossible de charger le classement.';

  @override
  String get leaderboardMeTag => 'Moi';

  @override
  String get rulesGoalTitle => 'Objectif';

  @override
  String get rulesGoalBody =>
      'Atteindre le score cible (11, 21 ou 31 points) avec au moins 2 points d\'avance en capturant les cartes de la table.';

  @override
  String get rulesDeckTitle => 'Le Jeu de 40 Cartes';

  @override
  String get rulesDeckBody =>
      'Jeu de 40 cartes françaises (Cœur ♥, Carreau ♦, Trèfle ♣, Pique ♠) :\n• As = 1\n• 2 à 7 = valeur nominale\n• Dame (Moujira / Q) = 8\n• Valet (Kawel / J) = 9\n• Roi (Ray / K) = 10';

  @override
  String get rulesPlayTitle => 'Comment Jouer';

  @override
  String get rulesPlayBody =>
      '1. Chaque joueur reçoit 3 cartes et 4 cartes sont posées sur la table.\n2. Une prise directe (même valeur) est prioritaire sur toute somme.\n3. Sinon, capturez 2+ cartes dont la somme égale votre carte.\n4. Déposez uniquement si aucune prise n\'est possible.';

  @override
  String get rulesChkobbaTitle => 'CHKOBBA !';

  @override
  String get rulesChkobbaBody =>
      'Vider toute la table rapporte +1 point Chkobba ! Attention : vider la table sur la toute dernière carte jouée de la manche ne donne pas de Chkobba.';

  @override
  String get rulesScoringTitle => 'Les 5 Catégories Officielles';

  @override
  String get rulesScoringBody =>
      '• Carta (Plus de cartes, 21+) : +1 pt\n• Dinari (Plus de Carreaux, 6+) : +1 pt\n• 7 de Dinari (El Haya) : +1 pt\n• Bermila (Plus de 7, puis départage aux 6) : +1 pt\n• Chaque Chkobba : +1 pt';

  @override
  String get rulesVictoryTitle => 'Gagner la Partie';

  @override
  String get rulesVictoryBody =>
      'Le premier joueur ou équipe (2v2) à atteindre le score cible (11, 21 ou 31) avec au moins 2 points d\'avance remporte le match !';

  @override
  String get tutorialStepLabel => 'POINTS CLÉS';

  @override
  String get tutorialPrev => 'Précédent';

  @override
  String get tutorialNext => 'Suivant';

  @override
  String get tutorialFinish => 'Terminer';
}
