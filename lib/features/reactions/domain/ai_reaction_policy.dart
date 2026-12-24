import 'dart:math';

import '../../ai/ai_engine/ai_personality.dart';
import '../../game/domain/entities/game_state.dart';
import '../../game/presentation/providers/game_provider.dart';
import 'reaction_models.dart';

/// Importance tier controlling whether a game event justifies an AI reaction.
enum ReactionImportanceTier {
  none,
  low,
  medium,
  high,
  critical,
}

/// Context-aware, non-spamming AI reaction selector connected to real game outcomes.
///
/// Enforces:
/// - Silence by default on ordinary moves
/// - Cooldown window (default >= 8 seconds)
/// - Event deduplication per turnEpoch / sessionId
/// - Personality modulation ([AiPersonality])
/// - Character-specific reaction mapping (King video reactions vs Queen WebP reactions)
class AIReactionPolicy {
  AIReactionPolicy({
    this.minCooldown = const Duration(seconds: 8),
    DateTime Function()? nowProvider,
    Random? random,
  })  : _nowProvider = nowProvider ?? DateTime.now,
        _random = random ?? Random();

  final Duration minCooldown;
  final DateTime Function() _nowProvider;
  final Random _random;

  DateTime? _lastReactionAt;
  String? _lastDedupKey;

  void reset() {
    _lastReactionAt = null;
    _lastDedupKey = null;
  }

  /// Evaluates [outcome] and [state] and optionally returns a [ReactionId].
  ///
  /// When [mascot] is [MascotCharacter.king], maps outcomes onto King's three
  /// video reactions (`laughing`, `crying`, `angry`). When [mascot] is
  /// [MascotCharacter.queen] (default for backward compatibility), returns
  /// Queen's six WebP reactions.
  ReactionId? evaluateTurnOutcome({
    required TurnOutcome outcome,
    required GameState state,
    required AiPersonality personality,
    String aiPlayerId = 'ai_1',
    bool reactionsEnabled = true,
    MascotCharacter mascot = MascotCharacter.queen,
  }) {
    if (!reactionsEnabled) return null;

    final dedupKey =
        '${outcome.sessionId}_${outcome.turnEpoch}_${outcome.roundEnded}_${outcome.gameEnded}';
    if (dedupKey == _lastDedupKey) return null;

    final now = _nowProvider();
    final isCritical =
        outcome.gameEnded || outcome.isChkobba || outcome.isElHaya;
    if (!isCritical &&
        _lastReactionAt != null &&
        now.difference(_lastReactionAt!) < minCooldown) {
      return null;
    }

    final aiScore = _scoreForSide(state, aiPlayerId);
    final humanScore = _opponentScore(state, aiPlayerId);
    final closeScore = (state.targetScore - aiScore).abs() <= 3 &&
        (aiScore - humanScore).abs() <= 2;

    ReactionImportanceTier tier = ReactionImportanceTier.none;
    ReactionId? candidate;

    if (outcome.gameEnded) {
      final aiWon = _didAiWin(state, aiPlayerId);
      tier = ReactionImportanceTier.critical;
      if (aiWon) {
        candidate = mascot == MascotCharacter.king
            ? ReactionId.laughing
            : (personality == AiPersonality.respectful
                ? ReactionId.respect
                : ReactionId.celebration);
      } else {
        candidate = mascot == MascotCharacter.king
            ? ReactionId.crying
            : (personality == AiPersonality.competitive ||
                    personality == AiPersonality.playful
                ? ReactionId.disappointed
                : ReactionId.applause);
      }
    } else if (outcome.isChkobba) {
      tier = ReactionImportanceTier.high;
      if (outcome.byAI) {
        candidate = mascot == MascotCharacter.king
            ? ReactionId.laughing
            : (personality == AiPersonality.calm
                ? ReactionId.respect
                : ReactionId.celebration);
      } else {
        candidate = mascot == MascotCharacter.king
            ? ReactionId.angry
            : (personality == AiPersonality.respectful
                ? ReactionId.applause
                : ReactionId.surprise);
      }
    } else if (outcome.isElHaya) {
      tier = ReactionImportanceTier.high;
      if (mascot == MascotCharacter.king) {
        candidate = outcome.byAI ? ReactionId.laughing : ReactionId.angry;
      } else {
        candidate = outcome.byAI ? ReactionId.celebration : ReactionId.surprise;
      }
    } else if (outcome.roundEnded) {
      tier = ReactionImportanceTier.medium;
      if (aiScore > humanScore) {
        candidate = mascot == MascotCharacter.king
            ? ReactionId.laughing
            : ReactionId.respect;
      } else if (humanScore - aiScore >= 4) {
        candidate = mascot == MascotCharacter.king
            ? ReactionId.crying
            : ReactionId.disappointed;
      }
    } else if (outcome.isCapture && outcome.capturedCards.length >= 3) {
      tier = ReactionImportanceTier.medium;
      if (mascot == MascotCharacter.king) {
        candidate = outcome.byAI ? ReactionId.laughing : ReactionId.angry;
      } else {
        candidate = outcome.byAI ? ReactionId.applause : ReactionId.surprise;
      }
    } else if (!outcome.byAI && closeScore && state.isAITurn) {
      tier = ReactionImportanceTier.low;
      candidate = mascot == MascotCharacter.king
          ? ReactionId.crying
          : ReactionId.thinking;
    }

    if (candidate == null || tier == ReactionImportanceTier.none) {
      return null;
    }

    // Probability gate modulated by personality; high/critical always fire
    final baseProb = switch (tier) {
      ReactionImportanceTier.critical => 1.0,
      ReactionImportanceTier.high => 0.92,
      ReactionImportanceTier.medium => 0.55,
      ReactionImportanceTier.low => 0.35,
      ReactionImportanceTier.none => 0.0,
    };
    final adjustedProb =
        (baseProb * personality.reactionFrequencyMultiplier).clamp(0.0, 1.0);
    if (tier != ReactionImportanceTier.critical &&
        _random.nextDouble() > adjustedProb) {
      return null;
    }

    _lastReactionAt = now;
    _lastDedupKey = dedupKey;
    return candidate;
  }

  int _scoreForSide(GameState state, String playerId) {
    if (state.isTeamMode) {
      return state.getTeamForPlayer(playerId)?.score ?? 0;
    }
    return state.getPlayerById(playerId)?.score ?? 0;
  }

  int _opponentScore(GameState state, String playerId) {
    if (state.isTeamMode) {
      final myTeam = state.getTeamForPlayer(playerId);
      final opp = state.teams.where((t) => t.id != myTeam?.id).firstOrNull;
      return opp?.score ?? 0;
    }
    final opp = state.players.where((p) => p.id != playerId).firstOrNull;
    return opp?.score ?? 0;
  }

  bool _didAiWin(GameState state, String aiPlayerId) {
    if (state.isTeamMode && state.winnerTeamId != null) {
      return state.getTeamForPlayer(aiPlayerId)?.id == state.winnerTeamId;
    }
    return state.winnerPlayerId == aiPlayerId;
  }
}
