// lib/features/game/presentation/pages/game_board_page.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/game_constants.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/services/app_settings_provider.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/services/profile_service.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../ai/ai_engine/ai_personality.dart';
import '../../../multiplayer/presentation/widgets/match_chat_sheet.dart';
import '../../../profile/data/services/statistics_service.dart';
import '../../../profile/domain/models/player_career_stats.dart';
import '../../../reactions/data/quick_message_service.dart';
import '../../../reactions/data/reaction_service.dart';
import '../../../reactions/domain/ai_reaction_policy.dart';
import '../../../reactions/domain/quick_message_models.dart';
import '../../../reactions/domain/reaction_models.dart';
import '../../domain/entities/card.dart' as game_card;
import '../../domain/entities/game_state.dart';
import '../../domain/usecases/calculate_score_usecase.dart';
import '../celebrations/special_event_controllers.dart';
import '../providers/game_provider.dart';
import '../widgets/card_dealing_animation.dart';
import '../widgets/chkobba_celebration_animation.dart';
import '../widgets/game_setup_dialog.dart';
import '../widgets/gameplay_landscape_metrics.dart';
import '../widgets/gameplay_seat_widgets.dart';
import '../widgets/gameplay_table_surface.dart';
import '../widgets/hayya_snake_animation.dart';
import '../widgets/live_score_hud.dart';
import '../widgets/playing_card_widget.dart';
import '../widgets/round_score_board.dart';
import '../widgets/seat_communication_overlays.dart';

class GameBoardPage extends StatefulWidget {
  final GameConfig? config;
  final AudioService? audioService;
  final bool autoStart;

  const GameBoardPage({
    super.key,
    this.config,
    this.audioService,
    this.autoStart = true,
  });

  @override
  State<GameBoardPage> createState() => _GameBoardPageState();
}

class _GameBoardPageState extends State<GameBoardPage>
    with TickerProviderStateMixin {
  late final AudioService _audioService;
  late final GameplaySpecialEventCoordinator _specialEvents;
  GameProvider? _gameProvider;

  final GlobalKey _tableZoneKey = GlobalKey();
  final Map<String, GlobalKey> _tableCardKeys = <String, GlobalKey>{};
  final ValueNotifier<Color?> _dragGlowColor = ValueNotifier<Color?>(null);
  final SeatAnchorRegistry _seatAnchors = SeatAnchorRegistry();
  final InMemorySessionChatController _sessionChat =
      InMemorySessionChatController();
  ReactionService? _fallbackReactionService;
  QuickMessageService? _fallbackQuickMessageService;
  CommsPopoverTab _activeCommsTab = CommsPopoverTab.none;

  // Continuous drag state (visual tracking only; legality delegated to GameProvider)
  game_card.Card? _draggingCard;
  final List<game_card.Card> _dragSelectedTargets = <game_card.Card>[];
  String? _lastHoveredCardId;
  bool _isDraggingOverTable = false;

  // Mid-round redeal & overlay state
  bool _showRedealAnimation = false;
  int _lastHumanHandCount = 0;
  int _lastTrackedSessionId = -1;
  bool _showingScoreBoard = false;
  bool _isExiting = false;

  // Synchronized Chkobba & Hayya celebration tracking (authoritative TurnOutcome)
  String? _lastCelebratedSessionTurnKey;
  Alignment _lastSevenDiamondsAlignment = const Alignment(0.0, 0.14);

  // Feedback hint banner
  String? _feedbackHint;
  Color _feedbackColor = AppColors.gold;
  Timer? _feedbackTimer;

  // Scheduled modal/animation guards
  bool _roundEndScheduled = false;
  bool _gameEndScheduled = false;
  bool _redealScheduled = false;

  // Reactions, live score breakdown history & career statistics deduplication
  final AIReactionPolicy _aiReactionPolicy = AIReactionPolicy();
  final CalculateScoreUseCase _scoreCalc = CalculateScoreUseCase();
  final List<ProvisionalRoundBreakdown> _completedRoundsHistory = [];
  int _lastRoundBreakdownRecorded = 0;
  int _lastAiReactionEpoch = -1;
  DateTime? _matchStartedAt;
  String? _recordedMatchId;

  @override
  void initState() {
    super.initState();
    _audioService = widget.audioService ?? AudioService();
    _specialEvents = GameplaySpecialEventCoordinator(
      vsync: this,
      audioService: _audioService,
      onSequenceStarted: _handleSpecialSequenceStarted,
      onAllSequencesIdle: _handleSpecialSequencesIdle,
    );
    unawaited(_specialEvents.preloadAll());
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isExiting) {
          _initAudioAndGame();
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _gameProvider = context.read<GameProvider>();
    _gameProvider?.setUiHandlesSpecialEventAudio(true);
  }

  void _handleSpecialSequenceStarted() {
    final gp = _gameProvider;
    if (gp != null && gp.isSessionActive) {
      gp.pauseTurnTimer();
      gp.setCelebrationHold(true);
    }
  }

  void _handleSpecialSequencesIdle() {
    final gp = _gameProvider;
    if (gp != null && gp.isSessionActive && !_isExiting) {
      gp.setCelebrationHold(false);
      if (gp.gameState?.isPlaying == true && !_showingScoreBoard) {
        gp.resumeTurnTimer();
      }
    }
    if (mounted && !_isExiting) {
      setState(() {});
    }
  }

  Future<void> _initAudioAndGame() async {
    final gp = context.read<GameProvider>();
    final cfg = widget.config;
    AppSettingsProvider? appSettings;
    ReactionService? reactionService;
    try {
      appSettings = context.read<AppSettingsProvider>();
    } catch (_) {}
    try {
      reactionService = context.read<ReactionService>();
    } catch (_) {}

    if (reactionService != null && mounted) {
      unawaited(reactionService.precacheAll(context));
    }

    unawaited(
      _audioService.initialize().then((_) {
        if (mounted && !_isExiting) {
          return _audioService.enterGame();
        }
      }),
    );

    _matchStartedAt = DateTime.now();
    await gp.startQuickGameVsAI(
      playerName: cfg?.playerName ?? context.l10n.termPlayer,
      aiDifficulty: cfg?.aiDifficulty ??
          appSettings?.defaultAiDifficulty ??
          GameConstants.aiMedium,
      aiPersonalityId: appSettings?.aiPersonality ?? 'respectful',
      targetScore: cfg?.targetScore ?? GameConstants.defaultTargetScore,
      turnTimeoutSeconds: cfg?.turnTimeoutSeconds ??
          appSettings?.effectiveTimeoutSeconds ??
          GameConstants.turnTimeout,
      waitForDealing: true,
      autoScheduleAITurn: true,
      isTeamMode: cfg?.isTeamMode ?? false,
      partnerName: context.l10n.gamePartnerLabel,
    );
  }

  ReactionService _resolveReactionService(
    BuildContext context, {
    bool listen = false,
  }) {
    try {
      return listen
          ? context.watch<ReactionService>()
          : context.read<ReactionService>();
    } catch (_) {
      return _fallbackReactionService ??= ReactionService();
    }
  }

  QuickMessageService _resolveQuickMessageService(
    BuildContext context, {
    bool listen = false,
  }) {
    try {
      return listen
          ? context.watch<QuickMessageService>()
          : context.read<QuickMessageService>();
    } catch (_) {
      return _fallbackQuickMessageService ??= QuickMessageService();
    }
  }

  void _clearSessionComms() {
    _sessionChat.clearSession();
    _fallbackReactionService?.clearAll();
    _fallbackQuickMessageService?.clearAll();
    if (mounted) {
      try {
        context.read<ReactionService>().clearAll();
      } catch (_) {}
      try {
        context.read<QuickMessageService>().clearAll();
      } catch (_) {}
    }
    _activeCommsTab = CommsPopoverTab.none;
  }

  @override
  void dispose() {
    _feedbackTimer?.cancel();
    _dragGlowColor.dispose();
    _specialEvents.dispose();
    _sessionChat.dispose();
    _fallbackReactionService?.dispose();
    _fallbackQuickMessageService?.dispose();

    final gp = _gameProvider;
    gp?.setUiHandlesSpecialEventAudio(false);
    gp?.setCelebrationHold(false);
    if (gp != null && gp.isSessionActive && !_isExiting) {
      unawaited(gp.endGameSession(reason: GameSessionEndReason.disposed));
    }
    super.dispose();
  }

  // ═════════════════════════════════════════════════════════════════════
  //  EXIT & SESSION TERMINATION
  // ═════════════════════════════════════════════════════════════════════

  Future<void> _handleBackOrExitRequest() async {
    if (_isExiting) return;
    final gp = context.read<GameProvider>();
    if (!gp.isSessionActive || gp.gameState?.isGameOver == true) {
      await _exitToLobby(reason: GameSessionEndReason.backButton);
      return;
    }
    _showExitConfirmation(reason: GameSessionEndReason.backButton);
  }

  Future<void> _exitToLobby({
    required GameSessionEndReason reason,
  }) async {
    if (_isExiting) return;
    _isExiting = true;
    _feedbackTimer?.cancel();
    unawaited(_specialEvents.cancelAll(stopAudio: true));
    _resetDragState(clearProviderSelection: false);

    final gp = context.read<GameProvider>();
    final gs = gp.gameState;
    if (gs != null &&
        gp.isSessionActive &&
        !gs.isGameOver &&
        gs.captureHistory.isNotEmpty) {
      unawaited(_recordMatchResultOnce(gp, gs, abandoned: true));
    }
    _clearSessionComms();

    await gp.endGameSession(reason: reason);

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _showExitConfirmation({
    GameSessionEndReason reason = GameSessionEndReason.exit,
  }) {
    final gp = context.read<GameProvider>();
    final isRed = context.read<ThemeProvider>().isRedTheme;
    final l10n = context.l10n;
    gp.pauseTurnTimer();

    showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final bg = isRed ? const Color(0xFF230F1D) : Colors.white;
        final txt = isRed ? Colors.white : const Color(0xFF1A1016);
        final sub = isRed ? Colors.white70 : const Color(0xFF5D4C55);
        return AlertDialog(
          backgroundColor: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color:
                  (isRed ? AppColors.gold : AppColors.primaryRed).withAlpha(70),
            ),
          ),
          title: Text(l10n.gameExitTitle, style: TextStyle(color: txt)),
          content: Text(
            l10n.gameExitBody,
            style: TextStyle(color: sub),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _audioService.playButtonTap();
                Navigator.of(dialogContext).pop(false);
              },
              child: Text(
                l10n.gameContinueButton,
                style: TextStyle(
                  color: isRed ? AppColors.gold : AppColors.primaryRed,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                _audioService.playButtonTap();
                Navigator.of(dialogContext).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
              ),
              child: Text(l10n.gameLeaveButton),
            ),
          ],
        );
      },
    ).then((confirmed) {
      if (!mounted) return;
      if (confirmed == true) {
        unawaited(_exitToLobby(reason: reason));
      } else {
        context.read<GameProvider>().resumeTurnTimer();
      }
    });
  }

  // ═════════════════════════════════════════════════════════════════════
  //  DRAG-AND-DROP CAPTURE & TAP INTERACTION
  // ═════════════════════════════════════════════════════════════════════

  GlobalKey _keyForTableCard(String cardId) =>
      _tableCardKeys.putIfAbsent(cardId, GlobalKey.new);

  void _syncTableCardKeys(List<game_card.Card> tableCards) {
    final activeIds = tableCards.map((c) => c.id).toSet();
    _tableCardKeys.removeWhere((id, _) => !activeIds.contains(id));
    if (activeIds.contains('7_diamonds')) {
      _captureSevenDiamondsOrigin();
    }
  }

  void _captureSevenDiamondsOrigin() {
    final key = _tableCardKeys['7_diamonds'];
    final box = key?.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !mounted) return;
    final screen = MediaQuery.maybeOf(context)?.size;
    if (screen == null || screen.width <= 0 || screen.height <= 0) return;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    final alignX = ((center.dx / screen.width) * 2.0 - 1.0).clamp(-0.65, 0.65);
    final alignY = ((center.dy / screen.height) * 2.0 - 1.0).clamp(-0.45, 0.55);
    _lastSevenDiamondsAlignment = Alignment(alignX, alignY);
  }

  MascotCharacter _resolveHumanMascot() {
    AppSettingsProvider? appSettings;
    ProfileService? profile;
    try {
      appSettings = context.read<AppSettingsProvider>();
    } catch (_) {}
    try {
      profile = context.read<ProfileService>();
    } catch (_) {}
    return MascotCharacter.fromId(
      appSettings?.preferredMascot,
      genderFallback: profile?.gender ?? _audioService.voiceGender,
    );
  }

  /// Deterministic mascot character per player seat so reactions and Chkobba /
  /// Hayya voice speakers stay 100% consistent without random speaker switching.
  MascotCharacter _mascotForPlayerId(String playerId, GameState gameState) {
    final humanMascot = _resolveHumanMascot();
    final idx = gameState.players.indexWhere((p) => p.id == playerId);
    if (idx <= 0 || (gameState.isTeamMode && idx == 2)) {
      return humanMascot;
    }
    return humanMascot.opposite;
  }

  void _showTransientHint(String message, Color color) {
    _feedbackTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _feedbackHint = message;
      _feedbackColor = color;
    });
    _feedbackTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) {
        setState(() => _feedbackHint = null);
      }
    });
  }

  void _onDragStarted(game_card.Card card, GameProvider gp) {
    if (!gp.isSessionActive ||
        gp.sessionPhase != GameSessionPhase.playing ||
        gp.isProcessing ||
        gp.gameState?.isHumanTurn != true) {
      return;
    }

    setState(() {
      _draggingCard = card;
      _dragSelectedTargets.clear();
      _lastHoveredCardId = null;
      _isDraggingOverTable = false;
    });
    gp.clearSelection();
    _refreshDragGlow(card, gp);
  }

  void _onDragUpdate(
    game_card.Card handCard,
    Offset globalPosition,
    GameProvider gp,
  ) {
    if (_draggingCard != handCard || gp.gameState == null) return;

    final tableBox =
        _tableZoneKey.currentContext?.findRenderObject() as RenderBox?;
    bool insideTable = false;
    if (tableBox != null && tableBox.hasSize) {
      final topLeft = tableBox.localToGlobal(Offset.zero);
      final tableRect = (topLeft & tableBox.size).inflate(12.0);
      insideTable = tableRect.contains(globalPosition);
    }

    game_card.Card? hoveredCard;
    if (insideTable) {
      for (final tableCard in gp.gameState!.tableCards) {
        final key = _tableCardKeys[tableCard.id];
        final box = key?.currentContext?.findRenderObject() as RenderBox?;
        if (box == null || !box.hasSize) continue;
        final pos = box.localToGlobal(Offset.zero);
        final hitRect = (pos & box.size).inflate(6.0);
        if (hitRect.contains(globalPosition)) {
          hoveredCard = tableCard;
          break;
        }
      }
    }

    var selectionChanged = false;
    if (hoveredCard != null && hoveredCard.id != _lastHoveredCardId) {
      _lastHoveredCardId = hoveredCard.id;
      if (_dragSelectedTargets.contains(hoveredCard)) {
        _dragSelectedTargets.remove(hoveredCard);
      } else {
        _dragSelectedTargets.add(hoveredCard);
      }
      unawaited(HapticFeedback.selectionClick());
      selectionChanged = true;
    } else if (hoveredCard == null) {
      _lastHoveredCardId = null;
    }

    if (selectionChanged || insideTable != _isDraggingOverTable) {
      setState(() {
        _isDraggingOverTable = insideTable;
      });
      if (selectionChanged) {
        gp.setSelectedTableCards(_dragSelectedTargets);
      }
      _refreshDragGlow(handCard, gp);
    }
  }

  void _refreshDragGlow(game_card.Card handCard, GameProvider gp) {
    final isLegal = gp.canPlayWithSelection(
      playedCard: handCard,
      selectedTableCards: _dragSelectedTargets,
    );
    if (isLegal) {
      _dragGlowColor.value = const Color(0xFF2ECC71);
      return;
    }

    if (_dragSelectedTargets.isEmpty) {
      _dragGlowColor.value = AppColors.gold;
      return;
    }

    final currentSum =
        _dragSelectedTargets.fold<int>(0, (sum, c) => sum + c.value);
    final options = gp.getPossibleCaptures(handCard);
    final hasSingleMatchPriority =
        options != null && options.singleMatches.isNotEmpty;

    if (hasSingleMatchPriority && _dragSelectedTargets.length > 1 ||
        currentSum > handCard.value) {
      _dragGlowColor.value = const Color(0xFFE53935);
    } else if (currentSum < handCard.value) {
      _dragGlowColor.value = const Color(0xFFFFB300);
    } else {
      _dragGlowColor.value = const Color(0xFFE53935);
    }
  }

  void _onDragEndOrCanceled(GameProvider gp) {
    // Wait a microtask if DragTarget hasn't consumed onAcceptWithDetails yet
    if (_draggingCard == null) return;
    _resetDragState(clearProviderSelection: true, gameProvider: gp);
  }

  void _resetDragState({
    bool clearProviderSelection = false,
    GameProvider? gameProvider,
  }) {
    _dragGlowColor.value = null;
    if (clearProviderSelection) {
      gameProvider?.clearSelection();
    }
    if (!mounted) {
      _draggingCard = null;
      _dragSelectedTargets.clear();
      _lastHoveredCardId = null;
      _isDraggingOverTable = false;
      return;
    }
    setState(() {
      _draggingCard = null;
      _dragSelectedTargets.clear();
      _lastHoveredCardId = null;
      _isDraggingOverTable = false;
    });
  }

  Future<void> _handleDragDroppedOnTable(
    game_card.Card handCard,
    GameProvider gp,
  ) async {
    final draggedTargets = List<game_card.Card>.from(_dragSelectedTargets);
    _resetDragState(clearProviderSelection: false);

    if (!gp.isSessionActive ||
        gp.sessionPhase != GameSessionPhase.playing ||
        gp.isProcessing ||
        gp.gameState?.isHumanTurn != true) {
      return;
    }

    if (draggedTargets.isNotEmpty) {
      final isLegal = gp.canPlayWithSelection(
        playedCard: handCard,
        selectedTableCards: draggedTargets,
      );
      if (isLegal) {
        await gp.playCard(
          handCard,
          overrideSelectedCards: draggedTargets,
          triggerAiTurn: true,
        );
      } else {
        gp.clearSelection();
        final options = gp.getPossibleCaptures(handCard);
        if (options != null &&
            options.singleMatches.isNotEmpty &&
            draggedTargets.length > 1) {
          _showTransientHint(
            'Capture simple prioritaire (${options.singleMatches.first.rank})',
            const Color(0xFFE53935),
          );
        } else {
          _showTransientHint(
            'Somme invalide ou incomplète',
            const Color(0xFFFFB300),
          );
        }
      }
      return;
    }

    // No table card touched during drag: drop legally if no capture required,
    // or auto-execute if there is one unambiguous single-card rank match.
    final options = gp.getPossibleCaptures(handCard);
    if (options == null || !options.canCapture) {
      await gp.playCard(
        handCard,
        overrideSelectedCards: const [],
        triggerAiTurn: true,
      );
    } else if (options.singleMatches.length == 1 &&
        options.sumCombinations.isEmpty) {
      await gp.playCard(
        handCard,
        overrideSelectedCards: [options.singleMatches.first],
        triggerAiTurn: true,
      );
    } else {
      gp.clearSelection();
      _showTransientHint(
        'Glissez sur les cartes à capturer !',
        AppColors.gold,
      );
    }
  }

  Future<void> _handleHandCardTap(
    game_card.Card card,
    GameProvider gp,
  ) async {
    if (!gp.isSessionActive ||
        gp.sessionPhase != GameSessionPhase.playing ||
        gp.isProcessing ||
        gp.gameState?.isHumanTurn != true) {
      return;
    }

    final currentSelected = List<game_card.Card>.from(gp.selectedCards);
    if (currentSelected.isNotEmpty) {
      final isLegal = gp.canPlayWithSelection(
        playedCard: card,
        selectedTableCards: currentSelected,
      );
      if (isLegal) {
        await gp.playCard(
          card,
          overrideSelectedCards: currentSelected,
          triggerAiTurn: true,
        );
      } else {
        _showTransientHint(
          'Sélection incompatible avec cette carte',
          const Color(0xFFE53935),
        );
      }
      return;
    }

    final options = gp.getPossibleCaptures(card);
    if (options == null || !options.canCapture) {
      await gp.playCard(
        card,
        overrideSelectedCards: const [],
        triggerAiTurn: true,
      );
      return;
    }

    if (options.singleMatches.length == 1) {
      await gp.playCard(
        card,
        overrideSelectedCards: [options.singleMatches.first],
        triggerAiTurn: true,
      );
    } else if (options.singleMatches.isEmpty &&
        options.sumCombinations.length == 1) {
      await gp.playCard(
        card,
        overrideSelectedCards: options.sumCombinations.first,
        triggerAiTurn: true,
      );
    } else {
      _showTransientHint(
        'Touchez ou glissez sur les cartes à capturer',
        AppColors.gold,
      );
    }
  }

  // ═════════════════════════════════════════════════════════════════════
  //  BUILD & STATE COORDINATION
  // ═════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final isRed = themeProvider.isRedTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleBackOrExitRequest());
        }
      },
      child: Consumer<GameProvider>(
        builder: (context, gp, _) {
          final gameState = gp.gameState;
          if (gameState == null) {
            return _buildLoadingScreen(isRed);
          }

          _syncSessionTracking(gp, gameState);
          _syncTableCardKeys(gameState.tableCards);
          _scheduleStateOverlays(gp, gameState, isRed);

          final isDealingActive = gp.isDealing &&
              (gameState.players[0].hand.isNotEmpty ||
                  gameState.tableCards.isNotEmpty);
          final isRedealActive =
              _showRedealAnimation && gameState.players[0].hand.isNotEmpty;

          final seats = SeatLayoutResolver.resolve(
            gameState: gameState,
            localPlayerId: gameState.players[0].id,
          );
          final reactionService = _resolveReactionService(context);
          final quickMessageService = _resolveQuickMessageService(context);

          AppSettingsProvider? appSettings;
          try {
            appSettings = context.watch<AppSettingsProvider>();
          } catch (_) {}
          final reactionsEnabled = appSettings?.reactionsEnabled ?? true;
          final reducedMotion = appSettings?.reducedMotion ?? false;
          final activeLocaleCode =
              Localizations.maybeLocaleOf(context)?.languageCode ?? 'fr';

          return Scaffold(
            body: Container(
              decoration: BoxDecoration(
                gradient: isRed
                    ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFF8B1538),
                          Color(0xFF5D0F28),
                          Color(0xFF3D0A1A),
                        ],
                      )
                    : AppColors.whiteGradient,
              ),
              child: Stack(
                children: [
                  SafeArea(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final metrics = GameplayLandscapeMetrics.compute(
                          maxWidth: constraints.maxWidth,
                          maxHeight: constraints.maxHeight,
                          isTeamMode: gameState.isTeamMode,
                          tableCardCount: gameState.tableCards.length,
                          handCardCount: gameState.players[0].hand.length,
                        );
                        final topSeat = seats[TableSeatPosition.top];
                        final leftSeat = seats[TableSeatPosition.left];
                        final rightSeat = seats[TableSeatPosition.right];
                        final bottomSeat = seats[TableSeatPosition.bottom]!;

                        return Stack(
                          key: _seatAnchors.boardStackKey,
                          clipBehavior: Clip.none,
                          children: [
                            Column(
                              children: [
                                _buildTopBar(
                                  gameState: gameState,
                                  gp: gp,
                                  topSeat: topSeat,
                                  isRed: isRed,
                                  metrics: metrics,
                                  reactionsEnabled: reactionsEnabled,
                                ),
                                Expanded(
                                  child: Row(
                                    children: [
                                      if (gameState.isTeamMode &&
                                          leftSeat != null)
                                        Padding(
                                          padding: EdgeInsets.only(
                                            left: metrics.isUltraCompact ? 3 : 6,
                                          ),
                                          child: SideOpponentSeatPanel(
                                            key: _seatAnchors
                                                .keyFor(TableSeatPosition.left),
                                            seat: leftSeat,
                                            isRedTheme: isRed,
                                            metrics: metrics,
                                          ),
                                        ),
                                      Expanded(
                                        child: _buildGameTable(
                                          gameState: gameState,
                                          gp: gp,
                                          isRed: isRed,
                                          metrics: metrics,
                                          hideTableCards: isDealingActive,
                                        ),
                                      ),
                                      if (gameState.isTeamMode &&
                                          rightSeat != null)
                                        Padding(
                                          padding: EdgeInsets.only(
                                            right:
                                                metrics.isUltraCompact ? 3 : 6,
                                          ),
                                          child: SideOpponentSeatPanel(
                                            key: _seatAnchors.keyFor(
                                                TableSeatPosition.right),
                                            seat: rightSeat,
                                            isRedTheme: isRed,
                                            metrics: metrics,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                _buildBottomBar(
                                  gameState: gameState,
                                  gp: gp,
                                  bottomSeat: bottomSeat,
                                  isRed: isRed,
                                  metrics: metrics,
                                  reactionsEnabled: reactionsEnabled,
                                  hideCards: isDealingActive || isRedealActive,
                                ),
                              ],
                            ),

                            // Seat-originated animated reactions (multi-seat, non-blocking)
                            SeatOriginatedReactionLayer(
                              gameState: gameState,
                              localPlayerId: gameState.players[0].id,
                              reactionService: reactionService,
                              seatAnchors: _seatAnchors,
                              metrics: metrics,
                              isRedTheme: isRed,
                              reducedMotion: reducedMotion,
                            ),

                            // Seat-originated quick speech bubbles (RTL/LTR, directional tails)
                            SeatQuickSpeechBubbleLayer(
                              gameState: gameState,
                              localPlayerId: gameState.players[0].id,
                              quickMessageService: quickMessageService,
                              reactionService: reactionService,
                              seatAnchors: _seatAnchors,
                              metrics: metrics,
                              isRedTheme: isRed,
                              reducedMotion: reducedMotion,
                            ),

                            // Unified non-blocking Reactions / Quick Phrases popover
                            if (_activeCommsTab != CommsPopoverTab.none)
                              GameplayCommsPopover(
                                activeTab: _activeCommsTab,
                                character: _resolveHumanMascot(),
                                isRedTheme: isRed,
                                reducedMotion: reducedMotion,
                                metrics: metrics,
                                activeLocaleCode: activeLocaleCode,
                                reactionCooldownMs: reactionService
                                    .remainingCooldownMs(gameState.players[0].id),
                                quickMessageCooldownMs: quickMessageService
                                    .remainingCooldownMs(gameState.players[0].id),
                                onSelectReaction: (id) {
                                  _sendLocalReaction(
                                    gameState: gameState,
                                    reactionId: id,
                                    reactionsEnabled: reactionsEnabled,
                                  );
                                },
                                onSelectQuickPhrase: (phraseId, langCode) {
                                  _sendLocalQuickPhrase(
                                    gameState: gameState,
                                    phraseId: phraseId,
                                    languageCode: langCode,
                                  );
                                },
                                onDismiss: () {
                                  setState(
                                    () => _activeCommsTab = CommsPopoverTab.none,
                                  );
                                },
                              ),
                          ],
                        );
                      },
                    ),
                  ),

                  // Initial round dealing over real table
                  if (isDealingActive)
                    Positioned.fill(
                      child: CardDealingAnimation(
                        key: ValueKey(
                          'deal_${gp.activeSessionId}_r${gameState.roundNumber}',
                        ),
                        playerCards: gameState.players[0].hand,
                        aiCards: seats[TableSeatPosition.top]?.player.hand ??
                            gameState.players[1].hand,
                        leftOpponentCards:
                            seats[TableSeatPosition.left]?.player.hand ??
                                const [],
                        rightOpponentCards:
                            seats[TableSeatPosition.right]?.player.hand ??
                                const [],
                        tableCards: gameState.tableCards,
                        isRedTheme: isRed,
                        isRedeal: false,
                        audioService: _audioService,
                        onComplete: () => _onInitialDealComplete(gp),
                      ),
                    ),

                  // Mid-round hand redeal over existing felt table
                  if (!isDealingActive && isRedealActive)
                    Positioned.fill(
                      child: CardDealingAnimation(
                        key: ValueKey(
                          'redeal_${gp.activeSessionId}_r${gameState.roundNumber}_${gameState.captureHistory.length}',
                        ),
                        playerCards: gameState.players[0].hand,
                        aiCards: seats[TableSeatPosition.top]?.player.hand ??
                            gameState.players[1].hand,
                        leftOpponentCards:
                            seats[TableSeatPosition.left]?.player.hand ??
                                const [],
                        rightOpponentCards:
                            seats[TableSeatPosition.right]?.player.hand ??
                                const [],
                        tableCards: const [],
                        isRedTheme: isRed,
                        isRedeal: true,
                        audioService: _audioService,
                        onComplete: () => _onRedealComplete(gp),
                      ),
                    ),

                  // Synchronized Chkobba & Hayya audiovisual overlays
                  Positioned.fill(
                    child: ListenableBuilder(
                      listenable: _specialEvents,
                      builder: (context, _) {
                        final event = _specialEvents.activeEvent;
                        final anim = _specialEvents.activeAnimation;
                        if (event == null || anim == null) {
                          return const SizedBox.shrink();
                        }
                        if (event.kind == SpecialEventKind.chkobba) {
                          return ChkobbaCelebrationAnimation(
                            progress: anim,
                            payload: event,
                            reducedMotion: reducedMotion,
                            isRedTheme: isRed,
                          );
                        }
                        return HayyaSnakeAnimation(
                          progress: anim,
                          payload: event,
                          reducedMotion: reducedMotion,
                          isRedTheme: isRed,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _toggleCommsTab(CommsPopoverTab tab) {
    _audioService.playButtonTap();
    setState(() {
      _activeCommsTab =
          _activeCommsTab == tab ? CommsPopoverTab.none : tab;
    });
  }

  void _sendLocalReaction({
    required GameState gameState,
    required ReactionId reactionId,
    required bool reactionsEnabled,
  }) {
    final human = gameState.players[0];
    final reactionService = _resolveReactionService(context);
    reactionService.triggerLocalReaction(
      senderId: human.id,
      senderName: human.name,
      reactionId: reactionId,
      character: _resolveHumanMascot(),
      reactionsEnabled: reactionsEnabled,
    );
    setState(() => _activeCommsTab = CommsPopoverTab.none);
  }

  void _sendLocalQuickPhrase({
    required GameState gameState,
    required QuickPhraseId phraseId,
    required String languageCode,
  }) {
    final human = gameState.players[0];
    final quickService = _resolveQuickMessageService(context);
    quickService.triggerLocalQuickMessage(
      senderId: human.id,
      senderName: human.name,
      phraseId: phraseId,
      languageCode: languageCode,
    );
    setState(() => _activeCommsTab = CommsPopoverTab.none);
  }

  void _openOfflineMatchChat(GameState gameState, bool isRed) {
    _audioService.playButtonTap();
    if (_activeCommsTab != CommsPopoverTab.none) {
      setState(() => _activeCommsTab = CommsPopoverTab.none);
    }
    final human = gameState.players[0];
    _sessionChat.updateLocalIdentity(
      senderId: human.id,
      senderName: human.name,
    );
    unawaited(
      MatchChatSheet.show(
        context: context,
        matchId: 'offline_$_lastTrackedSessionId',
        currentUserId: human.id,
        currentUserName: human.name,
        isRedTheme: isRed,
        chatMuted: false,
        blockedUserIds: const {},
        gateway: _sessionChat,
      ),
    );
  }

  void _syncSessionTracking(GameProvider gp, GameState gameState) {
    final sessionId = gp.activeSessionId ?? -1;
    _sessionChat.updateLocalIdentity(
      senderId: gameState.players[0].id,
      senderName: gameState.players[0].name,
    );

    if (sessionId != _lastTrackedSessionId) {
      _lastTrackedSessionId = sessionId;
      _lastHumanHandCount = gameState.players[0].hand.length;
      _lastCelebratedSessionTurnKey = null;
      _lastAiReactionEpoch = -1;
      _lastRoundBreakdownRecorded = 0;
      _completedRoundsHistory.clear();
      _recordedMatchId = null;
      _matchStartedAt = DateTime.now();
      _aiReactionPolicy.reset();
      _specialEvents.resetSessionHistory();
      unawaited(_specialEvents.cancelAll(stopAudio: false));
      _sessionChat.clearSession();
      _activeCommsTab = CommsPopoverTab.none;
      _showRedealAnimation = false;
      _roundEndScheduled = false;
      _gameEndScheduled = false;
      _redealScheduled = false;
      _showingScoreBoard = false;
    }

    // Trigger AI context reaction at most once per turnEpoch from the acting seat
    final outcome = gp.lastTurnOutcome;
    if (outcome != null &&
        outcome.sessionId == sessionId &&
        outcome.turnEpoch != _lastAiReactionEpoch &&
        !_isExiting) {
      _lastAiReactionEpoch = outcome.turnEpoch;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _isExiting) return;
        AppSettingsProvider? appSettings;
        try {
          appSettings = context.read<AppSettingsProvider>();
        } catch (_) {}
        final reactionsEnabled = appSettings?.reactionsEnabled ?? true;
        final personality =
            AiPersonality.fromId(appSettings?.aiPersonality ?? 'respectful');
        final reactionService = _resolveReactionService(context);
        final quickService = _resolveQuickMessageService(context);

        final sender = outcome.byAI && outcome.actorPlayerId.isNotEmpty
            ? (gameState.getPlayerById(outcome.actorPlayerId) ??
                (gameState.players.length > 1
                    ? gameState.players[1]
                    : gameState.players[0]))
            : (gameState.players.length > 1
                ? gameState.players[1]
                : gameState.players[0]);
        final mascot = _mascotForPlayerId(sender.id, gameState);
        final aiReaction = _aiReactionPolicy.evaluateTurnOutcome(
          outcome: outcome,
          state: gameState,
          personality: personality,
          aiPlayerId: sender.id,
          reactionsEnabled: reactionsEnabled,
          mascot: mascot,
        );
        if (aiReaction != null) {
          reactionService.triggerLocalReaction(
            senderId: sender.id,
            senderName: sender.name,
            reactionId: aiReaction,
            character: mascot,
            reactionsEnabled: reactionsEnabled,
            byAI: true,
          );
        }
        if (reactionsEnabled &&
            outcome.byAI &&
            (outcome.isChkobba || outcome.isElHaya)) {
          final localeCode =
              Localizations.maybeLocaleOf(context)?.languageCode ?? 'aeb';
          final phrase =
              outcome.isElHaya ? QuickPhraseId.hayyaLina : QuickPhraseId.saha;
          quickService.triggerLocalQuickMessage(
            senderId: sender.id,
            senderName: sender.name,
            phraseId: phrase,
            languageCode: localeCode,
            byAI: true,
          );
        }
      });
    }
  }

  void _scheduleStateOverlays(
    GameProvider gp,
    GameState gameState,
    bool isRed,
  ) {
    // 1. Mid-round redeal: hand went 0 -> 3 while actively playing
    final currentHandCount = gameState.players[0].hand.length;
    if (_lastHumanHandCount == 0 &&
        currentHandCount > 0 &&
        gp.sessionPhase == GameSessionPhase.playing &&
        !gp.isDealing &&
        !_showRedealAnimation &&
        !_showingScoreBoard &&
        !_redealScheduled) {
      _redealScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _redealScheduled = false;
        if (mounted &&
            !_showRedealAnimation &&
            gp.isSessionActive &&
            gp.sessionPhase == GameSessionPhase.playing) {
          gp.pauseTurnTimer();
          setState(() => _showRedealAnimation = true);
        }
      });
    }
    _lastHumanHandCount = currentHandCount;

    // 2. Authoritative Chkobba & Hayya synchronized celebrations (from TurnOutcome)
    final outcome = gp.lastTurnOutcome;
    final outcomeKey = outcome != null
        ? '${outcome.sessionId}_${outcome.turnEpoch}'
        : null;
    if (outcome != null &&
        outcome.sessionId == gp.activeSessionId &&
        (outcome.isChkobba || outcome.isElHaya) &&
        outcomeKey != _lastCelebratedSessionTurnKey &&
        !_isExiting) {
      _lastCelebratedSessionTurnKey = outcomeKey;
      final actorId = outcome.actorPlayerId.isNotEmpty
          ? outcome.actorPlayerId
          : (outcome.byAI ? gameState.players[1].id : gameState.players[0].id);
      final actor = gameState.getPlayerById(actorId) ??
          (outcome.byAI ? gameState.players[1] : gameState.players[0]);
      final character = _mascotForPlayerId(actor.id, gameState);
      final isPositiveForLocal = actor.id == gameState.players[0].id ||
          (gameState.isTeamMode &&
              gameState.players.length > 2 &&
              actor.id == gameState.players[2].id);
      final hayyaOrigin = _lastSevenDiamondsAlignment;

      // Hold AI turn immediately so it waits for the celebration sequence
      if (gameState.isPlaying) {
        gp.pauseTurnTimer();
        gp.setCelebrationHold(true);
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !gp.isSessionActive || _isExiting) return;
        if (outcome.isChkobba) {
          _specialEvents.enqueue(
            SpecialEventPayload(
              eventId: '${outcomeKey}_chkobba',
              kind: SpecialEventKind.chkobba,
              character: character,
              isPositiveForLocal: isPositiveForLocal,
              actorName: actor.name,
              playedCard: outcome.playedCard,
              capturedCards: outcome.capturedCards,
            ),
          );
        }
        if (outcome.isElHaya) {
          _specialEvents.enqueue(
            SpecialEventPayload(
              eventId: '${outcomeKey}_hayya',
              kind: SpecialEventKind.hayya,
              character: character,
              isPositiveForLocal: isPositiveForLocal,
              actorName: actor.name,
              playedCard: outcome.playedCard,
              capturedCards: outcome.capturedCards,
              originAlignment: hayyaOrigin,
            ),
          );
        }
      });
    }

    final pendingSpecialOutcome = outcome != null &&
        outcome.sessionId == gp.activeSessionId &&
        (outcome.isChkobba || outcome.isElHaya) &&
        _specialEvents.isPlaying;

    // 3. Round end scoreboard (waits for any active Hayya celebration to finish)
    if (gameState.isRoundOver &&
        !_showingScoreBoard &&
        !_roundEndScheduled &&
        !_specialEvents.isPlaying &&
        !pendingSpecialOutcome) {
      _roundEndScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _roundEndScheduled = false;
        if (mounted &&
            !_showingScoreBoard &&
            !_isExiting &&
            !_specialEvents.isPlaying &&
            gp.isSessionActive) {
          _showRoundEndScore(gp, isRed: isRed);
        }
      });
    }

    // 4. Match end scoreboard (waits for any active Hayya celebration to finish)
    if (gameState.isGameOver &&
        !_showingScoreBoard &&
        !_gameEndScheduled &&
        !_specialEvents.isPlaying &&
        !pendingSpecialOutcome) {
      _gameEndScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _gameEndScheduled = false;
        if (mounted &&
            !_showingScoreBoard &&
            !_isExiting &&
            !_specialEvents.isPlaying &&
            gp.isSessionActive) {
          _showGameEndDialog(gp, isRed: isRed);
        }
      });
    }
  }

  void _onInitialDealComplete(GameProvider gp) {
    if (!mounted || _isExiting) return;
    gp.completeDealing(expectedSessionId: gp.activeSessionId);
  }

  void _onRedealComplete(GameProvider gp) {
    if (!mounted || _isExiting) return;
    setState(() => _showRedealAnimation = false);
    gp.resumeTurnTimer();
  }

  void _showRoundEndScore(
    GameProvider gp, {
    required bool isRed,
  }) {
    final gameState = gp.gameState;
    if (gameState == null) return;
    _showingScoreBoard = true;
    gp.pauseTurnTimer();

    if (_lastRoundBreakdownRecorded < gameState.roundNumber) {
      _lastRoundBreakdownRecorded = gameState.roundNumber;
      _completedRoundsHistory
          .add(_scoreCalc.calculateProvisionalBreakdown(gameState));
    }

    final human = gameState.players[0];
    final ai = gameState.players[1];
    final humanTeam = gameState.isTeamMode ? gameState.teams[0] : null;
    final opponentTeam = gameState.isTeamMode ? gameState.teams[1] : null;
    final humanScore = humanTeam?.score ?? human.score;
    final opponentScore = opponentTeam?.score ?? ai.score;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => RoundScoreBoard(
        humanPlayer: human,
        aiPlayer: ai,
        humanTeam: humanTeam,
        opponentTeam: opponentTeam,
        isGameEnd: false,
        isHumanWinner: humanScore >= opponentScore,
        isRedTheme: isRed,
        onContinue: () {
          Navigator.of(dialogContext).pop();
          if (!mounted || _isExiting) return;
          _showingScoreBoard = false;
          _lastCelebratedSessionTurnKey = null;
          gp.startNextRound(waitForDealing: true);
        },
      ),
    );
  }

  Future<void> _recordMatchResultOnce(
    GameProvider gp,
    GameState gameState, {
    required bool abandoned,
  }) async {
    final sessionKey =
        'offline_${gp.activeSessionId ?? 0}_${_matchStartedAt?.millisecondsSinceEpoch ?? 0}';
    if (_recordedMatchId == sessionKey) return;
    _recordedMatchId = sessionKey;

    try {
      final statsService = context.read<StatisticsService>();
      final human = gameState.players[0];
      final ai = gameState.players[1];
      final humanTeam = gameState.isTeamMode ? gameState.teams[0] : null;
      final opponentTeam = gameState.isTeamMode ? gameState.teams[1] : null;
      final pScore = humanTeam?.score ?? human.score;
      final oScore = opponentTeam?.score ?? ai.score;
      final isHumanWinner = gameState.isTeamMode
          ? (humanTeam != null && humanTeam.id == gameState.winnerTeamId)
          : (gameState.winnerPlayerId == human.id);

      final roundBreak = _scoreCalc.calculateProvisionalBreakdown(gameState);
      final sideA = roundBreak.sides.isNotEmpty ? roundBreak.sides[0] : null;

      await statsService.recordMatchResult(
        MatchResultRecord(
          matchId: sessionKey,
          source: 'offline',
          mode: gameState.isTeamMode ? '2v2' : '1v1',
          aiDifficulty: gp.aiDifficulty,
          outcome: abandoned ? 'abandoned' : (isHumanWinner ? 'win' : 'loss'),
          playerScore: pScore,
          opponentScore: oScore,
          targetScore: gameState.targetScore,
          roundsPlayed: gameState.roundNumber,
          cardsCaptured:
              humanTeam?.totalCapturedCards ?? human.capturedCardCount,
          chkobbas: humanTeam?.chkobbas ?? human.chkobbas,
          hasElHaya: humanTeam?.hasSevenOfDiamonds ?? human.hasSevenOfDiamonds,
          cartaPoints: sideA?.provisionalScore.carta ?? 0,
          dinariPoints: sideA?.provisionalScore.dinari ?? 0,
          elHayaPoints: sideA?.provisionalScore.sevenOfDiamonds ?? 0,
          bermilaPoints: sideA?.provisionalScore.bermila ?? 0,
          highestRoundScore: pScore,
          durationSeconds: _matchStartedAt == null
              ? 0
              : DateTime.now().difference(_matchStartedAt!).inSeconds,
          playedAt: DateTime.now(),
        ),
      );
    } catch (_) {
      // Widget tests without StatisticsService ignore recording.
    }
  }

  void _showGameEndDialog(
    GameProvider gp, {
    required bool isRed,
  }) {
    final gameState = gp.gameState;
    if (gameState == null) return;
    _showingScoreBoard = true;
    gp.pauseTurnTimer();

    if (_lastRoundBreakdownRecorded < gameState.roundNumber) {
      _lastRoundBreakdownRecorded = gameState.roundNumber;
      _completedRoundsHistory
          .add(_scoreCalc.calculateProvisionalBreakdown(gameState));
    }

    final human = gameState.players[0];
    final ai = gameState.players[1];
    final humanTeam = gameState.isTeamMode ? gameState.teams[0] : null;
    final opponentTeam = gameState.isTeamMode ? gameState.teams[1] : null;
    final isHumanWinner = gameState.isTeamMode
        ? (humanTeam != null && humanTeam.id == gameState.winnerTeamId)
        : (gameState.winnerPlayerId == human.id);

    unawaited(_recordMatchResultOnce(gp, gameState, abandoned: false));

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => RoundScoreBoard(
        humanPlayer: human,
        aiPlayer: ai,
        humanTeam: humanTeam,
        opponentTeam: opponentTeam,
        isGameEnd: true,
        isHumanWinner: isHumanWinner,
        isRedTheme: isRed,
        onPlayAgain: () {
          Navigator.of(dialogContext).pop();
          if (!mounted || _isExiting) return;
          _showingScoreBoard = false;
          _lastCelebratedSessionTurnKey = null;
          _specialEvents.resetSessionHistory();
          _clearSessionComms();
          unawaited(
            gp.playAgain(
              waitForDealing: true,
              autoScheduleAITurn: true,
            ),
          );
        },
        onHome: () {
          Navigator.of(dialogContext).pop();
          unawaited(_exitToLobby(reason: GameSessionEndReason.gameOver));
        },
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════
  //  UI COMPONENTS
  // ═════════════════════════════════════════════════════════════════════

  Widget _buildLoadingScreen(bool isRed) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: isRed
              ? const LinearGradient(
                  colors: [Color(0xFF8B1538), Color(0xFF3D0A1A)],
                )
              : AppColors.whiteGradient,
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: isRed
                      ? Colors.white.withAlpha(20)
                      : AppColors.primaryRedOpacity(0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  Icons.style_rounded,
                  size: 40,
                  color: isRed ? Colors.white70 : AppColors.primaryRed,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                context.l10n.loadingPreparingTable,
                style: TextStyle(
                  color: isRed ? Colors.white70 : AppColors.grey800,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: isRed ? AppColors.gold : AppColors.primaryRed,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required GameState gameState,
    required GameProvider gp,
    required ResolvedTableSeat? topSeat,
    required bool isRed,
    required GameplayLandscapeMetrics metrics,
    required bool reactionsEnabled,
  }) {
    final l10n = context.l10n;
    final human = gameState.players[0];
    final hudBg =
        isRed ? Colors.black.withAlpha(82) : Colors.white.withAlpha(232);
    final hudText = isRed ? Colors.white : const Color(0xFF1E1016);
    final accent = isRed ? AppColors.gold : AppColors.primaryRed;
    final hudBorder =
        isRed ? Colors.white12 : AppColors.primaryRed.withAlpha(42);
    final actionSize = metrics.isUltraCompact ? 28.0 : 32.0;

    return SizedBox(
      height: metrics.topBarHeight,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: metrics.isUltraCompact ? 6 : 10,
        ),
        child: Row(
          children: [
            // Active turn status pill
            Container(
              constraints: BoxConstraints(
                maxWidth: metrics.isUltraCompact ? 82 : 128,
              ),
              padding: EdgeInsets.symmetric(
                horizontal: metrics.isUltraCompact ? 7 : 10,
                vertical: metrics.isUltraCompact ? 3.5 : 4.5,
              ),
              decoration: BoxDecoration(
                gradient: gameState.isHumanTurn
                    ? LinearGradient(
                        colors: isRed
                            ? const [Color(0xFFE85D04), Color(0xFFDC2F02)]
                            : [AppColors.primaryRed, AppColors.secondaryRed],
                      )
                    : null,
                color: gameState.isHumanTurn ? null : hudBg,
                borderRadius: BorderRadius.circular(15),
                border:
                    gameState.isHumanTurn ? null : Border.all(color: hudBorder),
              ),
              child: Text(
                gp.isDealing
                    ? l10n.commonLoading
                    : gameState.isHumanTurn
                        ? l10n.gameYourTurn
                        : gameState.isTeamMode
                            ? gameState.currentPlayer.name
                            : l10n.gameOpponentTurn,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: gameState.isHumanTurn ? Colors.white : hudText,
                  fontWeight: FontWeight.w800,
                  fontSize: metrics.isUltraCompact ? 10.0 : 11.0,
                ),
              ),
            ),

            SizedBox(width: metrics.isUltraCompact ? 4 : 8),

            // Top seat (Opponent in 1v1, Teammate/Partner in 2v2)
            if (topSeat != null)
              Flexible(
                flex: 3,
                fit: FlexFit.loose,
                child: Align(
                  alignment: Alignment.center,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TopPlayerSeatCapsule(
                      key: _seatAnchors.keyFor(TableSeatPosition.top),
                      seat: topSeat,
                      isTeamMode: gameState.isTeamMode,
                      isRedTheme: isRed,
                      metrics: metrics,
                      partnerTagLabel:
                          gameState.isTeamMode ? l10n.gamePartnerLabel : null,
                    ),
                  ),
                ),
              ),

            SizedBox(width: metrics.isUltraCompact ? 4 : 8),

            // Tappable Live Score HUD
            Flexible(
              flex: 3,
              fit: FlexFit.loose,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: LiveScoreHud(
                    gameState: gameState,
                    isRedTheme: isRed,
                    localPlayerId: human.id,
                    completedRoundsHistory: _completedRoundsHistory,
                  ),
                ),
              ),
            ),

            if (reactionsEnabled) ...[
              const SizedBox(width: 4),
              SizedBox(
                width: actionSize,
                height: actionSize,
                child: IconButton(
                  key: const ValueKey('offline_reaction_button'),
                  tooltip: l10n.termEmojiReactions,
                  onPressed: () => _toggleCommsTab(CommsPopoverTab.reactions),
                  icon: Icon(
                    Icons.emoji_emotions_outlined,
                    color: accent,
                    size: metrics.isUltraCompact ? 17 : 19,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 2),
            SizedBox(
              width: actionSize,
              height: actionSize,
              child: IconButton(
                key: const ValueKey('audio_quick_controls_button'),
                onPressed: _showAudioQuickControls,
                icon: Icon(
                  _audioService.isMusicEnabled || _audioService.isSoundEnabled
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  color: hudText,
                  size: metrics.isUltraCompact ? 17 : 19,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            const SizedBox(width: 2),
            SizedBox(
              width: actionSize,
              height: actionSize,
              child: IconButton(
                key: const ValueKey('exit_game_button'),
                onPressed: _showExitConfirmation,
                icon: Icon(
                  Icons.close_rounded,
                  color: hudText,
                  size: metrics.isUltraCompact ? 18 : 20,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAudioQuickControls() {
    final gp = context.read<GameProvider>();
    final isRed = context.read<ThemeProvider>().isRedTheme;
    gp.pauseTurnTimer();

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        var musicEnabled = _audioService.isMusicEnabled;
        var musicVolume = _audioService.musicVolume;
        var soundEnabled = _audioService.isSoundEnabled;
        var voiceGender = _audioService.voiceGender;

        final bg = isRed ? const Color(0xFF230F1D) : Colors.white;
        final accent = isRed ? AppColors.gold : AppColors.primaryRed;
        final txt = isRed ? Colors.white : const Color(0xFF1A1016);
        final sub = isRed ? Colors.white70 : const Color(0xFF5D4C55);

        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: bg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: accent.withAlpha(80)),
              ),
              title: Row(
                children: [
                  Icon(Icons.tune_rounded, color: accent, size: 20),
                  const SizedBox(width: 8),
                  Text('Audio & Voix',
                      style: TextStyle(color: txt, fontSize: 16)),
                ],
              ),
              content: SizedBox(
                width: 320,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.music_note_rounded,
                              color: accent, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Musique (${(musicVolume * 100).round()}%)',
                              style: TextStyle(
                                  color: txt,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13),
                            ),
                          ),
                          Switch(
                            value: musicEnabled,
                            activeThumbColor: accent,
                            onChanged: (v) {
                              setDialogState(() => musicEnabled = v);
                              _audioService.setMusicEnabled(v);
                            },
                          ),
                        ],
                      ),
                      Slider(
                        value: musicVolume,
                        min: 0.0,
                        max: 1.0,
                        activeColor: accent,
                        inactiveColor: sub.withAlpha(55),
                        onChanged: (v) {
                          setDialogState(() {
                            musicVolume = v;
                            if (v > 0 && !musicEnabled) {
                              musicEnabled = true;
                              _audioService.setMusicEnabled(true);
                            }
                          });
                          _audioService.setMusicVolume(v);
                        },
                      ),
                      Row(
                        children: [
                          Icon(Icons.volume_up_rounded,
                              color: accent, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Effets & Voix',
                              style: TextStyle(
                                  color: txt,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13),
                            ),
                          ),
                          Switch(
                            value: soundEnabled,
                            activeThumbColor: accent,
                            onChanged: (v) {
                              setDialogState(() => soundEnabled = v);
                              _audioService.setSoundEnabled(v);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Voix Chkobba & El Haya',
                        style: TextStyle(
                            color: sub,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Text('♂ Homme'),
                              selected: voiceGender == 'male',
                              selectedColor: accent.withAlpha(70),
                              onSelected: (_) {
                                setDialogState(() => voiceGender = 'male');
                                _audioService.setVoiceGender('male');
                                _audioService.playVoicePreview(
                                    genderOverride: 'male');
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: const Text('♀ Femme'),
                              selected: voiceGender == 'female',
                              selectedColor: accent.withAlpha(70),
                              onSelected: (_) {
                                setDialogState(() => voiceGender = 'female');
                                _audioService.setVoiceGender('female');
                                _audioService.playVoicePreview(
                                    genderOverride: 'female');
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    setState(() {});
                    Navigator.of(dialogContext).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: isRed ? AppColors.darkRed : Colors.white,
                  ),
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
      },
    ).then((_) {
      if (mounted) {
        context.read<GameProvider>().resumeTurnTimer();
      }
    });
  }

  Widget _buildGameTable({
    required GameState gameState,
    required GameProvider gp,
    required bool isRed,
    required GameplayLandscapeMetrics metrics,
    required bool hideTableCards,
  }) {
    final tableCards = gameState.tableCards;
    final selectedCards = gp.selectedCards;
    final dragged = _draggingCard;

    final Color borderColor;
    if (dragged != null && _isDraggingOverTable) {
      borderColor = _dragGlowColor.value ?? AppColors.gold;
    } else if (!isRed) {
      borderColor = const Color(0xFF6B3E26);
    } else {
      borderColor = const Color(0xFF8B4513);
    }

    return DragTarget<game_card.Card>(
      onWillAcceptWithDetails: (_) =>
          gp.isSessionActive &&
          gp.sessionPhase == GameSessionPhase.playing &&
          gameState.isHumanTurn,
      onAcceptWithDetails: (details) {
        unawaited(_handleDragDroppedOnTable(details.data, gp));
      },
      builder: (context, candidateData, _) {
        final isHoveringTarget = candidateData.isNotEmpty;
        return PolishedChkobbaTableSurface(
          tableKey: _tableZoneKey,
          isRedTheme: isRed,
          borderColor: borderColor,
          isDragHighlighted: isHoveringTarget || _isDraggingOverTable,
          marginH: metrics.tableMarginH,
          marginV: metrics.tableMarginV,
          deckCount: gameState.deck.length,
          isCompact: metrics.isUltraCompact || metrics.isCompact,
          topBanner: dragged != null
              ? _buildDragStatusPill(dragged, gp)
              : (_feedbackHint != null
                  ? _buildHintPill(_feedbackHint!, _feedbackColor)
                  : null),
          child: Center(
            child: Opacity(
              opacity: hideTableCards ? 0.0 : 1.0,
              child: tableCards.isEmpty
                  ? _buildEmptyTableHint()
                  : Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: metrics.isUltraCompact ? 6 : 10,
                        vertical: metrics.isUltraCompact ? 4 : 6,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: (metrics.tableCardWidth *
                                        (tableCards.length > 5
                                            ? ((tableCards.length + 1) ~/ 2)
                                            : tableCards.length.clamp(4, 5))) +
                                    (metrics.tableCardSpacing * 6) +
                                    8,
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: metrics.tableCardSpacing,
                            runSpacing: metrics.tableCardSpacing,
                            children: tableCards.map((card) {
                              final isSelected = selectedCards.contains(card);
                              final highlightColor = isSelected
                                  ? (_draggingCard != null
                                      ? (_dragGlowColor.value ?? AppColors.gold)
                                      : AppColors.gold)
                                  : null;

                              return GestureDetector(
                                onTap: hideTableCards
                                    ? null
                                    : () {
                                        _audioService.playButtonTap();
                                        gp.toggleCardSelection(card);
                                      },
                                child: AnimatedContainer(
                                  key: _keyForTableCard(card.id),
                                  duration: const Duration(milliseconds: 140),
                                  transform: Matrix4.translationValues(
                                    0.0,
                                    isSelected ? -6.0 : 0.0,
                                    0.0,
                                  ),
                                  decoration: highlightColor != null
                                      ? BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          boxShadow: [
                                            BoxShadow(
                                              color:
                                                  highlightColor.withAlpha(150),
                                              blurRadius: 10,
                                              spreadRadius: 1.5,
                                            ),
                                          ],
                                        )
                                      : null,
                                  child: PlayingCardWidget(
                                    card: card,
                                    isSelectable: true,
                                    isSelected: isSelected,
                                    width: metrics.tableCardWidth,
                                    height: metrics.tableCardHeight,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDragStatusPill(game_card.Card dragged, GameProvider gp) {
    final sum = _dragSelectedTargets.fold<int>(0, (s, c) => s + c.value);
    final isLegal = gp.canPlayWithSelection(
      playedCard: dragged,
      selectedTableCards: _dragSelectedTargets,
    );

    final String label;
    if (_dragSelectedTargets.isEmpty) {
      final canCap = gp.getPossibleCaptures(dragged)?.canCapture ?? false;
      label = canCap
          ? 'Glissez sur les cartes à capturer (${dragged.value})'
          : 'Relâchez pour poser sur la table';
    } else if (isLegal) {
      final sumExpr = _dragSelectedTargets.map((c) => c.value).join(' + ');
      label = 'Capture valide : $sumExpr = ${dragged.value} ✓';
    } else {
      label = 'Sélection : $sum / ${dragged.value}';
    }

    return _buildHintPill(label, _dragGlowColor.value ?? AppColors.gold);
  }

  Widget _buildHintPill(String text, Color accent) {
    return Positioned(
      top: 6,
      left: 12,
      right: 12,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.black.withAlpha(180),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent, width: 1.2),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: accent,
              fontSize: 11.0,
              fontWeight: FontWeight.w800,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyTableHint() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.touch_app, size: 32, color: Colors.white.withAlpha(45)),
        const SizedBox(height: 4),
        Text(
          'Table vide',
          style: TextStyle(color: Colors.white.withAlpha(90), fontSize: 12.5),
        ),
      ],
    );
  }

  Widget _buildBottomBar({
    required GameState gameState,
    required GameProvider gp,
    required ResolvedTableSeat bottomSeat,
    required bool isRed,
    required GameplayLandscapeMetrics metrics,
    required bool reactionsEnabled,
    required bool hideCards,
  }) {
    final humanPlayer = gameState.players[0];
    final canPlay = gp.isSessionActive &&
        gp.sessionPhase == GameSessionPhase.playing &&
        humanPlayer.isCurrentTurn &&
        !gp.isProcessing;

    return Container(
      height: metrics.bottomBarHeight,
      padding: EdgeInsets.symmetric(
        horizontal: metrics.isUltraCompact ? 5 : 10,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isRed
              ? [Colors.black.withAlpha(0), Colors.black.withAlpha(115)]
              : [Colors.black.withAlpha(0), Colors.black.withAlpha(24)],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: BottomPlayerSeatCapsule(
              key: _seatAnchors.keyFor(TableSeatPosition.bottom),
              seat: bottomSeat,
              isTeamMode: gameState.isTeamMode,
              isRedTheme: isRed,
              metrics: metrics,
              isTimerEnabled: gp.isTimerEnabled,
              isTimerPaused: gp.isTimerPaused,
              remainingSeconds: gp.remainingSeconds,
            ),
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomCenter,
                child: AdaptiveFannedHand(
                  cards: humanPlayer.hand,
                  canPlay: canPlay,
                  hideCards: hideCards,
                  metrics: metrics,
                  feedbackGlowColor: _dragGlowColor,
                  onCardTap: (card) => unawaited(_handleHandCardTap(card, gp)),
                  onDragStartCard: (c) => _onDragStarted(c, gp),
                  onDragUpdateCard: (c, pos) => _onDragUpdate(c, pos, gp),
                  onDragEndOrCanceled: () => _onDragEndOrCanceled(gp),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: ListenableBuilder(
              listenable: _sessionChat,
              builder: (_, __) => GameplayCommsLauncher(
                activeTab: _activeCommsTab,
                isRedTheme: isRed,
                metrics: metrics,
                reactionsEnabled: reactionsEnabled,
                unreadChatCount: _sessionChat.unreadCount,
                onToggleReactions: () =>
                    _toggleCommsTab(CommsPopoverTab.reactions),
                onToggleQuickPhrases: () =>
                    _toggleCommsTab(CommsPopoverTab.quickPhrases),
                onOpenMatchChat: () => _openOfflineMatchChat(gameState, isRed),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
