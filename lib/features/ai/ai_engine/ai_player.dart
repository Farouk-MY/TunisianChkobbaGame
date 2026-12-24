// lib/features/ai/ai_engine/ai_player.dart

import 'dart:math';

import '../../../core/constants/game_constants.dart';
import '../../game/domain/entities/card.dart';
import '../../game/domain/entities/game_state.dart';
import '../../game/domain/usecases/validate_capture_usecase.dart';
import 'ai_legal_move_generator.dart';
import 'ai_personality.dart';
import 'ai_tactical_evaluator.dart';
import 'chkobba_feature_encoder.dart';
import 'chkobba_model_runner.dart';
import 'litert_model_runner.dart';

/// Rule-compliant AI Player supporting Easy (beginner), Medium (trained `.tflite`
/// policy), Hard (`.tflite` + strategic tactical boost + 2-ply lookahead), and
/// Expert (deep determinized lookahead + public opponent modeling + exact endgame solver).
class AIPlayer {
  final String difficulty;
  final AiPersonality personality;
  final Random _random;
  final AiLegalMoveGenerator _moveGenerator;
  final ChkobbaModelRunner _modelRunner;

  bool _initialized = false;
  bool _disposed = false;

  AIPlayer({
    this.difficulty = GameConstants.aiMedium,
    this.personality = AiPersonality.respectful,
    Random? random,
    ValidateCaptureUseCase? validateCaptureUseCase,
    ChkobbaModelRunner? modelRunner,
  })  : _random = random ?? Random(),
        _moveGenerator = AiLegalMoveGenerator(
          validateCaptureUseCase: validateCaptureUseCase,
        ),
        _modelRunner = modelRunner ?? LiteRtModelRunner();

  /// Whether the on-device neural runner is initialized and active.
  bool get isModelLoaded => _modelRunner.isLoaded;

  /// Active inference backend label (`'litert_xnnpack'`, fallback, etc.).
  String get activeBackend => difficulty == GameConstants.aiEasy
      ? 'easy_heuristic'
      : _modelRunner.runtimeBackend;

  /// Diagnostic error message if neural asset initialization failed/fell back.
  String? get modelLoadError => _modelRunner.loadError;

  /// Initialize the model runner once per controller/session lifecycle.
  Future<void> initializeModel({
    String assetPath = ChkobbaModelRunner.defaultModelAssetPath,
  }) async {
    if (_disposed || _initialized) return;
    _initialized = true;
    if (difficulty == GameConstants.aiEasy) {
      return;
    }
    await _modelRunner.initialize(assetPath: assetPath);
  }

  /// Asynchronous move selection (preferred path for LiteRT / XNNPACK inference).
  Future<AIMove> selectMoveAsync(GameState gameState) async {
    if (_disposed) {
      throw StateError('Cannot select move on a disposed AIPlayer');
    }
    _assertPlayableState(gameState);

    if (!_initialized &&
        (difficulty == GameConstants.aiMedium ||
            difficulty == GameConstants.aiHard ||
            difficulty == GameConstants.aiExpert)) {
      await initializeModel();
    }

    final legalMoves = _moveGenerator.generateForState(gameState);
    if (legalMoves.isEmpty) {
      throw StateError('AI has no legal moves available');
    }

    final chosen = await _dispatchAsync(gameState, legalMoves);
    return _validateAndWrapMove(gameState, chosen);
  }

  /// Synchronous move selection (uses Easy heuristic or synchronous tactical fallback).
  AIMove selectMove(GameState gameState) {
    if (_disposed) {
      throw StateError('Cannot select move on a disposed AIPlayer');
    }
    _assertPlayableState(gameState);

    final legalMoves = _moveGenerator.generateForState(gameState);
    if (legalMoves.isEmpty) {
      throw StateError('AI has no legal moves available');
    }

    final chosen = difficulty == GameConstants.aiEasy
        ? _selectEasyCandidate(legalMoves)
        : _selectBestTacticalCandidate(gameState, legalMoves);

    return _validateAndWrapMove(gameState, chosen);
  }

  Future<AiCandidateMove> _dispatchAsync(
    GameState gameState,
    List<AiCandidateMove> legalMoves,
  ) async {
    switch (difficulty) {
      case GameConstants.aiEasy:
        return _selectEasyCandidate(legalMoves);

      case GameConstants.aiMedium:
        return _selectMediumAsync(gameState, legalMoves);

      case GameConstants.aiHard:
        return AiTacticalEvaluator.selectWithDeterminizedSearch(
          state: gameState,
          legalMoves: legalMoves,
          moveGenerator: _moveGenerator,
          modelRunner: _modelRunner,
          determinizations: 4,
          random: _random,
          maxBudgetMs: 65,
          useStrategicBoost: true,
          enableExactEndgame: false,
          personality: personality,
        );

      case GameConstants.aiExpert:
        return AiTacticalEvaluator.selectWithDeterminizedSearch(
          state: gameState,
          legalMoves: legalMoves,
          moveGenerator: _moveGenerator,
          modelRunner: _modelRunner,
          determinizations: 8,
          random: _random,
          maxBudgetMs: 110,
          useStrategicBoost: true,
          enableExactEndgame: true,
          personality: personality,
        );

      default:
        return _selectMediumAsync(gameState, legalMoves);
    }
  }

  /// Easy: 100% legal, favors simple captures with controlled randomness.
  AiCandidateMove _selectEasyCandidate(List<AiCandidateMove> legalMoves) {
    if (legalMoves.length == 1) return legalMoves.first;

    final captures = legalMoves.where((m) => m.isCapture).toList();
    if (captures.isNotEmpty && _random.nextDouble() < 0.775) {
      return captures[_random.nextInt(captures.length)];
    }
    return legalMoves[_random.nextInt(legalMoves.length)];
  }

  /// Medium: Uses trained `.tflite` candidate scorer (1-ply) with deterministic tie-breaking.
  Future<AiCandidateMove> _selectMediumAsync(
    GameState gameState,
    List<AiCandidateMove> legalMoves,
  ) async {
    if (legalMoves.length == 1) return legalMoves.first;

    if (_modelRunner.isLoaded) {
      try {
        final batch = ChkobbaFeatureEncoder.encodeBatchForState(
          state: gameState,
          candidates: legalMoves,
        );
        final scores = await _modelRunner.scoreCandidates(batch);
        if (scores.length == legalMoves.length &&
            scores.every((v) => v.isFinite)) {
          return _pickBestWithSeededTieBreak(legalMoves, scores);
        }
      } catch (_) {
        // Fall through to rule-compliant tactical fallback.
      }
    }

    return _selectBestTacticalCandidate(gameState, legalMoves);
  }

  AiCandidateMove _selectBestTacticalCandidate(
    GameState gameState,
    List<AiCandidateMove> legalMoves,
  ) {
    if (legalMoves.length == 1) return legalMoves.first;
    final scores = <double>[
      for (final mv in legalMoves)
        AiTacticalEvaluator.tacticalScoreCandidate(
          state: gameState,
          candidate: mv,
        ),
    ];
    return _pickBestWithSeededTieBreak(legalMoves, scores);
  }

  AiCandidateMove _pickBestWithSeededTieBreak(
    List<AiCandidateMove> moves,
    List<double> scores,
  ) {
    var bestVal = scores.first;
    final tiedIndices = <int>[0];
    for (var i = 1; i < moves.length; i++) {
      final v = scores[i];
      if (v > bestVal + 1e-6) {
        bestVal = v;
        tiedIndices
          ..clear()
          ..add(i);
      } else if ((v - bestVal).abs() <= 1e-6) {
        tiedIndices.add(i);
      }
    }
    final chosenIdx = tiedIndices.length == 1
        ? tiedIndices.first
        : tiedIndices[_random.nextInt(tiedIndices.length)];
    return moves[chosenIdx];
  }

  void _assertPlayableState(GameState gameState) {
    if (gameState.isGameOver || !gameState.isPlaying) {
      throw StateError(
        'AI cannot act outside playing phase (${gameState.phase})',
      );
    }
    if (gameState.currentPlayer.hand.isEmpty) {
      throw StateError('AI has no cards to play');
    }
  }

  AIMove _validateAndWrapMove(GameState gameState, AiCandidateMove chosen) {
    final isValid = _moveGenerator.validateSelection(
      state: gameState,
      playedCard: chosen.playedCard,
      capturedCards: chosen.capturedCards,
    );
    if (!isValid) {
      throw StateError(
        'AI produced an illegal move (${chosen.playedCard} -> ${chosen.capturedCards})',
      );
    }
    return AIMove(
      card: chosen.playedCard,
      captureCards: List<Card>.unmodifiable(chosen.capturedCards),
    );
  }

  /// Dispose native inference resources safely.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _modelRunner.dispose();
  }
}

/// Represents an AI move decision validated by the domain rules engine.
class AIMove {
  final Card card;
  final List<Card> captureCards;

  AIMove({
    required this.card,
    required this.captureCards,
  });

  bool get isCapture => captureCards.isNotEmpty;
}
