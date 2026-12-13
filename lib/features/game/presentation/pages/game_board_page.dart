// lib/features/game/presentation/pages/game_board_page.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/game_constants.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/services/game_history_service.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../domain/entities/card.dart' as game_card;
import '../../domain/entities/game_state.dart';
import '../providers/game_provider.dart';
import '../widgets/card_dealing_animation.dart';
import '../widgets/chkobba_popup.dart';
import '../widgets/draggable_card_widget.dart';
import '../widgets/game_setup_dialog.dart';
import '../widgets/playing_card_widget.dart';
import '../widgets/round_score_board.dart';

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

class _GameBoardPageState extends State<GameBoardPage> {
  late final AudioService _audioService;
  GameProvider? _gameProvider;

  final GlobalKey _tableZoneKey = GlobalKey();
  final Map<String, GlobalKey> _tableCardKeys = <String, GlobalKey>{};
  final ValueNotifier<Color?> _dragGlowColor = ValueNotifier<Color?>(null);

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

  // Chkobba / El Haya celebration state driven by authoritative TurnOutcome
  bool _showChkobbaPopup = false;
  bool _isChkobbaAI = false;
  CelebrationType _celebrationMode = CelebrationType.chkobba;
  int _lastCelebratedTurnEpoch = -1;
  Timer? _chkobbaTimer;

  // Feedback hint banner
  String? _feedbackHint;
  Color _feedbackColor = AppColors.gold;
  Timer? _feedbackTimer;

  // Scheduled modal/animation guards
  bool _roundEndScheduled = false;
  bool _gameEndScheduled = false;
  bool _redealScheduled = false;

  @override
  void initState() {
    super.initState();
    _audioService = widget.audioService ?? AudioService();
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
  }

  Future<void> _initAudioAndGame() async {
    final gp = context.read<GameProvider>();
    final cfg = widget.config;

    unawaited(
      _audioService.initialize().then((_) {
        if (mounted && !_isExiting) {
          return _audioService.enterGame();
        }
      }),
    );

    await gp.startQuickGameVsAI(
      playerName: cfg?.playerName ?? 'Vous',
      aiDifficulty: cfg?.aiDifficulty ?? GameConstants.aiMedium,
      targetScore: cfg?.targetScore ?? GameConstants.defaultTargetScore,
      turnTimeoutSeconds: cfg?.turnTimeoutSeconds ?? GameConstants.turnTimeout,
      waitForDealing: true,
      autoScheduleAITurn: true,
    );
  }

  @override
  void dispose() {
    _chkobbaTimer?.cancel();
    _feedbackTimer?.cancel();
    _dragGlowColor.dispose();

    final gp = _gameProvider;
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
    _chkobbaTimer?.cancel();
    _feedbackTimer?.cancel();
    _resetDragState(clearProviderSelection: false);

    final gp = context.read<GameProvider>();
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
              color: (isRed ? AppColors.gold : AppColors.primaryRed)
                  .withAlpha(70),
            ),
          ),
          title: Text('Quitter la partie ?', style: TextStyle(color: txt)),
          content: Text(
            'Votre partie en cours sera interrompue et l\'IA sera arrêtée.',
            style: TextStyle(color: sub),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _audioService.playButtonTap();
                Navigator.of(dialogContext).pop(false);
              },
              child: Text(
                'Continuer',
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
              child: const Text('Quitter'),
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

          final isDealingActive =
              gp.isDealing &&
              (gameState.players[0].hand.isNotEmpty ||
                  gameState.tableCards.isNotEmpty);
          final isRedealActive =
              _showRedealAnimation && gameState.players[0].hand.isNotEmpty;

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
                        final isCompact =
                            constraints.maxHeight < 410 ||
                            constraints.maxWidth < 700;
                        final rightPanelW =
                            (constraints.maxWidth * 0.11).clamp(72.0, 96.0);
                        final handH =
                            (constraints.maxHeight * 0.25).clamp(84.0, 114.0);

                        return Column(
                          children: [
                            _buildTopBar(
                              gameState: gameState,
                              gp: gp,
                              isRed: isRed,
                              isCompact: isCompact,
                            ),
                            Expanded(
                              child: Row(
                                children: [
                                  SizedBox(width: isCompact ? 6 : 10),
                                  Expanded(
                                    child: _buildGameTable(
                                      gameState: gameState,
                                      gp: gp,
                                      isRed: isRed,
                                      isCompact: isCompact,
                                      hideTableCards: isDealingActive,
                                    ),
                                  ),
                                  _buildRightPanel(
                                    gameState: gameState,
                                    gp: gp,
                                    isRed: isRed,
                                    width: rightPanelW,
                                    isCompact: isCompact,
                                  ),
                                ],
                              ),
                            ),
                            _buildPlayerHand(
                              gameState: gameState,
                              gp: gp,
                              isRed: isRed,
                              height: handH,
                              hideCards: isDealingActive || isRedealActive,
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
                        aiCards: gameState.players[1].hand,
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
                        aiCards: gameState.players[1].hand,
                        tableCards: const [],
                        isRedTheme: isRed,
                        isRedeal: true,
                        audioService: _audioService,
                        onComplete: () => _onRedealComplete(gp),
                      ),
                    ),

                  // Chkobba / El Haya celebration overlay
                  if (_showChkobbaPopup)
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: _dismissChkobbaPopup,
                        child: Container(
                          color: Colors.black54,
                          child: Center(
                            child: ChkobbaPopup(
                              isAI: _isChkobbaAI,
                              mode: _celebrationMode,
                            ),
                          ),
                        ),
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

  void _syncSessionTracking(GameProvider gp, GameState gameState) {
    final sessionId = gp.activeSessionId ?? -1;
    if (sessionId != _lastTrackedSessionId) {
      _lastTrackedSessionId = sessionId;
      _lastHumanHandCount = gameState.players[0].hand.length;
      _lastCelebratedTurnEpoch = -1;
      _showRedealAnimation = false;
      _showChkobbaPopup = false;
      _roundEndScheduled = false;
      _gameEndScheduled = false;
      _redealScheduled = false;
      _showingScoreBoard = false;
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

    // 2. Authoritative Chkobba & El Haya celebrations (from TurnOutcome)
    final outcome = gp.lastTurnOutcome;
    if (outcome != null &&
        outcome.sessionId == gp.activeSessionId &&
        (outcome.isChkobba || outcome.isElHaya) &&
        outcome.turnEpoch != _lastCelebratedTurnEpoch &&
        !_showChkobbaPopup &&
        !gameState.isRoundOver &&
        !gameState.isGameOver) {
      _lastCelebratedTurnEpoch = outcome.turnEpoch;
      final CelebrationType mode;
      if (outcome.isChkobba && outcome.isElHaya) {
        mode = CelebrationType.chkobbaAndElHaya;
      } else if (outcome.isChkobba) {
        mode = CelebrationType.chkobba;
      } else {
        mode = CelebrationType.elHaya;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && gp.isSessionActive && !_isExiting) {
          _showChkobbaOverlay(isAI: outcome.byAI, mode: mode, gp: gp);
        }
      });
    }

    // 3. Round end scoreboard
    if (gameState.isRoundOver && !_showingScoreBoard && !_roundEndScheduled) {
      _roundEndScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _roundEndScheduled = false;
        if (mounted &&
            !_showingScoreBoard &&
            !_isExiting &&
            gp.isSessionActive) {
          _showRoundEndScore(gp, isRed: isRed);
        }
      });
    }

    // 4. Match end scoreboard
    if (gameState.isGameOver && !_showingScoreBoard && !_gameEndScheduled) {
      _gameEndScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _gameEndScheduled = false;
        if (mounted &&
            !_showingScoreBoard &&
            !_isExiting &&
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

  void _showChkobbaOverlay({
    required bool isAI,
    required CelebrationType mode,
    required GameProvider gp,
  }) {
    _chkobbaTimer?.cancel();
    gp.pauseTurnTimer();
    setState(() {
      _showChkobbaPopup = true;
      _isChkobbaAI = isAI;
      _celebrationMode = mode;
    });
    _chkobbaTimer = Timer(const Duration(milliseconds: 2200), () {
      _dismissChkobbaPopup();
    });
  }

  void _dismissChkobbaPopup() {
    _chkobbaTimer?.cancel();
    _chkobbaTimer = null;
    if (mounted && _showChkobbaPopup) {
      setState(() => _showChkobbaPopup = false);
      context.read<GameProvider>().resumeTurnTimer();
    }
  }

  void _showRoundEndScore(
    GameProvider gp, {
    required bool isRed,
  }) {
    final gameState = gp.gameState;
    if (gameState == null) return;
    _showingScoreBoard = true;
    gp.pauseTurnTimer();

    final human = gameState.players[0];
    final ai = gameState.players[1];

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => RoundScoreBoard(
        humanPlayer: human,
        aiPlayer: ai,
        isGameEnd: false,
        isHumanWinner: human.score >= ai.score,
        isRedTheme: isRed,
        onContinue: () {
          Navigator.of(dialogContext).pop();
          if (!mounted || _isExiting) return;
          _showingScoreBoard = false;
          _lastCelebratedTurnEpoch = -1;
          gp.startNextRound(waitForDealing: true);
        },
      ),
    );
  }

  void _showGameEndDialog(
    GameProvider gp, {
    required bool isRed,
  }) {
    final gameState = gp.gameState;
    if (gameState == null) return;
    _showingScoreBoard = true;
    gp.pauseTurnTimer();

    final human = gameState.players[0];
    final ai = gameState.players[1];
    final isHumanWinner = gameState.winnerPlayerId == human.id;

    unawaited(
      GameHistoryService.saveGameResult(
        GameResult(
          date: DateTime.now(),
          humanScore: human.score,
          aiScore: ai.score,
          isHumanWinner: isHumanWinner,
          humanChkobbas: human.chkobbas,
          aiChkobbas: ai.chkobbas,
          aiDifficulty: gp.aiDifficulty,
          targetScore: gameState.targetScore,
          roundsPlayed: gameState.roundNumber,
        ),
      ),
    );

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => RoundScoreBoard(
        humanPlayer: human,
        aiPlayer: ai,
        isGameEnd: true,
        isHumanWinner: isHumanWinner,
        isRedTheme: isRed,
        onPlayAgain: () {
          Navigator.of(dialogContext).pop();
          if (!mounted || _isExiting) return;
          _showingScoreBoard = false;
          _lastCelebratedTurnEpoch = -1;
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
                'Préparation de la table...',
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
    required bool isRed,
    required bool isCompact,
  }) {
    final ai = gameState.players[1];
    final human = gameState.players[0];
    final hudBg =
        isRed ? Colors.black.withAlpha(75) : Colors.white.withAlpha(225);
    final hudText = isRed ? Colors.white : const Color(0xFF1E1016);
    final hudMuted = isRed ? Colors.white60 : const Color(0xFF6B5861);
    final accent = isRed ? AppColors.gold : AppColors.primaryRed;
    final hudBorder = isRed ? Colors.white12 : AppColors.primaryRed.withAlpha(35);

    return SizedBox(
      height: isCompact ? 42 : 48,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: isCompact ? 8 : 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: hudBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: hudBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: gameState.isAITurn ? AppColors.gold : hudMuted,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.smart_toy, color: accent, size: 14),
                  const SizedBox(width: 5),
                  Text(
                    ai.name,
                    style: TextStyle(
                      color: hudText,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '🃏${ai.handSize}  📥${ai.capturedCardCount}',
                    style: TextStyle(color: hudMuted, fontSize: 10.5),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 12 : 16,
                vertical: 5,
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
                borderRadius: BorderRadius.circular(16),
                border: gameState.isHumanTurn
                    ? null
                    : Border.all(color: hudBorder),
              ),
              child: Text(
                gp.isDealing
                    ? 'Distribution...'
                    : gameState.isHumanTurn
                        ? 'Votre tour'
                        : 'Tour IA...',
                style: TextStyle(
                  color: gameState.isHumanTurn ? Colors.white : hudText,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                ),
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: hudBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: hudBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${human.score}',
                    style: TextStyle(
                      fontSize: isCompact ? 15 : 17,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                  Text(
                    ' - ',
                    style: TextStyle(color: hudMuted, fontSize: 13),
                  ),
                  Text(
                    '${ai.score}',
                    style: TextStyle(
                      fontSize: isCompact ? 15 : 17,
                      fontWeight: FontWeight.w900,
                      color: hudText,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.emoji_events, size: 12, color: accent),
                  const SizedBox(width: 2),
                  Text(
                    '${gameState.targetScore}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 36,
              height: 36,
              child: IconButton(
                key: const ValueKey('audio_quick_controls_button'),
                onPressed: _showAudioQuickControls,
                icon: Icon(
                  _audioService.isMusicEnabled || _audioService.isSoundEnabled
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  color: hudText,
                  size: 20,
                ),
                padding: EdgeInsets.zero,
              ),
            ),
            const SizedBox(width: 2),
            SizedBox(
              width: 36,
              height: 36,
              child: IconButton(
                key: const ValueKey('exit_game_button'),
                onPressed: _showExitConfirmation,
                icon: Icon(Icons.close_rounded, color: hudText, size: 21),
                padding: EdgeInsets.zero,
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
                  Text('Audio & Voix', style: TextStyle(color: txt, fontSize: 16)),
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
                          Icon(Icons.music_note_rounded, color: accent, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Musique (${(musicVolume * 100).round()}%)',
                              style: TextStyle(color: txt, fontWeight: FontWeight.w700, fontSize: 13),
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
                          Icon(Icons.volume_up_rounded, color: accent, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Effets & Voix',
                              style: TextStyle(color: txt, fontWeight: FontWeight.w700, fontSize: 13),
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
                        style: TextStyle(color: sub, fontSize: 11.5, fontWeight: FontWeight.w600),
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
                                _audioService.playVoicePreview(genderOverride: 'male');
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
                                _audioService.playVoicePreview(genderOverride: 'female');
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
    required bool isCompact,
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
        return LayoutBuilder(
          builder: (context, constraints) {
            final tableCardW = (constraints.maxWidth * 0.11).clamp(44.0, 62.0);
            final tableCardH = tableCardW * 1.44;

            return Container(
              key: _tableZoneKey,
              margin: EdgeInsets.all(isCompact ? 5 : 8),
              decoration: BoxDecoration(
                gradient: const RadialGradient(
                  center: Alignment.center,
                  radius: 0.85,
                  colors: [Color(0xFF1E6A26), Color(0xFF0E3E12)],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: borderColor,
                  width: (isHoveringTarget || _isDraggingOverTable) ? 3.5 : 4.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(isRed ? 95 : 40),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _TablePatternPainter()),
                      ),
                    ),
                  ),

                  // Table cards
                  Center(
                    child: Opacity(
                      opacity: hideTableCards ? 0.0 : 1.0,
                      child: tableCards.isEmpty
                          ? _buildEmptyTableHint()
                          : Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                spacing: isCompact ? 6 : 9,
                                runSpacing: isCompact ? 6 : 9,
                                children: tableCards.map((card) {
                                  final isSelected =
                                      selectedCards.contains(card);
                                  final highlightColor = isSelected
                                      ? (_draggingCard != null
                                          ? (_dragGlowColor.value ??
                                              AppColors.gold)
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
                                      duration:
                                          const Duration(milliseconds: 140),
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
                                                  color: highlightColor
                                                      .withAlpha(150),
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
                                        width: tableCardW,
                                        height: tableCardH,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                    ),
                  ),

                  // Live drag selection badge OR feedback hint
                  if (dragged != null)
                    _buildDragStatusPill(dragged, gp)
                  else if (_feedbackHint != null)
                    _buildHintPill(_feedbackHint!, _feedbackColor),
                ],
              ),
            );
          },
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
      final sumExpr =
          _dragSelectedTargets.map((c) => c.value).join(' + ');
      label = 'Capture valide : $sumExpr = ${dragged.value} ✓';
    } else {
      label = 'Sélection : $sum / ${dragged.value}';
    }

    return _buildHintPill(label, _dragGlowColor.value ?? AppColors.gold);
  }

  Widget _buildHintPill(String text, Color accent) {
    return Positioned(
      top: 8,
      left: 12,
      right: 12,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.black.withAlpha(175),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent, width: 1.2),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: accent,
              fontSize: 11.5,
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
        Icon(Icons.touch_app, size: 36, color: Colors.white.withAlpha(45)),
        const SizedBox(height: 4),
        Text(
          'Table vide',
          style: TextStyle(color: Colors.white.withAlpha(90), fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildRightPanel({
    required GameState gameState,
    required GameProvider gp,
    required bool isRed,
    required double width,
    required bool isCompact,
  }) {
    final capturedCards = gameState.players[0].capturedCards;
    final accent = isRed ? AppColors.gold : AppColors.primaryRed;
    final boxBg =
        isRed ? Colors.black.withAlpha(65) : Colors.white.withAlpha(225);
    final boxBorder =
        isRed ? AppColors.goldOpacity(0.3) : AppColors.primaryRedOpacity(0.28);

    return Container(
      width: width,
      padding: EdgeInsets.symmetric(
        vertical: isCompact ? 5 : 8,
        horizontal: 4,
      ),
      child: Column(
        children: [
          _buildTimerBadge(gp, isRed, isCompact),
          SizedBox(height: isCompact ? 8 : 12),
          Expanded(
            child: RepaintBoundary(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: boxBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: boxBorder),
                ),
                child: Column(
                  children: [
                    Text(
                      'Vos Cartes',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isRed
                            ? AppColors.goldOpacity(0.85)
                            : const Color(0xFF5D4C55),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${capturedCards.length}',
                      style: TextStyle(
                        color: accent,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: capturedCards.isEmpty
                          ? Center(
                              child: Icon(
                                Icons.inventory_2_outlined,
                                color: isRed ? Colors.white24 : Colors.black26,
                                size: 20,
                              ),
                            )
                          : SingleChildScrollView(
                              child: Wrap(
                                spacing: 2,
                                runSpacing: 2,
                                children: capturedCards.take(12).map((card) {
                                  return Container(
                                    width: 15,
                                    height: 21,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(2),
                                      border: Border.all(
                                        color: Colors.grey.shade400,
                                        width: 0.5,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        card.getSuitSymbol(),
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          color: (card.suit == GameConstants.hearts ||
                                                  card.suit == GameConstants.diamonds)
                                              ? Colors.red
                                              : Colors.black,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                    ),
                    if (capturedCards.length > 12)
                      Text(
                        '+${capturedCards.length - 12}',
                        style: TextStyle(
                          color: isRed ? Colors.white60 : Colors.black54,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimerBadge(GameProvider gp, bool isRed, bool isCompact) {
    final size = isCompact ? 44.0 : 50.0;
    if (!gp.isTimerEnabled) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isRed ? Colors.black45 : Colors.white.withAlpha(225),
          border: Border.all(
            color: isRed ? Colors.white24 : AppColors.primaryRed.withAlpha(60),
            width: 1.8,
          ),
        ),
        child: Center(
          child: Icon(
            Icons.all_inclusive_rounded,
            color: isRed ? AppColors.gold : AppColors.primaryRed,
            size: 20,
          ),
        ),
      );
    }

    final remaining = gp.remainingSeconds;
    final Color timerColor;
    if (gp.isTimerPaused || gp.gameState?.isHumanTurn != true) {
      timerColor = isRed ? const Color(0xFF455A64) : const Color(0xFF78909C);
    } else if (remaining <= 10) {
      timerColor = const Color(0xFFD32F2F);
    } else if (remaining <= 20) {
      timerColor = const Color(0xFFEF6C00);
    } else {
      timerColor = const Color(0xFF00897B);
    }

    return Container(
      key: const ValueKey('turn_timer_badge'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: timerColor,
        border: Border.all(color: Colors.white30, width: 2),
      ),
      child: Center(
        child: Text(
          '$remaining',
          style: TextStyle(
            color: Colors.white,
            fontSize: isCompact ? 15 : 17,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerHand({
    required GameState gameState,
    required GameProvider gp,
    required bool isRed,
    required double height,
    required bool hideCards,
  }) {
    final humanPlayer = gameState.players[0];
    final canPlay =
        gp.isSessionActive &&
        gp.sessionPhase == GameSessionPhase.playing &&
        humanPlayer.isCurrentTurn &&
        !gp.isProcessing;
    final cardH = (height - 14).clamp(66.0, 92.0);
    final cardW = cardH * 0.68;

    return Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isRed
              ? [Colors.black.withAlpha(0), Colors.black.withAlpha(110)]
              : [Colors.black.withAlpha(0), Colors.black.withAlpha(22)],
        ),
      ),
      child: Center(
        child: Opacity(
          opacity: hideCards ? 0.0 : 1.0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: humanPlayer.hand.asMap().entries.map((entry) {
              final index = entry.key;
              final card = entry.value;
              final totalCards = humanPlayer.hand.length;
              final angle = (index - (totalCards - 1) / 2) * 0.04;
              final yOffset = (index - (totalCards - 1) / 2).abs() * 3.0;

              return Transform(
                transform: Matrix4.identity()
                  ..rotateZ(angle)
                  ..translateByDouble(0.0, yOffset, 0.0, 1.0),
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: DraggableCardWidget(
                    key: ValueKey('hand_card_${card.id}'),
                    card: card,
                    isEnabled: canPlay && !hideCards,
                    width: cardW,
                    height: cardH,
                    feedbackGlowColor: _dragGlowColor,
                    onTap: canPlay && !hideCards
                        ? () => unawaited(_handleHandCardTap(card, gp))
                        : null,
                    onDragStartCard: (c) => _onDragStarted(c, gp),
                    onDragUpdateCard: (c, pos) => _onDragUpdate(c, pos, gp),
                    onDragEndOrCanceled: () => _onDragEndOrCanceled(gp),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _TablePatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.35;

    final paint = Paint()
      ..color = Colors.white.withAlpha(10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(center, radius * i * 0.4, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
