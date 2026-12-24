// lib/features/game/domain/usecases/calculate_score_usecase.dart

import '../entities/game_state.dart';
import '../entities/player.dart';
import '../entities/team.dart';
import '../../../../core/constants/game_constants.dart';

class CalculateScoreUseCase {
  /// Calculate round scores for all players (1v1 / free-for-all)
  RoundScores calculateRoundScores(List<Player> players) {
    final scores = <String, PlayerScore>{};

    for (final player in players) {
      final playerScore = PlayerScore(
        playerId: player.id,
        playerName: player.name,
        carta: 0,
        dinari: 0,
        sevenOfDiamonds: 0,
        bermila: 0,
        chkobba: player.chkobbas,
      );

      scores[player.id] = playerScore;
    }

    // Carta: Most cards
    final cartaWinner = _findMostCards(players);
    if (cartaWinner != null) {
      scores[cartaWinner.id] = scores[cartaWinner.id]!.copyWith(
        carta: GameConstants.pointsForMostCards,
      );
    }

    // Dinari: Most diamonds
    final dinariWinner = _findMostDiamonds(players);
    if (dinariWinner != null) {
      scores[dinariWinner.id] = scores[dinariWinner.id]!.copyWith(
        dinari: GameConstants.pointsForMostDiamonds,
      );
    }

    // 7 of Diamonds
    final sevenOfDiamondsWinner = _findSevenOfDiamonds(players);
    if (sevenOfDiamondsWinner != null) {
      scores[sevenOfDiamondsWinner.id] =
          scores[sevenOfDiamondsWinner.id]!.copyWith(
        sevenOfDiamonds: GameConstants.pointsForSevenOfDiamonds,
      );
    }

    // Bermila: Most sevens (tiebreaker: most sixes)
    final bermilaWinner = _findBermila(players);
    if (bermilaWinner != null) {
      scores[bermilaWinner.id] = scores[bermilaWinner.id]!.copyWith(
        bermila: GameConstants.pointsForMostSevens,
      );
    }

    return RoundScores(playerScores: scores);
  }

  /// Calculate round scores for 2v2 teams by aggregating both partners' captures and chkobbas.
  RoundScores calculateTeamRoundScores(List<Player> players, List<Team> teams) {
    final virtualTeams = [
      for (final team in teams)
        Player(
          id: team.id,
          name: team.name,
          type: PlayerType.human,
          capturedCards: [
            for (final member in team.players)
              ...players
                  .firstWhere((p) => p.id == member.id, orElse: () => member)
                  .capturedCards,
          ],
          chkobbas: team.players.fold<int>(
            0,
            (sum, member) =>
                sum +
                players
                    .firstWhere((p) => p.id == member.id, orElse: () => member)
                    .chkobbas,
          ),
          score: team.score,
        ),
    ];
    return calculateRoundScores(virtualTeams);
  }

  /// Check if a team has won a 2v2 game (>= targetScore and >= 2-point lead).
  String? checkTeamWinner(List<Team> teams, int targetScore) {
    final virtualTeams = [
      for (final t in teams)
        Player(
          id: t.id,
          name: t.name,
          type: PlayerType.human,
          score: t.score,
        ),
    ];
    return checkWinner(virtualTeams, targetScore);
  }

  /// Compute live round tallies & provisional leaders without duplicating scoring logic.
  ProvisionalRoundBreakdown calculateProvisionalBreakdown(GameState state) {
    if (state.isTeamMode) {
      final t0 = state.teams[0].syncFromPlayers(state.players);
      final t1 = state.teams[1].syncFromPlayers(state.players);
      final virtualPlayers = [
        Player(
          id: t0.id,
          name: t0.name,
          type: PlayerType.human,
          capturedCards: t0.capturedCards,
          chkobbas: t0.chkobbas,
          score: t0.score,
        ),
        Player(
          id: t1.id,
          name: t1.name,
          type: PlayerType.human,
          capturedCards: t1.capturedCards,
          chkobbas: t1.chkobbas,
          score: t1.score,
        ),
      ];
      return _buildProvisionalFromEntities(state, virtualPlayers);
    }
    return _buildProvisionalFromEntities(state, state.players);
  }

  ProvisionalRoundBreakdown _buildProvisionalFromEntities(
    GameState state,
    List<Player> sides,
  ) {
    final roundScores = calculateRoundScores(sides);
    final entries = <ProvisionalSideStats>[
      for (final side in sides)
        ProvisionalSideStats(
          sideId: side.id,
          sideName: side.name,
          confirmedScore: side.score,
          capturedCount: side.capturedCardCount,
          diamondsCount: side.diamondCount,
          hasSevenOfDiamonds: side.hasSevenOfDiamonds,
          sevensCount: side.sevenCount,
          sixesCount: side.sixCount,
          chkobbasCount: side.chkobbas,
          provisionalScore: roundScores.getPlayerScore(side.id)!,
        ),
    ];
    return ProvisionalRoundBreakdown(
      roundNumber: state.roundNumber,
      targetScore: state.targetScore,
      isConfirmed: state.isRoundOver || state.isGameOver,
      isTeamMode: state.isTeamMode,
      sides: entries,
    );
  }

  /// Check if any player has won the game
  String? checkWinner(List<Player> players, int targetScore) {
    final sorted = List<Player>.from(players)
      ..sort((a, b) => b.score.compareTo(a.score));

    final leader = sorted.first;

    // Must reach target score
    if (leader.score < targetScore) return null;

    // Must have at least 2-point lead
    if (sorted.length > 1) {
      final secondPlace = sorted[1];
      if (leader.score - secondPlace.score < GameConstants.minPointLeadToWin) {
        return null;
      }
    }

    return leader.id;
  }

  Player? _findMostCards(List<Player> players) {
    if (players.isEmpty) return null;

    final sorted = List<Player>.from(players)
      ..sort((a, b) => b.capturedCardCount.compareTo(a.capturedCardCount));

    final leader = sorted.first;

    // Check for tie
    if (sorted.length > 1 &&
        sorted[1].capturedCardCount == leader.capturedCardCount) {
      return null; // No point awarded on tie
    }

    return leader;
  }

  Player? _findMostDiamonds(List<Player> players) {
    if (players.isEmpty) return null;

    final sorted = List<Player>.from(players)
      ..sort((a, b) => b.diamondCount.compareTo(a.diamondCount));

    final leader = sorted.first;

    // Check for tie
    if (sorted.length > 1 && sorted[1].diamondCount == leader.diamondCount) {
      return null;
    }

    return leader;
  }

  Player? _findSevenOfDiamonds(List<Player> players) {
    for (final player in players) {
      if (player.hasSevenOfDiamonds) return player;
    }
    return null;
  }

  Player? _findBermila(List<Player> players) {
    if (players.isEmpty) return null;

    final sorted = List<Player>.from(players)
      ..sort((a, b) {
        // First compare sevens
        final sevenCompare = b.sevenCount.compareTo(a.sevenCount);
        if (sevenCompare != 0) return sevenCompare;

        // Tiebreaker: compare sixes
        return b.sixCount.compareTo(a.sixCount);
      });

    final leader = sorted.first;

    // Check for tie (both sevens and sixes must match)
    if (sorted.length > 1) {
      final second = sorted[1];
      if (second.sevenCount == leader.sevenCount &&
          second.sixCount == leader.sixCount) {
        return null;
      }
    }

    return leader;
  }
}

class RoundScores {
  final Map<String, PlayerScore> playerScores;

  const RoundScores({required this.playerScores});

  int getTotalScore(String playerId) {
    final score = playerScores[playerId];
    if (score == null) return 0;
    return score.totalScore;
  }

  PlayerScore? getPlayerScore(String playerId) => playerScores[playerId];
}

class PlayerScore {
  final String playerId;
  final String playerName;
  final int carta;
  final int dinari;
  final int sevenOfDiamonds;
  final int bermila;
  final int chkobba;

  const PlayerScore({
    required this.playerId,
    required this.playerName,
    required this.carta,
    required this.dinari,
    required this.sevenOfDiamonds,
    required this.bermila,
    required this.chkobba,
  });

  int get totalScore => carta + dinari + sevenOfDiamonds + bermila + chkobba;

  PlayerScore copyWith({
    int? carta,
    int? dinari,
    int? sevenOfDiamonds,
    int? bermila,
    int? chkobba,
  }) {
    return PlayerScore(
      playerId: playerId,
      playerName: playerName,
      carta: carta ?? this.carta,
      dinari: dinari ?? this.dinari,
      sevenOfDiamonds: sevenOfDiamonds ?? this.sevenOfDiamonds,
      bermila: bermila ?? this.bermila,
      chkobba: chkobba ?? this.chkobba,
    );
  }
}

class ProvisionalSideStats {
  final String sideId;
  final String sideName;
  final int confirmedScore;
  final int capturedCount;
  final int diamondsCount;
  final bool hasSevenOfDiamonds;
  final int sevensCount;
  final int sixesCount;
  final int chkobbasCount;
  final PlayerScore provisionalScore;

  const ProvisionalSideStats({
    required this.sideId,
    required this.sideName,
    required this.confirmedScore,
    required this.capturedCount,
    required this.diamondsCount,
    required this.hasSevenOfDiamonds,
    required this.sevensCount,
    required this.sixesCount,
    required this.chkobbasCount,
    required this.provisionalScore,
  });
}

class ProvisionalRoundBreakdown {
  final int roundNumber;
  final int targetScore;
  final bool isConfirmed;
  final bool isTeamMode;
  final List<ProvisionalSideStats> sides;

  const ProvisionalRoundBreakdown({
    required this.roundNumber,
    required this.targetScore,
    required this.isConfirmed,
    required this.isTeamMode,
    required this.sides,
  });
}
