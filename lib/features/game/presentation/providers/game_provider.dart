// lib/features/game/presentation/providers/game_provider.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../../domain/entities/capture.dart';
import '../../domain/entities/game_state.dart';
import '../../domain/entities/card.dart';
import '../../domain/entities/player.dart';
import '../../domain/usecases/initialize_game_usecase.dart';
import '../../domain/usecases/play_card_usecase.dart';
import '../../domain/usecases/validate_capture_usecase.dart';
import '../../../ai/ai_engine/ai_personality.dart';
import '../../../ai/ai_engine/ai_player.dart';
import '../../../ai/ai_engine/chkobba_model_runner.dart';
import '../../../ai/ai_engine/litert_model_runner.dart';
import '../../../../core/constants/game_constants.dart';
import '../../../../core/services/audio_service.dart';

/// Explicit lifecycle phase for an offline game session.
enum GameSessionPhase {
  idle,
  dealing,
  playing,
  roundEnd,
  gameEnd,
  terminated,
}

/// Explicit reason why a game session was terminated.
enum GameSessionEndReason {
  exit,
  backButton,
  routePop,
  gameOver,
  restart,
  disposed,
}

/// Authoritative domain outcome for the most recent completed move.
class TurnOutcome {
  final int sessionId;
  final int turnEpoch;
  final String actorPlayerId;
  final Card playedCard;
  final List<Card> capturedCards;
  final bool isCapture;
  final bool isChkobba;
  final bool isElHaya;
  final bool byAI;
  final bool isTimeoutAutoPlay;
  final bool roundEnded;
  final bool gameEnded;

  const TurnOutcome({
    required this.sessionId,
    required this.turnEpoch,
    this.actorPlayerId = '',
    required this.playedCard,
    required this.capturedCards,
    required this.isCapture,
    required this.isChkobba,
    this.isElHaya = false,
    required this.byAI,
    required this.isTimeoutAutoPlay,
    required this.roundEnded,
    required this.gameEnded,
  });
}

class GameProvider with ChangeNotifier {
  final InitializeGameUseCase initializeGameUseCase;
  final PlayCardUseCase playCardUseCase;
  final ValidateCaptureUseCase validateCaptureUseCase;
  final ChkobbaModelRunner Function()? modelRunnerFactory;
  final AudioService? audioService;
  final DateTime Function() _nowProvider;
  final Duration _aiTurnDelay;
  final Duration _aiMinPacingDelay;

  GameState? _gameState;
  List<Card> _selectedCards = [];
  bool _isProcessing = false;
  String? _errorMessage;
  AIPlayer? _aiPlayer;
  String _aiDifficulty = GameConstants.aiMedium;
  AiPersonality _aiPersonality = AiPersonality.respectful;
  String? _aiPartnerName;

  // Session lifecycle & anti-resurrection guards
  int _sessionCounter = 0;
  int? _activeSessionId;
  int _sessionEpoch = 0;
  int _turnEpoch = 0;
  int _aiRequestToken = 0;
  bool _isSessionTerminated = true;
  bool _disposed = false;
  bool _autoScheduleAiInSession = false;
  bool _uiHandlesSpecialEventAudio = false;
  bool _celebrationHold = false;
  GameSessionPhase _sessionPhase = GameSessionPhase.idle;
  TurnOutcome? _lastTurnOutcome;

  // Cancellable timers & async wakeups
  Timer? _turnTimer;
  Timer? _aiScheduleTimer;
  Timer? _aiPacingTimer;
  Completer<void>? _aiPacingCompleter;

  // Wall-clock turn timer state
  int _turnTimeoutSeconds = GameConstants.turnTimeout;
  int _remainingSeconds = GameConstants.turnTimeout;
  bool _isTimerPaused = false;
  DateTime? _turnDeadline;
  Duration? _pausedRemainingDuration;
  int _warnedTurnEpoch = -1;

  GameProvider({
    required this.initializeGameUseCase,
    required this.playCardUseCase,
    required this.validateCaptureUseCase,
    this.modelRunnerFactory,
    this.audioService,
    DateTime Function()? nowProvider,
    Duration aiTurnDelay = const Duration(milliseconds: 550),
    Duration aiMinPacingDelay = const Duration(milliseconds: 300),
  })  : _nowProvider = nowProvider ?? DateTime.now,
        _aiTurnDelay = aiTurnDelay,
        _aiMinPacingDelay = aiMinPacingDelay;

  // Getters
  GameState? get gameState => _gameState;
  List<Card> get selectedCards => List.unmodifiable(_selectedCards);
  bool get isProcessing => _isProcessing;
  String? get errorMessage => _errorMessage;
  bool get hasGame => _gameState != null;
  String get aiDifficulty => _aiDifficulty;
  AiPersonality get aiPersonality => _aiPersonality;
  bool get isAiModelLoaded => _aiPlayer?.isModelLoaded ?? false;
  String get aiActiveBackend => _aiPlayer?.activeBackend ?? 'uninitialized';
  String? get aiModelLoadError => _aiPlayer?.modelLoadError;

  int? get activeSessionId => _activeSessionId;
  int get sessionEpoch => _sessionEpoch;
  GameSessionPhase get sessionPhase => _sessionPhase;
  bool get isDealing => _sessionPhase == GameSessionPhase.dealing;
  bool get isSessionActive =>
      !_disposed &&
      !_isSessionTerminated &&
      _activeSessionId != null &&
      _gameState != null &&
      _sessionPhase != GameSessionPhase.terminated;

  int get turnTimeoutSeconds => _turnTimeoutSeconds;
  bool get isTimerEnabled => _turnTimeoutSeconds > 0;
  int get remainingSeconds => _remainingSeconds;
  bool get isTimerRunning => _turnTimer != null && !_isTimerPaused;
  bool get isTimerPaused => _isTimerPaused;
  TurnOutcome? get lastTurnOutcome => _lastTurnOutcome;
  bool get isCelebrationHoldActive => _celebrationHold;

  /// Marks whether the active UI board owns synchronized Chkobba/Hayya voice
  /// playback so [GameProvider] avoids firing a duplicate voice clip.
  void setUiHandlesSpecialEventAudio(bool handledByUi) {
    _uiHandlesSpecialEventAudio = handledByUi;
  }

  /// Temporarily pauses AI move scheduling while a synchronized Chkobba or
  /// Hayya audio-visual sequence plays, resuming promptly once it finishes.
  void setCelebrationHold(bool active) {
    if (_celebrationHold == active) return;
    _celebrationHold = active;
    if (active) {
      _cancelScheduledAiTimer(logCancellation: false);
    } else if (isSessionActive &&
        _sessionPhase == GameSessionPhase.playing &&
        _gameState != null &&
        _gameState!.isPlaying &&
        _gameState!.isAITurn &&
        !_isProcessing &&
        _autoScheduleAiInSession &&
        _aiScheduleTimer == null) {
      scheduleAITurn(delay: const Duration(milliseconds: 220));
    }
  }

  // Initialize new custom game
  Future<void> startNewGame({
    required List<Player> players,
    int targetScore = 21,
    int turnTimeoutSeconds = GameConstants.turnTimeout,
    bool waitForDealing = false,
  }) async {
    if (_disposed) return;

    await _terminateActiveSessionInternal(
      reason: GameSessionEndReason.restart,
      stopAudio: false,
      notify: false,
    );

    final sessionId = ++_sessionCounter;
    final epoch = ++_sessionEpoch;
    _activeSessionId = sessionId;
    _isSessionTerminated = false;
    _turnEpoch++;
    _aiRequestToken++;
    _autoScheduleAiInSession = false;
    _lastTurnOutcome = null;
    _turnTimeoutSeconds = turnTimeoutSeconds < 0 ? 0 : turnTimeoutSeconds;
    _remainingSeconds = _turnTimeoutSeconds;

    try {
      _isProcessing = true;
      _errorMessage = null;
      notifyListeners();

      final created = initializeGameUseCase.execute(
        players: players,
        targetScore: targetScore,
      );

      if (!_isSessionTokenValid(sessionId, epoch)) return;

      _gameState = created;
      _selectedCards = [];
      _isProcessing = false;
      _sessionPhase = waitForDealing
          ? GameSessionPhase.dealing
          : _derivePhaseFromState(created);

      debugPrint('[GameSession] CREATED sessionId=$sessionId mode=custom');
      if (_sessionPhase == GameSessionPhase.dealing) {
        debugPrint('[GameSession] DEALING_STARTED sessionId=$sessionId');
      } else if (_sessionPhase == GameSessionPhase.playing) {
        debugPrint('[GameSession] GAMEPLAY_STARTED sessionId=$sessionId');
        _syncTimerWithCurrentTurn();
      }
      notifyListeners();
    } catch (e) {
      if (!_isSessionTokenValid(sessionId, epoch)) return;
      _errorMessage = e.toString();
      _isProcessing = false;
      notifyListeners();
    }
  }

  // Quick game vs AI with difficulty
  Future<void> startQuickGameVsAI({
    required String playerName,
    String aiDifficulty = 'medium',
    String aiPersonalityId = 'respectful',
    int targetScore = 21,
    int turnTimeoutSeconds = GameConstants.turnTimeout,
    bool waitForDealing = false,
    bool autoScheduleAITurn = false,
    bool isTeamMode = false,
    String partnerName = 'Partenaire IA',
  }) async {
    if (_disposed) return;

    await _terminateActiveSessionInternal(
      reason: GameSessionEndReason.restart,
      stopAudio: false,
      notify: false,
    );

    final sessionId = ++_sessionCounter;
    final epoch = ++_sessionEpoch;
    _activeSessionId = sessionId;
    _isSessionTerminated = false;
    _turnEpoch++;
    _aiRequestToken++;
    _autoScheduleAiInSession = autoScheduleAITurn;
    _lastTurnOutcome = null;
    _turnTimeoutSeconds = turnTimeoutSeconds < 0 ? 0 : turnTimeoutSeconds;
    _remainingSeconds = _turnTimeoutSeconds;
    _aiPersonality = AiPersonality.fromId(aiPersonalityId);
    _aiPartnerName = isTeamMode ? partnerName : null;

    debugPrint(
      '[GameSession] CREATED sessionId=$sessionId '
      'mode=${isTeamMode ? "2v2" : "1v1"} difficulty=$aiDifficulty '
      'personality=${_aiPersonality.name} targetScore=$targetScore timer=${_turnTimeoutSeconds}s',
    );

    AIPlayer? newAiPlayer;
    try {
      _isProcessing = true;
      _errorMessage = null;
      _aiDifficulty = aiDifficulty;
      notifyListeners();

      newAiPlayer = AIPlayer(
        difficulty: aiDifficulty,
        personality: _aiPersonality,
        validateCaptureUseCase: validateCaptureUseCase,
        modelRunner: (modelRunnerFactory ?? _defaultModelRunnerFactory)(),
      );
      await newAiPlayer.initializeModel();

      if (!_isSessionTokenValid(sessionId, epoch)) {
        await newAiPlayer.dispose();
        debugPrint(
          '[GameSession] AI_CANCELLED sessionId=$sessionId reason=aborted_during_init',
        );
        return;
      }

      _aiPlayer = newAiPlayer;
      _logAiSessionInitialized();

      final created = isTeamMode
          ? initializeGameUseCase.createTeamGameVsAI(
              playerName: playerName,
              partnerName: partnerName,
              aiDifficulty: aiDifficulty,
              targetScore: targetScore,
            )
          : initializeGameUseCase.createQuickGameVsAI(
              playerName: playerName,
              aiDifficulty: aiDifficulty,
              targetScore: targetScore,
            );

      if (!_isSessionTokenValid(sessionId, epoch)) {
        return;
      }

      _gameState = created;
      _selectedCards = [];
      _isProcessing = false;
      _sessionPhase = waitForDealing
          ? GameSessionPhase.dealing
          : _derivePhaseFromState(created);

      if (_sessionPhase == GameSessionPhase.dealing) {
        debugPrint('[GameSession] DEALING_STARTED sessionId=$sessionId');
      } else if (_sessionPhase == GameSessionPhase.playing) {
        debugPrint('[GameSession] GAMEPLAY_STARTED sessionId=$sessionId');
        _syncTimerWithCurrentTurn();
      }
      notifyListeners();
    } catch (e) {
      await newAiPlayer?.dispose();
      if (!_isSessionTokenValid(sessionId, epoch)) return;
      _errorMessage = e.toString();
      _isProcessing = false;
      notifyListeners();
    }
  }

  /// Transitions from `dealing` → `playing` once card distribution completes.
  void completeDealing({int? expectedSessionId}) {
    if (!isSessionActive) return;
    if (expectedSessionId != null && expectedSessionId != _activeSessionId) {
      return;
    }
    if (_sessionPhase != GameSessionPhase.dealing || _gameState == null) {
      return;
    }

    _sessionPhase = _derivePhaseFromState(_gameState!);
    _turnEpoch++;
    debugPrint('[GameSession] GAMEPLAY_STARTED sessionId=$_activeSessionId');

    if (_sessionPhase == GameSessionPhase.playing) {
      if (_gameState!.isHumanTurn) {
        _syncTimerWithCurrentTurn();
      } else if (_gameState!.isAITurn && _autoScheduleAiInSession) {
        scheduleAITurn();
      }
    }
    notifyListeners();
  }

  // Toggle card selection
  void toggleCardSelection(Card card) {
    if (!isSessionActive ||
        _sessionPhase != GameSessionPhase.playing ||
        !_gameState!.isPlaying ||
        _isProcessing) {
      return;
    }

    if (_selectedCards.contains(card)) {
      _selectedCards.remove(card);
    } else {
      _selectedCards.add(card);
    }

    notifyListeners();
  }

  /// Replaces the selected table cards atomically (used by continuous drag-and-drop).
  void setSelectedTableCards(List<Card> cards) {
    if (!isSessionActive ||
        _sessionPhase != GameSessionPhase.playing ||
        !_gameState!.isPlaying ||
        _isProcessing) {
      return;
    }

    final unique = <Card>[];
    for (final c in cards) {
      if (!unique.contains(c)) unique.add(c);
    }
    if (listEquals(_selectedCards, unique)) return;
    _selectedCards = unique;
    notifyListeners();
  }

  // Clear selection
  void clearSelection() {
    if (_selectedCards.isEmpty) return;
    _selectedCards = [];
    notifyListeners();
  }

  /// Validates a candidate card play against the current authoritative rules engine.
  bool canPlayWithSelection({
    required Card playedCard,
    required List<Card> selectedTableCards,
  }) {
    if (!isSessionActive ||
        _sessionPhase != GameSessionPhase.playing ||
        _gameState == null ||
        !_gameState!.isPlaying ||
        !_gameState!.isHumanTurn ||
        _isProcessing) {
      return false;
    }

    return validateCaptureUseCase.isValidCapture(
      playedCard: playedCard,
      selectedCards: selectedTableCards,
      tableCards: _gameState!.tableCards,
      playerHand: _gameState!.currentPlayer.hand,
    );
  }

  // Play a card (human player)
  Future<bool> playCard(
    Card card, {
    List<Card>? overrideSelectedCards,
    bool triggerAiTurn = false,
  }) async {
    if (!isSessionActive ||
        _sessionPhase != GameSessionPhase.playing ||
        _isProcessing ||
        _gameState == null ||
        !_gameState!.isPlaying ||
        !_gameState!.isHumanTurn) {
      return false;
    }

    final sessionId = _activeSessionId!;
    final epoch = _sessionEpoch;
    final usedSelection = List<Card>.unmodifiable(
      overrideSelectedCards ?? _selectedCards,
    );

    return _applyMoveInternal(
      sessionId: sessionId,
      epoch: epoch,
      card: card,
      selectedCards: usedSelection,
      byAI: false,
      isTimeoutAutoPlay: false,
      triggerAiTurn: triggerAiTurn || _autoScheduleAiInSession,
    );
  }

  Future<bool> _applyMoveInternal({
    required int sessionId,
    required int epoch,
    required Card card,
    required List<Card> selectedCards,
    required bool byAI,
    required bool isTimeoutAutoPlay,
    required bool triggerAiTurn,
  }) async {
    if (!_isSessionTokenValid(sessionId, epoch) || _gameState == null) {
      return false;
    }

    try {
      _isProcessing = true;
      _errorMessage = null;
      notifyListeners();

      final previousState = _gameState!;
      final prevCaptureCount = previousState.captureHistory.length;

      final nextState = playCardUseCase.execute(
        gameState: previousState,
        playedCard: card,
        selectedCards: selectedCards,
      );

      if (!_isSessionTokenValid(sessionId, epoch)) {
        return false;
      }

      _cancelTurnTimer(logIfCancelled: false);
      _turnEpoch++;

      final Capture? lastCapture =
          nextState.captureHistory.length > prevCaptureCount
              ? nextState.captureHistory.last
              : null;
      final isCapture =
          lastCapture != null && lastCapture.capturedCards.isNotEmpty;
      final isChkobba = lastCapture?.isChkobba ?? false;
      final isElHaya = isCapture &&
          (card.isSevenOfDiamonds ||
              lastCapture.capturedCards.any((c) => c.isSevenOfDiamonds));

      _gameState = nextState;
      _selectedCards = [];
      _isProcessing = false;
      _sessionPhase = _derivePhaseFromState(nextState);
      _lastTurnOutcome = TurnOutcome(
        sessionId: sessionId,
        turnEpoch: _turnEpoch,
        actorPlayerId: previousState.currentPlayer.id,
        playedCard: card,
        capturedCards: lastCapture?.capturedCards ?? const [],
        isCapture: isCapture,
        isChkobba: isChkobba,
        isElHaya: isElHaya,
        byAI: byAI,
        isTimeoutAutoPlay: isTimeoutAutoPlay,
        roundEnded: nextState.isRoundOver,
        gameEnded: nextState.isGameOver,
      );

      _emitOutcomeAudio(
        nextState: nextState,
        isCapture: isCapture,
        isChkobba: isChkobba,
        isElHaya: isElHaya,
      );

      if (nextState.isPlaying) {
        if (nextState.isHumanTurn) {
          _syncTimerWithCurrentTurn();
        } else if (nextState.isAITurn && triggerAiTurn && !_celebrationHold) {
          scheduleAITurn();
        }
      }

      notifyListeners();
      return true;
    } catch (e) {
      if (!_isSessionTokenValid(sessionId, epoch)) return false;
      _errorMessage = e.toString();
      _isProcessing = false;
      notifyListeners();
      return false;
    }
  }

  /// Schedules the next AI move with a cancellable timer tied to session/turn epochs.
  void scheduleAITurn({Duration? delay}) {
    _cancelScheduledAiTimer(logCancellation: false);
    if (!isSessionActive ||
        _sessionPhase != GameSessionPhase.playing ||
        _gameState == null ||
        !_gameState!.isPlaying ||
        !_gameState!.isAITurn) {
      return;
    }

    final sessionId = _activeSessionId!;
    final epoch = _sessionEpoch;
    final turnEpoch = _turnEpoch;
    final token = ++_aiRequestToken;

    _aiScheduleTimer = Timer(delay ?? _aiTurnDelay, () {
      _aiScheduleTimer = null;
      if (!_isValidAiExecutionToken(sessionId, epoch, turnEpoch, token)) {
        debugPrint(
            '[GameSession] AI_CANCELLED sessionId=$sessionId reason=scheduled_stale');
        return;
      }
      unawaited(
        _executeAiTurn(
          expectedSessionId: sessionId,
          expectedSessionEpoch: epoch,
          expectedTurnEpoch: turnEpoch,
          expectedAiToken: token,
        ),
      );
    });
  }

  // AI plays immediately (used by tests & direct calls)
  Future<void> playAITurn() async {
    if (!isSessionActive ||
        _sessionPhase != GameSessionPhase.playing ||
        _gameState == null ||
        !_gameState!.isPlaying ||
        !_gameState!.isAITurn ||
        _isProcessing) {
      return;
    }

    _cancelScheduledAiTimer(logCancellation: false);
    final sessionId = _activeSessionId!;
    final epoch = _sessionEpoch;
    final turnEpoch = _turnEpoch;
    final token = ++_aiRequestToken;

    await _executeAiTurn(
      expectedSessionId: sessionId,
      expectedSessionEpoch: epoch,
      expectedTurnEpoch: turnEpoch,
      expectedAiToken: token,
    );
  }

  Future<void> _executeAiTurn({
    required int expectedSessionId,
    required int expectedSessionEpoch,
    required int expectedTurnEpoch,
    required int expectedAiToken,
  }) async {
    if (!_isValidAiExecutionToken(
      expectedSessionId,
      expectedSessionEpoch,
      expectedTurnEpoch,
      expectedAiToken,
    )) {
      return;
    }

    debugPrint('[GameSession] AI_TURN_STARTED sessionId=$expectedSessionId');

    AIPlayer? ai = _aiPlayer;
    if (ai == null) {
      ai = AIPlayer(
        difficulty: _aiDifficulty,
        validateCaptureUseCase: validateCaptureUseCase,
        modelRunner: (modelRunnerFactory ?? _defaultModelRunnerFactory)(),
      );
      await ai.initializeModel();

      if (!_isValidAiExecutionToken(
        expectedSessionId,
        expectedSessionEpoch,
        expectedTurnEpoch,
        expectedAiToken,
      )) {
        await ai.dispose();
        debugPrint(
          '[GameSession] AI_CANCELLED sessionId=$expectedSessionId reason=aborted_after_lazy_init',
        );
        return;
      }
      _aiPlayer = ai;
      _logAiSessionInitialized();
    }

    try {
      _isProcessing = true;
      notifyListeners();

      final stopwatch = Stopwatch()..start();
      final move = await ai.selectMoveAsync(_gameState!);

      if (!_isValidAiExecutionToken(
        expectedSessionId,
        expectedSessionEpoch,
        expectedTurnEpoch,
        expectedAiToken,
      )) {
        debugPrint(
          '[GameSession] AI_CANCELLED sessionId=$expectedSessionId reason=session_ended_during_inference',
        );
        return;
      }

      debugPrint(
        '[AI] move selected: difficulty=$_aiDifficulty, '
        'backend=$aiActiveBackend, card=${move.card.id}, '
        'captures=${move.captureCards.map((c) => c.id).join(",")}, '
        'decisionMs=${stopwatch.elapsedMilliseconds}',
      );

      final remainingDelayMs =
          _aiMinPacingDelay.inMilliseconds - stopwatch.elapsedMilliseconds;
      if (remainingDelayMs > 0) {
        await _waitCancellableDelay(Duration(milliseconds: remainingDelayMs));
      }

      if (!_isValidAiExecutionToken(
        expectedSessionId,
        expectedSessionEpoch,
        expectedTurnEpoch,
        expectedAiToken,
      )) {
        debugPrint(
          '[GameSession] AI_CANCELLED sessionId=$expectedSessionId reason=session_ended_during_pacing',
        );
        return;
      }

      await _applyMoveInternal(
        sessionId: expectedSessionId,
        epoch: expectedSessionEpoch,
        card: move.card,
        selectedCards: List<Card>.unmodifiable(move.captureCards),
        byAI: true,
        isTimeoutAutoPlay: false,
        triggerAiTurn: _autoScheduleAiInSession,
      );
    } catch (e) {
      if (!_isValidAiExecutionToken(
        expectedSessionId,
        expectedSessionEpoch,
        expectedTurnEpoch,
        expectedAiToken,
      )) {
        debugPrint(
          '[GameSession] AI_CANCELLED sessionId=$expectedSessionId reason=terminated_on_error',
        );
        return;
      }
      _errorMessage = e.toString();
      _isProcessing = false;
      notifyListeners();
    }
  }

  /// Transition from roundEnd → new round.
  void startNextRound({bool waitForDealing = false}) {
    if (!isSessionActive || _gameState == null || !_gameState!.isRoundOver) {
      return;
    }

    _cancelTurnTimer(logIfCancelled: false);
    _cancelScheduledAiTimer(logCancellation: false);
    _turnEpoch++;
    _aiRequestToken++;
    _lastTurnOutcome = null;
    _selectedCards = [];

    _gameState = _gameState!.startNewRound().dealInitialCards();
    _sessionPhase = waitForDealing
        ? GameSessionPhase.dealing
        : _derivePhaseFromState(_gameState!);

    if (_sessionPhase == GameSessionPhase.dealing) {
      debugPrint('[GameSession] DEALING_STARTED sessionId=$_activeSessionId');
    } else if (_sessionPhase == GameSessionPhase.playing) {
      debugPrint('[GameSession] GAMEPLAY_STARTED sessionId=$_activeSessionId');
      _syncTimerWithCurrentTurn();
    }
    notifyListeners();
  }

  /// Starts another match with the current settings after safely tearing down
  /// timers and pending AI tasks from the previous session.
  Future<void> playAgain({
    bool waitForDealing = false,
    bool autoScheduleAITurn = false,
  }) async {
    if (_disposed || _gameState == null) return;

    final targetScore = _gameState!.targetScore;
    final playerName = _gameState!.players[0].name;
    final diff = _aiDifficulty;
    final personalityId = _aiPersonality.name;
    final timerSec = _turnTimeoutSeconds;
    final teamMode = _gameState!.isTeamMode;
    final partnerName = _aiPartnerName ?? 'Partenaire IA';

    await startQuickGameVsAI(
      playerName: playerName,
      aiDifficulty: diff,
      aiPersonalityId: personalityId,
      targetScore: targetScore,
      turnTimeoutSeconds: timerSec,
      waitForDealing: waitForDealing,
      autoScheduleAITurn: autoScheduleAITurn,
      isTeamMode: teamMode,
      partnerName: partnerName,
    );
  }

  // ═════════════════════════════════════════════════════════════════════
  //  TIMER LIFECYCLE
  // ═════════════════════════════════════════════════════════════════════

  void _syncTimerWithCurrentTurn() {
    _cancelTurnTimer(logIfCancelled: false);
    if (!isSessionActive ||
        _sessionPhase != GameSessionPhase.playing ||
        !isTimerEnabled ||
        _gameState == null ||
        !_gameState!.isPlaying ||
        !_gameState!.isHumanTurn) {
      return;
    }

    _isTimerPaused = false;
    _pausedRemainingDuration = null;
    _remainingSeconds = _turnTimeoutSeconds;
    _warnedTurnEpoch = -1;
    _turnDeadline = _nowProvider().add(Duration(seconds: _turnTimeoutSeconds));

    debugPrint(
      '[GameSession] TIMER_STARTED sessionId=$_activeSessionId duration=${_turnTimeoutSeconds}s',
    );
    _startPeriodicTicker();
  }

  void _startPeriodicTicker() {
    _turnTimer?.cancel();
    final sessionId = _activeSessionId;
    final epoch = _sessionEpoch;
    final turnEpoch = _turnEpoch;

    _turnTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      evaluateTimerTick(
        expectedSessionId: sessionId,
        expectedEpoch: epoch,
        expectedTurnEpoch: turnEpoch,
      );
    });
  }

  /// Pauses the active human turn timer (e.g. app backgrounded or overlay shown).
  void pauseTurnTimer() {
    if (_turnTimer == null || _isTimerPaused || _turnDeadline == null) return;
    final rem = _turnDeadline!.difference(_nowProvider());
    _pausedRemainingDuration = rem.isNegative ? Duration.zero : rem;
    _isTimerPaused = true;
    _turnTimer?.cancel();
    _turnTimer = null;
    notifyListeners();
  }

  /// Resumes the paused human turn timer if the same turn & session are active.
  void resumeTurnTimer() {
    if (!isSessionActive ||
        _sessionPhase != GameSessionPhase.playing ||
        !isTimerEnabled ||
        !_isTimerPaused ||
        _gameState == null ||
        !_gameState!.isPlaying ||
        !_gameState!.isHumanTurn) {
      return;
    }

    final remaining =
        _pausedRemainingDuration ?? Duration(seconds: _remainingSeconds);
    _pausedRemainingDuration = null;
    _isTimerPaused = false;
    _turnDeadline = _nowProvider().add(remaining);
    _startPeriodicTicker();
    notifyListeners();
  }

  void handleAppLifecycleState(AppLifecycleState state) {
    if (!isSessionActive) return;
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        pauseTurnTimer();
        break;
      case AppLifecycleState.resumed:
        resumeTurnTimer();
        break;
    }
  }

  /// Evaluates timer progress against wall clock (also callable in tests).
  @visibleForTesting
  void evaluateTimerTick({
    int? expectedSessionId,
    int? expectedEpoch,
    int? expectedTurnEpoch,
  }) {
    final sId = expectedSessionId ?? _activeSessionId;
    final ep = expectedEpoch ?? _sessionEpoch;
    final tEp = expectedTurnEpoch ?? _turnEpoch;

    if (sId == null ||
        !_isSessionTokenValid(sId, ep) ||
        tEp != _turnEpoch ||
        _sessionPhase != GameSessionPhase.playing ||
        _isTimerPaused ||
        _turnDeadline == null ||
        _gameState == null ||
        !_gameState!.isPlaying ||
        !_gameState!.isHumanTurn) {
      _cancelTurnTimer(logIfCancelled: false);
      return;
    }

    final remainingMs =
        _turnDeadline!.difference(_nowProvider()).inMilliseconds;
    final nextSeconds = remainingMs <= 0 ? 0 : ((remainingMs + 999) ~/ 1000);

    if (nextSeconds == 10 && _warnedTurnEpoch != _turnEpoch) {
      _warnedTurnEpoch = _turnEpoch;
      unawaited(audioService?.playTimerWarning());
    }

    if (nextSeconds <= 0) {
      _remainingSeconds = 0;
      _cancelTurnTimer(logIfCancelled: false);
      notifyListeners();
      unawaited(
          _executeTimeoutAutoPlay(sessionId: sId, epoch: ep, turnEpoch: tEp));
      return;
    }

    if (nextSeconds != _remainingSeconds) {
      _remainingSeconds = nextSeconds;
      notifyListeners();
    }
  }

  Future<void> _executeTimeoutAutoPlay({
    required int sessionId,
    required int epoch,
    required int turnEpoch,
  }) async {
    if (!_isSessionTokenValid(sessionId, epoch) ||
        turnEpoch != _turnEpoch ||
        _sessionPhase != GameSessionPhase.playing ||
        _isProcessing ||
        _gameState == null ||
        !_gameState!.isPlaying ||
        !_gameState!.isHumanTurn) {
      return;
    }

    final hand = _gameState!.currentPlayer.hand;
    if (hand.isEmpty) return;

    // Pick a mandatory capture if one exists on the table; otherwise drop first card.
    Card chosenCard = hand.first;
    List<Card> chosenTargets = const [];
    for (final candidate in hand) {
      final capture = validateCaptureUseCase.getBestCapture(
        playedCard: candidate,
        tableCards: _gameState!.tableCards,
      );
      if (capture.isNotEmpty) {
        chosenCard = candidate;
        chosenTargets = capture;
        break;
      }
    }

    await _applyMoveInternal(
      sessionId: sessionId,
      epoch: epoch,
      card: chosenCard,
      selectedCards: chosenTargets,
      byAI: false,
      isTimeoutAutoPlay: true,
      triggerAiTurn: _autoScheduleAiInSession,
    );
  }

  // ═════════════════════════════════════════════════════════════════════
  //  EXPLICIT SESSION TERMINATION (IDEMPOTENT)
  // ═════════════════════════════════════════════════════════════════════

  /// Explicit, idempotent session termination handler for Exit button,
  /// Android system back, route disposal, and restarting matches.
  Future<void> endGameSession({
    GameSessionEndReason reason = GameSessionEndReason.exit,
  }) {
    return _terminateActiveSessionInternal(
      reason: reason,
      stopAudio: reason != GameSessionEndReason.restart,
      notify: reason != GameSessionEndReason.disposed,
    );
  }

  Future<void> _terminateActiveSessionInternal({
    required GameSessionEndReason reason,
    required bool stopAudio,
    required bool notify,
  }) async {
    final prevSessionId = _activeSessionId;
    final hadLiveSession = prevSessionId != null &&
        !_isSessionTerminated &&
        _sessionPhase != GameSessionPhase.terminated;

    if (!hadLiveSession &&
        _turnTimer == null &&
        _aiScheduleTimer == null &&
        _aiPlayer == null &&
        _gameState == null) {
      if (stopAudio && reason != GameSessionEndReason.disposed) {
        await audioService?.stopGameAudio();
      }
      return;
    }

    debugPrint(
      '[GameSession] EXIT_REQUESTED sessionId=${prevSessionId ?? "none"} reason=${reason.name}',
    );

    _sessionEpoch++;
    _turnEpoch++;
    _aiRequestToken++;
    _isSessionTerminated = true;
    _sessionPhase = GameSessionPhase.terminated;
    _activeSessionId = null;

    _cancelTurnTimer(logIfCancelled: true, sessionIdForLog: prevSessionId);
    _cancelScheduledAiTimer(
        logCancellation: true, sessionIdForLog: prevSessionId);
    _cancelPacingWaiter();

    final aiToDispose = _aiPlayer;
    _aiPlayer = null;
    if (aiToDispose != null) {
      try {
        await aiToDispose.dispose();
      } catch (e) {
        debugPrint('[GameSession] AI dispose warning: $e');
      }
    }

    _gameState = null;
    _selectedCards = [];
    _lastTurnOutcome = null;
    _isProcessing = false;
    _celebrationHold = false;
    _errorMessage = null;
    _remainingSeconds = _turnTimeoutSeconds;
    _warnedTurnEpoch = -1;

    if (stopAudio && audioService != null) {
      if (reason == GameSessionEndReason.disposed ||
          reason == GameSessionEndReason.restart) {
        await audioService!.stopGameAudio();
      } else {
        await audioService!.enterLobby();
      }
      debugPrint(
          '[GameSession] AUDIO_STOPPED sessionId=${prevSessionId ?? "none"}');
    }

    debugPrint(
      '[GameSession] CLEANUP_COMPLETED sessionId=${prevSessionId ?? "none"}',
    );

    if (notify && !_disposed) {
      notifyListeners();
    }
  }

  // Get possible captures for a card
  CaptureOptions? getPossibleCaptures(Card card) {
    if (_gameState == null) return null;

    return validateCaptureUseCase.findPossibleCaptures(
      playedCard: card,
      tableCards: _gameState!.tableCards,
      isFinalMove: _gameState!.isFinalMove,
    );
  }

  // Clear error
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Clears transient last turn outcome after UI animation consumes it.
  void clearLastTurnOutcome() {
    _lastTurnOutcome = null;
  }

  // Reset game (delegates safely to session termination)
  void resetGame() {
    unawaited(endGameSession(reason: GameSessionEndReason.restart));
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(
      _terminateActiveSessionInternal(
        reason: GameSessionEndReason.disposed,
        stopAudio: true,
        notify: false,
      ),
    );
    super.dispose();
  }

  // ═════════════════════════════════════════════════════════════════════
  //  INTERNAL HELPERS
  // ═════════════════════════════════════════════════════════════════════

  bool _isSessionTokenValid(int sessionId, int epoch) =>
      !_disposed &&
      !_isSessionTerminated &&
      _activeSessionId == sessionId &&
      _sessionEpoch == epoch;

  bool _isValidAiExecutionToken(
    int sessionId,
    int epoch,
    int turnEpoch,
    int token,
  ) =>
      _isSessionTokenValid(sessionId, epoch) &&
      _turnEpoch == turnEpoch &&
      _aiRequestToken == token &&
      _sessionPhase == GameSessionPhase.playing &&
      _gameState != null &&
      _gameState!.isPlaying &&
      _gameState!.isAITurn;

  GameSessionPhase _derivePhaseFromState(GameState state) {
    if (state.isGameOver) return GameSessionPhase.gameEnd;
    if (state.isRoundOver) return GameSessionPhase.roundEnd;
    if (state.isPlaying) return GameSessionPhase.playing;
    return GameSessionPhase.idle;
  }

  void _cancelTurnTimer({
    required bool logIfCancelled,
    int? sessionIdForLog,
  }) {
    final hadTimer = _turnTimer != null || _isTimerPaused;
    _turnTimer?.cancel();
    _turnTimer = null;
    _isTimerPaused = false;
    _pausedRemainingDuration = null;
    _turnDeadline = null;
    if (logIfCancelled && hadTimer) {
      debugPrint(
        '[GameSession] TIMER_CANCELLED sessionId=${sessionIdForLog ?? _activeSessionId ?? "none"}',
      );
    }
  }

  void _cancelScheduledAiTimer({
    required bool logCancellation,
    int? sessionIdForLog,
  }) {
    final hadTimer = _aiScheduleTimer != null;
    _aiScheduleTimer?.cancel();
    _aiScheduleTimer = null;
    if (logCancellation && hadTimer) {
      debugPrint(
        '[GameSession] AI_CANCELLED sessionId=${sessionIdForLog ?? _activeSessionId ?? "none"}',
      );
    }
  }

  Future<void> _waitCancellableDelay(Duration duration) {
    _cancelPacingWaiter();
    final completer = Completer<void>();
    _aiPacingCompleter = completer;
    _aiPacingTimer = Timer(duration, () {
      if (!completer.isCompleted) {
        completer.complete();
      }
      _aiPacingCompleter = null;
      _aiPacingTimer = null;
    });
    return completer.future;
  }

  void _cancelPacingWaiter() {
    _aiPacingTimer?.cancel();
    _aiPacingTimer = null;
    final c = _aiPacingCompleter;
    _aiPacingCompleter = null;
    if (c != null && !c.isCompleted) {
      c.complete();
    }
  }

  void _emitOutcomeAudio({
    required GameState nextState,
    required bool isCapture,
    required bool isChkobba,
    required bool isElHaya,
  }) {
    final audio = audioService;
    if (audio == null || _isSessionTerminated) return;

    if (isCapture) {
      unawaited(audio.playCardCapture());
    } else {
      unawaited(audio.playCardPlace());
    }
    if (!_uiHandlesSpecialEventAudio) {
      if (isChkobba) {
        unawaited(audio.playChkobba());
      } else if (isElHaya) {
        unawaited(audio.playElHaya());
      }
    }
    if (nextState.isGameOver) {
      final isHumanWinner =
          nextState.winnerPlayerId == nextState.players.first.id;
      if (isHumanWinner) {
        unawaited(audio.playVictory());
      } else {
        unawaited(audio.playDefeat());
      }
    } else if (nextState.isRoundOver) {
      unawaited(audio.playRoundEnd());
    }
  }

  static ChkobbaModelRunner _defaultModelRunnerFactory() => LiteRtModelRunner();

  void _logAiSessionInitialized() {
    debugPrint(
      '[AI] session initialized: difficulty=$_aiDifficulty, '
      'isModelLoaded=$isAiModelLoaded, backend=$aiActiveBackend, '
      'error=${aiModelLoadError ?? "none"}',
    );
  }
}
