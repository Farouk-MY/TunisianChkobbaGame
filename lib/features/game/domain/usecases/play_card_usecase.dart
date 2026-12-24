// lib/features/game/domain/usecases/play_card_usecase.dart

import '../entities/card.dart';
import '../entities/game_state.dart';
import 'validate_capture_usecase.dart';
import 'calculate_score_usecase.dart';

class PlayCardUseCase {
  final ValidateCaptureUseCase validateCaptureUseCase;
  final CalculateScoreUseCase calculateScoreUseCase;

  PlayCardUseCase({
    required this.validateCaptureUseCase,
    required this.calculateScoreUseCase,
  });

  /// Execute a complete turn: play card, capture, update state
  GameState execute({
    required GameState gameState,
    required Card playedCard,
    required List<Card> selectedCards,
  }) {
    // Validate turn
    if (!gameState.isPlaying) {
      throw StateError('Game is not in playing phase');
    }

    if (!gameState.currentPlayer.hand.contains(playedCard)) {
      throw StateError('Card not in current player hand');
    }

    // Validate capture
    final isValid = validateCaptureUseCase.isValidCapture(
      playedCard: playedCard,
      selectedCards: selectedCards,
      tableCards: gameState.tableCards,
      playerHand: gameState.currentPlayer.hand,
    );

    if (!isValid) {
      throw StateError('Invalid capture');
    }

    // Create capture using accurate final-move state
    final capture = validateCaptureUseCase.createCapture(
      playedCard: playedCard,
      selectedCards: selectedCards,
      tableCards: gameState.tableCards,
      playerId: gameState.currentPlayer.id,
      isFinalMove: gameState.isFinalMoveForCurrentPlay,
      playerHand: gameState.currentPlayer.hand,
    );

    // Execute capture and update game state
    var updatedState = gameState.playCard(playedCard, capture);

    // Move to next turn
    updatedState = updatedState.nextTurn();

    // Check if round should end
    if (updatedState.allPlayersOutOfCards) {
      if (updatedState.isDeckEmpty) {
        // Round is over
        updatedState = _endRound(updatedState);
      } else {
        // Deal next round of cards
        updatedState = updatedState.dealNextRound();
      }
    }

    return updatedState;
  }

  GameState _endRound(GameState gameState) {
    // End the round (gives remaining cards to last capturer)
    var updatedState = gameState.endRound();

    if (updatedState.isTeamMode) {
      final teamRoundScores = calculateScoreUseCase.calculateTeamRoundScores(
        updatedState.players,
        updatedState.teams,
      );

      final updatedTeams = [
        for (final team in updatedState.teams)
          team
              .syncFromPlayers(updatedState.players)
              .addScore(teamRoundScores.getTotalScore(team.id)),
      ];

      final updatedPlayers = updatedState.players.map((player) {
        final team = updatedTeams.firstWhere((t) => t.hasPlayer(player.id));
        return player.updateScore(team.score);
      }).toList();

      updatedState = updatedState.copyWith(
        players: updatedPlayers,
        teams: updatedTeams,
      );

      final winnerTeamId = calculateScoreUseCase.checkTeamWinner(
        updatedTeams,
        updatedState.targetScore,
      );

      if (winnerTeamId != null) {
        final winningTeam =
            updatedTeams.firstWhere((t) => t.id == winnerTeamId);
        updatedState = updatedState.endGame(
          winningTeam.player1.id,
          winnerTeamId: winnerTeamId,
        );
      }
      return updatedState;
    }

    // Calculate scores (1v1 / non-team)
    final roundScores = calculateScoreUseCase.calculateRoundScores(
      updatedState.players,
    );

    // Update player scores
    final updatedPlayers = updatedState.players.map((player) {
      final roundScore = roundScores.getTotalScore(player.id);
      return player.addPoints(roundScore);
    }).toList();

    updatedState = updatedState.copyWith(players: updatedPlayers);

    // Check for winner
    final winnerId = calculateScoreUseCase.checkWinner(
      updatedPlayers,
      updatedState.targetScore,
    );

    if (winnerId != null) {
      // Game over!
      updatedState = updatedState.endGame(winnerId);
    }
    // Otherwise, stay in roundEnd phase.
    // The UI will show the score board, then call GameProvider.startNextRound()
    // which handles startNewRound() + dealInitialCards().

    return updatedState;
  }
}
