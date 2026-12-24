// lib/features/game/domain/usecases/initialize_game_usecase.dart

import '../entities/game_state.dart';
import '../entities/player.dart';
import '../entities/team.dart';
import '../../../../core/constants/game_constants.dart';

class InitializeGameUseCase {
  /// Create a new game with given configuration
  GameState execute({
    required List<Player> players,
    int targetScore = GameConstants.defaultTargetScore,
  }) {
    // Validate players
    if (players.isEmpty) {
      throw ArgumentError('At least one player required');
    }

    if (players.length < GameConstants.minPlayers ||
        players.length > GameConstants.maxPlayers) {
      throw ArgumentError(
        'Player count must be between ${GameConstants.minPlayers} '
        'and ${GameConstants.maxPlayers}',
      );
    }

    // Validate target score
    if (!GameConstants.isValidTargetScore(targetScore)) {
      throw ArgumentError(
        'Invalid target score. Must be one of: '
        '${GameConstants.availableTargetScores.join(", ")}',
      );
    }

    // Generate unique game ID
    final gameId = _generateGameId();

    // Reset all players
    final resetPlayers = players.map((p) => p.resetCompletely()).toList();

    // Create new game state
    var gameState = GameState.newGame(
      gameId: gameId,
      players: resetPlayers,
      targetScore: targetScore,
    );

    // Deal initial cards
    gameState = gameState.dealInitialCards();

    return gameState;
  }

  /// Create a quick game vs AI
  GameState createQuickGameVsAI({
    required String playerName,
    String aiDifficulty = GameConstants.defaultAiDifficulty,
    int targetScore = GameConstants.defaultTargetScore,
  }) {
    final players = [
      Player.human(
        id: 'player_1',
        name: playerName,
      ),
      Player.ai(
        id: 'ai_1',
        name: 'AI Opponent',
        aiDifficulty: aiDifficulty,
      ),
    ];

    return execute(
      players: players,
      targetScore: targetScore,
    );
  }

  /// Create a local multiplayer game
  GameState createLocalMultiplayer({
    required List<String> playerNames,
    int targetScore = GameConstants.defaultTargetScore,
  }) {
    final players = playerNames
        .asMap()
        .entries
        .map((entry) => Player.human(
              id: 'player_${entry.key + 1}',
              name: entry.value,
            ))
        .toList();

    return execute(
      players: players,
      targetScore: targetScore,
    );
  }

  /// Create a 2v2 team game with alternating turn order: A0 -> B0 -> A1 -> B1.
  GameState executeTeamGame({
    required List<Player> players,
    required List<Team> teams,
    int targetScore = GameConstants.defaultTargetScore,
  }) {
    if (players.length != 4 || teams.length != 2) {
      throw ArgumentError('2v2 team game requires 4 players and 2 teams');
    }
    if (!GameConstants.isValidTargetScore(targetScore)) {
      throw ArgumentError(
        'Invalid target score. Must be one of: '
        '${GameConstants.availableTargetScores.join(", ")}',
      );
    }

    final gameId = _generateGameId();
    final resetPlayers = players.map((p) => p.resetCompletely()).toList();
    final resetTeams = [
      for (final t in teams) t.syncFromPlayers(resetPlayers),
    ];

    var gameState = GameState.newGame(
      gameId: gameId,
      players: resetPlayers,
      teams: resetTeams,
      targetScore: targetScore,
    );
    gameState = gameState.dealInitialCards();
    return gameState;
  }

  /// Create an offline 2v2 match: [Human (0), AI Opp 1 (1), AI Partner (2), AI Opp 2 (3)].
  GameState createTeamGameVsAI({
    required String playerName,
    String partnerName = 'Partenaire IA',
    String aiDifficulty = GameConstants.defaultAiDifficulty,
    int targetScore = GameConstants.defaultTargetScore,
  }) {
    final human = Player.human(id: 'player_1', name: playerName);
    final opp1 = Player.ai(
      id: 'ai_opp_1',
      name: 'Adversaire 1',
      aiDifficulty: aiDifficulty,
    );
    final partner = Player.ai(
      id: 'ai_partner',
      name: partnerName,
      aiDifficulty: aiDifficulty,
    );
    final opp2 = Player.ai(
      id: 'ai_opp_2',
      name: 'Adversaire 2',
      aiDifficulty: aiDifficulty,
    );

    final teamHuman = Team(
      id: 'team_1',
      name: playerName,
      players: [human, partner],
    );
    final teamAi = Team(
      id: 'team_2',
      name: 'Équipe IA',
      players: [opp1, opp2],
    );

    return executeTeamGame(
      players: [human, opp1, partner, opp2],
      teams: [teamHuman, teamAi],
      targetScore: targetScore,
    );
  }

  String _generateGameId() {
    return 'game_${DateTime.now().millisecondsSinceEpoch}';
  }
}
