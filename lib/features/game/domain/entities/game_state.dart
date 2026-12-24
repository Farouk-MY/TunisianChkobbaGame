// lib/features/game/domain/entities/game_state.dart

import 'package:equatable/equatable.dart';
import 'card.dart';
import 'player.dart';
import 'team.dart';
import 'capture.dart';
import '../../../../core/constants/game_constants.dart';

/// Game phase enumeration
enum GamePhase {
  setup, // Game is being set up
  dealing, // Cards are being dealt
  playing, // Active gameplay
  roundEnd, // Round has ended, calculating scores
  gameEnd, // Game has ended, showing final results
}

/// Policy controlling when Chkobba sweeps are disallowed at the end of a round.
///
/// Provisional Milestone 02A decision (pending owner confirmation):
/// [finalCardOfRound] suppresses Chkobba only on the actual final card played
/// in the round (`deck.isEmpty && totalCardsInHands == 1`), rather than across
/// the entire final deal.
enum FinalMoveRule {
  finalCardOfRound,
  entireFinalDeal,
}

/// Represents the complete state of a Chkobba game
class GameState extends Equatable {
  static const Object _unset = Object();

  /// Provisional round-end Chkobba policy (see [FinalMoveRule]).
  static const FinalMoveRule finalMoveRule = FinalMoveRule.finalCardOfRound;

  /// Centralized policy determining which player acts first in a round.
  ///
  /// Provisional Milestone 02A decision: preserves index `0` in every round
  /// without inventing an unconfirmed dealer-rotation rule.
  static int resolveStartingPlayerIndex({
    required List<Player> players,
    required int roundNumber,
  }) {
    return 0;
  }

  /// Compute whether playing in this state falls under the round-end Chkobba ban.
  static bool computeIsFinalMove({
    required GamePhase phase,
    required List<Card> deck,
    required List<Player> players,
    FinalMoveRule rule = finalMoveRule,
  }) {
    if (phase != GamePhase.playing || deck.isNotEmpty) {
      return false;
    }

    switch (rule) {
      case FinalMoveRule.finalCardOfRound:
        final remainingInHands = players.fold<int>(
          0,
          (sum, player) => sum + player.hand.length,
        );
        return remainingInHands == 1;
      case FinalMoveRule.entireFinalDeal:
        return players.any((player) => player.hand.isNotEmpty);
    }
  }

  /// Unique game identifier
  final String gameId;

  /// Current game phase
  final GamePhase phase;

  /// List of players in the game
  final List<Player> players;

  /// Index of the current player (whose turn it is)
  final int currentPlayerIndex;

  /// Cards currently on the table
  final List<Card> tableCards;

  /// Remaining cards in the deck
  final List<Card> deck;

  /// History of all captures made in the current round
  final List<Capture> captureHistory;

  /// ID of the player who last captured cards (for end-of-round rule)
  final String? lastCapturerPlayerId;

  /// Target score to win the game
  final int targetScore;

  /// Current round number
  final int roundNumber;

  /// Whether this is the final move of the round
  final bool isFinalMove;

  /// List of teams in 2v2 mode (empty for 1v1 games)
  final List<Team> teams;

  /// ID of the winning player (if game has ended)
  final String? winnerPlayerId;

  /// ID of the winning team (if 2v2 game has ended)
  final String? winnerTeamId;

  /// Timestamp when the game started
  final DateTime startTime;

  /// Timestamp of the last action
  final DateTime lastActionTime;

  const GameState({
    required this.gameId,
    required this.phase,
    required this.players,
    required this.currentPlayerIndex,
    required this.tableCards,
    required this.deck,
    required this.captureHistory,
    this.lastCapturerPlayerId,
    this.targetScore = GameConstants.defaultTargetScore,
    this.roundNumber = 1,
    this.isFinalMove = false,
    this.teams = const [],
    this.winnerPlayerId,
    this.winnerTeamId,
    required this.startTime,
    required this.lastActionTime,
  });

  // ==================== COMPUTED PROPERTIES ====================

  /// Get the current player
  Player get currentPlayer => players[currentPlayerIndex];

  /// Check if it's a human player's turn
  bool get isHumanTurn => currentPlayer.isHuman;

  /// Check if it's an AI player's turn
  bool get isAITurn => currentPlayer.isAI;

  /// Check if game is in active play
  bool get isPlaying => phase == GamePhase.playing;

  /// Check if game has ended
  bool get isGameOver => phase == GamePhase.gameEnd;

  /// Check if round has ended
  bool get isRoundOver => phase == GamePhase.roundEnd;

  /// Get number of players
  int get playerCount => players.length;

  /// Get number of cards remaining in deck
  int get deckSize => deck.length;

  /// Check if deck is empty
  bool get isDeckEmpty => deck.isEmpty;

  /// Check if all players have no cards
  bool get allPlayersOutOfCards => players.every((p) => p.hand.isEmpty);

  /// Check if table is empty
  bool get isTableEmpty => tableCards.isEmpty;

  /// Whether playing right now counts as the final move of the round.
  bool get isFinalMoveForCurrentPlay =>
      isFinalMove ||
      computeIsFinalMove(phase: phase, deck: deck, players: players);

  /// Get the winning player (if game has ended)
  Player? get winner {
    if (winnerPlayerId == null) return null;
    return players.firstWhere((p) => p.id == winnerPlayerId);
  }

  /// Get player who last captured
  Player? get lastCapturer {
    if (lastCapturerPlayerId == null) return null;
    try {
      return players.firstWhere((p) => p.id == lastCapturerPlayerId);
    } catch (e) {
      return null;
    }
  }

  /// Get player by ID
  Player? getPlayerById(String playerId) {
    try {
      return players.firstWhere((p) => p.id == playerId);
    } catch (e) {
      return null;
    }
  }

  /// Get player by index
  Player? getPlayerByIndex(int index) {
    if (index < 0 || index >= players.length) return null;
    return players[index];
  }

  /// Whether this is a 2v2 team match
  bool get isTeamMode => teams.length == 2 && players.length == 4;

  /// Get the team containing [playerId] in 2v2 mode
  Team? getTeamForPlayer(String playerId) {
    for (final t in teams) {
      if (t.hasPlayer(playerId)) return t;
    }
    return null;
  }

  /// Get winning team (if 2v2 game has ended)
  Team? get winningTeam {
    if (winnerTeamId == null) return null;
    for (final t in teams) {
      if (t.id == winnerTeamId) return t;
    }
    return null;
  }

  /// Get sorted players by score (descending)
  List<Player> getPlayersByScore() {
    final sorted = List<Player>.from(players);
    sorted.sort((a, b) => b.score.compareTo(a.score));
    return sorted;
  }

  /// Get the leading player
  Player get leadingPlayer => getPlayersByScore().first;

  // ==================== FACTORY CONSTRUCTORS ====================

  /// Create a new game
  factory GameState.newGame({
    required String gameId,
    required List<Player> players,
    int targetScore = GameConstants.defaultTargetScore,
    List<Team> teams = const [],
  }) {
    // Validate inputs
    if (players.length < GameConstants.minPlayers ||
        players.length > GameConstants.maxPlayers) {
      throw ArgumentError(
        'Invalid player count: ${players.length}. '
        'Must be between ${GameConstants.minPlayers} and ${GameConstants.maxPlayers}',
      );
    }

    if (teams.isNotEmpty && (teams.length != 2 || players.length != 4)) {
      throw ArgumentError('2v2 team mode requires 2 teams and 4 players');
    }

    if (!GameConstants.isValidTargetScore(targetScore)) {
      throw ArgumentError('Invalid target score: $targetScore');
    }

    final now = DateTime.now();

    // Create and shuffle deck
    final deck = Deck.createAndShuffle();

    // Set starting player via centralized round starter policy
    final starterIndex = resolveStartingPlayerIndex(
      players: players,
      roundNumber: 1,
    );
    final updatedPlayers = [
      for (int i = 0; i < players.length; i++)
        players[i].setCurrentTurn(i == starterIndex),
    ];

    final syncedTeams = [
      for (final t in teams) t.syncFromPlayers(updatedPlayers),
    ];

    return GameState(
      gameId: gameId,
      phase: GamePhase.setup,
      players: updatedPlayers,
      currentPlayerIndex: starterIndex,
      tableCards: const [],
      deck: deck,
      captureHistory: const [],
      targetScore: targetScore,
      roundNumber: 1,
      teams: syncedTeams,
      startTime: now,
      lastActionTime: now,
    );
  }

  // ==================== GAME ACTIONS ====================

  /// Deal initial cards (3 to each player, 4 to table)
  GameState dealInitialCards() {
    if (phase != GamePhase.setup && phase != GamePhase.dealing) {
      throw StateError('Cannot deal initial cards in phase: $phase');
    }

    if (deck.length <
        (playerCount * GameConstants.cardsPerDeal +
            GameConstants.initialTableCards)) {
      throw StateError('Not enough cards in deck to deal');
    }

    var remainingDeck = List<Card>.from(deck);
    final updatedPlayers = <Player>[];

    // Deal cards to each player
    for (final player in players) {
      final playerCards =
          remainingDeck.take(GameConstants.cardsPerDeal).toList();
      remainingDeck = remainingDeck.skip(GameConstants.cardsPerDeal).toList();
      updatedPlayers.add(player.addCardsToHand(playerCards));
    }

    // Deal cards to table
    final newTableCards =
        remainingDeck.take(GameConstants.initialTableCards).toList();
    remainingDeck =
        remainingDeck.skip(GameConstants.initialTableCards).toList();

    return copyWith(
      phase: GamePhase.playing,
      players: updatedPlayers,
      teams: isTeamMode
          ? [for (final t in teams) t.syncFromPlayers(updatedPlayers)]
          : teams,
      tableCards: newTableCards,
      deck: remainingDeck,
      isFinalMove: computeIsFinalMove(
        phase: GamePhase.playing,
        deck: remainingDeck,
        players: updatedPlayers,
      ),
      lastActionTime: DateTime.now(),
    );
  }

  /// Deal next round of cards (3 to each player)
  GameState dealNextRound() {
    if (phase != GamePhase.playing) {
      throw StateError('Cannot deal next round in phase: $phase');
    }

    if (deck.length < playerCount * GameConstants.cardsPerDeal) {
      throw StateError('Not enough cards in deck to deal');
    }

    var remainingDeck = List<Card>.from(deck);
    final updatedPlayers = <Player>[];

    // Deal cards to each player
    for (final player in players) {
      final playerCards =
          remainingDeck.take(GameConstants.cardsPerDeal).toList();
      remainingDeck = remainingDeck.skip(GameConstants.cardsPerDeal).toList();
      updatedPlayers.add(player.addCardsToHand(playerCards));
    }

    return copyWith(
      phase: GamePhase.playing,
      players: updatedPlayers,
      teams: isTeamMode
          ? [for (final t in teams) t.syncFromPlayers(updatedPlayers)]
          : teams,
      deck: remainingDeck,
      isFinalMove: computeIsFinalMove(
        phase: GamePhase.playing,
        deck: remainingDeck,
        players: updatedPlayers,
      ),
      lastActionTime: DateTime.now(),
    );
  }

  /// Play a card and execute capture
  GameState playCard(Card card, Capture capture) {
    if (!isPlaying) {
      throw StateError('Game is not in playing phase: $phase');
    }

    // Validate that the card is in current player's hand
    if (!currentPlayer.hand.contains(card)) {
      throw StateError('Card not in player hand: $card');
    }

    if (capture.playedCard != card) {
      throw StateError('Capture playedCard does not match played card: $card');
    }

    if (capture.playerId != currentPlayer.id) {
      throw StateError('Capture playerId does not match current player');
    }

    // Validate capture against authoritative rules before any state mutation
    if (!capture.isValid() ||
        !CaptureValidator.isValidCaptureSelection(
          playedCard: card,
          selectedCards: capture.capturedCards,
          tableCards: tableCards,
          playerHand: currentPlayer.hand,
        )) {
      throw StateError('Invalid capture: ${capture.getSummary()}');
    }

    final expectedChkobba = capture.isCaptureSuccessful &&
        CaptureValidator.isChkobba(
          capture.capturedCards,
          tableCards,
          isFinalMoveForCurrentPlay,
        );
    if (capture.isChkobba != expectedChkobba) {
      throw StateError(
        'Invalid Chkobba flag on capture: ${capture.getSummary()}',
      );
    }

    // Update table cards (removing captured cards cleanly without side effects)
    final updatedTableCards = List<Card>.from(tableCards);
    if (capture.isCaptureSuccessful) {
      for (final capturedCard in capture.capturedCards) {
        if (!updatedTableCards.remove(capturedCard)) {
          throw StateError('Captured card not found on table: $capturedCard');
        }
      }
    } else {
      updatedTableCards.add(card);
    }

    // Update current player
    var updatedPlayer = currentPlayer.removeCardFromHand(card);
    if (capture.isCaptureSuccessful) {
      updatedPlayer = updatedPlayer.addCapturedCards(capture.allCards);
      if (capture.isChkobba) {
        updatedPlayer = updatedPlayer.incrementChkobba();
      }
    }

    // Update players list
    final updatedPlayers = List<Player>.from(players);
    updatedPlayers[currentPlayerIndex] = updatedPlayer;

    // Add to capture history
    final updatedHistory = [...captureHistory, capture];

    // Update last capturer if capture was successful
    final newLastCapturer =
        capture.isCaptureSuccessful ? currentPlayer.id : lastCapturerPlayerId;

    return copyWith(
      players: updatedPlayers,
      teams: isTeamMode
          ? [for (final t in teams) t.syncFromPlayers(updatedPlayers)]
          : teams,
      tableCards: updatedTableCards,
      captureHistory: updatedHistory,
      lastCapturerPlayerId: newLastCapturer,
      isFinalMove: computeIsFinalMove(
        phase: phase,
        deck: deck,
        players: updatedPlayers,
      ),
      lastActionTime: DateTime.now(),
    );
  }

  /// Move to next player's turn
  GameState nextTurn() {
    // Clear current player's turn flag
    final updatedPlayers = List<Player>.from(players);
    updatedPlayers[currentPlayerIndex] =
        updatedPlayers[currentPlayerIndex].setCurrentTurn(false);

    // Move to next player
    final nextIndex = (currentPlayerIndex + 1) % playerCount;
    updatedPlayers[nextIndex] = updatedPlayers[nextIndex].setCurrentTurn(true);

    return copyWith(
      players: updatedPlayers,
      teams: isTeamMode
          ? [for (final t in teams) t.syncFromPlayers(updatedPlayers)]
          : teams,
      currentPlayerIndex: nextIndex,
      isFinalMove: computeIsFinalMove(
        phase: phase,
        deck: deck,
        players: updatedPlayers,
      ),
      lastActionTime: DateTime.now(),
    );
  }

  /// End the current round
  GameState endRound() {
    if (!isPlaying) {
      throw StateError('Cannot end round outside playing phase: $phase');
    }

    // Give remaining table cards to last capturer
    var updatedPlayers = List<Player>.from(players);

    if (lastCapturerPlayerId != null && tableCards.isNotEmpty) {
      final capturerIndex =
          updatedPlayers.indexWhere((p) => p.id == lastCapturerPlayerId);

      if (capturerIndex != -1) {
        updatedPlayers[capturerIndex] =
            updatedPlayers[capturerIndex].addCapturedCards(tableCards);
      }
    }

    return copyWith(
      phase: GamePhase.roundEnd,
      players: updatedPlayers,
      teams: isTeamMode
          ? [for (final t in teams) t.syncFromPlayers(updatedPlayers)]
          : teams,
      tableCards: const [], // Clear table
      isFinalMove: false,
      lastActionTime: DateTime.now(),
    );
  }

  /// Start a new round
  GameState startNewRound() {
    // Create new shuffled deck
    final newDeck = Deck.createAndShuffle();

    final nextRoundNumber = roundNumber + 1;
    final starterIndex = resolveStartingPlayerIndex(
      players: players,
      roundNumber: nextRoundNumber,
    );

    // Reset players for new round (clears hands, captured cards, chkobbas, isCurrentTurn)
    final resetPlayers = players.map((p) => p.resetForNewRound()).toList();

    // Set starting player via centralized round starter policy
    final updatedPlayers = [
      for (int i = 0; i < resetPlayers.length; i++)
        resetPlayers[i].setCurrentTurn(i == starterIndex),
    ];

    final resetTeams = isTeamMode
        ? [
            for (final t in teams)
              t.resetForNewRound().syncFromPlayers(updatedPlayers)
          ]
        : teams;

    return copyWith(
      phase: GamePhase.dealing,
      players: updatedPlayers,
      teams: resetTeams,
      currentPlayerIndex: starterIndex,
      tableCards: const [],
      deck: newDeck,
      captureHistory: const [],
      lastCapturerPlayerId: null,
      roundNumber: nextRoundNumber,
      isFinalMove: false,
      winnerPlayerId: null,
      winnerTeamId: null,
      lastActionTime: DateTime.now(),
    );
  }

  /// End the game with a winner
  GameState endGame(String winnerPlayerId, {String? winnerTeamId}) {
    return copyWith(
      phase: GamePhase.gameEnd,
      winnerPlayerId: winnerPlayerId,
      winnerTeamId: winnerTeamId,
      isFinalMove: false,
      lastActionTime: DateTime.now(),
    );
  }

  // ==================== UTILITY METHODS ====================

  /// Create a copy with optional changes.
  ///
  /// Nullable fields [lastCapturerPlayerId], [winnerPlayerId], and
  /// [winnerTeamId] can be explicitly cleared by passing `null` or setting
  /// [clearLastCapturer] / [clearWinner].
  GameState copyWith({
    String? gameId,
    GamePhase? phase,
    List<Player>? players,
    int? currentPlayerIndex,
    List<Card>? tableCards,
    List<Card>? deck,
    List<Capture>? captureHistory,
    Object? lastCapturerPlayerId = _unset,
    int? targetScore,
    int? roundNumber,
    bool? isFinalMove,
    List<Team>? teams,
    Object? winnerPlayerId = _unset,
    Object? winnerTeamId = _unset,
    DateTime? startTime,
    DateTime? lastActionTime,
    bool clearLastCapturer = false,
    bool clearWinner = false,
  }) {
    final String? nextLastCapturer = clearLastCapturer
        ? null
        : (identical(lastCapturerPlayerId, _unset)
            ? this.lastCapturerPlayerId
            : lastCapturerPlayerId as String?);
    final String? nextWinner = clearWinner
        ? null
        : (identical(winnerPlayerId, _unset)
            ? this.winnerPlayerId
            : winnerPlayerId as String?);
    final String? nextWinnerTeam = clearWinner
        ? null
        : (identical(winnerTeamId, _unset)
            ? this.winnerTeamId
            : winnerTeamId as String?);

    return GameState(
      gameId: gameId ?? this.gameId,
      phase: phase ?? this.phase,
      players: players ?? this.players,
      currentPlayerIndex: currentPlayerIndex ?? this.currentPlayerIndex,
      tableCards: tableCards ?? this.tableCards,
      deck: deck ?? this.deck,
      captureHistory: captureHistory ?? this.captureHistory,
      lastCapturerPlayerId: nextLastCapturer,
      targetScore: targetScore ?? this.targetScore,
      roundNumber: roundNumber ?? this.roundNumber,
      isFinalMove: isFinalMove ?? this.isFinalMove,
      teams: teams ?? this.teams,
      winnerPlayerId: nextWinner,
      winnerTeamId: nextWinnerTeam,
      startTime: startTime ?? this.startTime,
      lastActionTime: lastActionTime ?? this.lastActionTime,
    );
  }

  // ==================== SERIALIZATION ====================

  /// Convert to map for Realtime broadcast or persistence.
  /// [forPlayer] — if provided, masks opponent hands and unrevealed deck cards.
  Map<String, dynamic> toMap({String? forPlayer}) {
    final maskedDeck = forPlayer != null
        ? List.generate(
            deck.length,
            (_) => const {'rank': 0, 'suit': 'hidden', 'id': 'hidden'},
          )
        : deck.map((c) => c.toMap()).toList();

    final serializedPlayers = players.map((p) {
      final map = p.toMap();
      if (forPlayer != null && p.id != forPlayer) {
        map['hand'] = List.generate(
          p.hand.length,
          (_) => const {'rank': 0, 'suit': 'hidden', 'id': 'hidden'},
        );
      }
      return map;
    }).toList();

    final serializedTeams = teams.map((t) {
      final tMap = t.toMap();
      if (forPlayer != null) {
        tMap['players'] = t.players.map((p) {
          final pMap = p.toMap();
          if (p.id != forPlayer) {
            pMap['hand'] = List.generate(
              p.hand.length,
              (_) => const {'rank': 0, 'suit': 'hidden', 'id': 'hidden'},
            );
          }
          return pMap;
        }).toList();
      }
      return tMap;
    }).toList();

    return {
      'gameId': gameId,
      'phase': phase.toString().split('.').last,
      'players': serializedPlayers,
      'teams': serializedTeams,
      'currentPlayerIndex': currentPlayerIndex,
      'tableCards': tableCards.map((c) => c.toMap()).toList(),
      'deckCount': deck.length,
      'deck': maskedDeck,
      'captureHistory': captureHistory.map((c) => c.toMap()).toList(),
      'lastCapturerPlayerId': lastCapturerPlayerId,
      'targetScore': targetScore,
      'roundNumber': roundNumber,
      'isFinalMove': isFinalMove,
      'winnerPlayerId': winnerPlayerId,
      'winnerTeamId': winnerTeamId,
      'startTime': startTime.toIso8601String(),
      'lastActionTime': lastActionTime.toIso8601String(),
    };
  }

  /// Create from a map (received via Realtime broadcast or server projection).
  factory GameState.fromMap(Map<String, dynamic> map) {
    final rawDeck = map['deck'] as List<dynamic>?;
    final deckCount = map['deckCount'] as int?;
    final parsedDeck = rawDeck != null
        ? rawDeck.map((c) => Card.fromMap(c as Map<String, dynamic>)).toList()
        : List<Card>.generate(
            deckCount ?? 0,
            (_) => const Card(rank: 0, suit: 'hidden', id: 'hidden'),
          );

    return GameState(
      gameId: map['gameId'] as String,
      phase: GamePhase.values.firstWhere(
        (e) => e.toString().split('.').last == map['phase'],
      ),
      players: (map['players'] as List<dynamic>)
          .map((p) => Player.fromMap(p as Map<String, dynamic>))
          .toList(),
      teams: (map['teams'] as List<dynamic>? ?? const [])
          .map((t) => Team.fromMap(t as Map<String, dynamic>))
          .toList(),
      currentPlayerIndex: map['currentPlayerIndex'] as int,
      tableCards: (map['tableCards'] as List<dynamic>)
          .map((c) => Card.fromMap(c as Map<String, dynamic>))
          .toList(),
      deck: parsedDeck,
      captureHistory: (map['captureHistory'] as List<dynamic>)
          .map((c) => Capture.fromMap(c as Map<String, dynamic>))
          .toList(),
      lastCapturerPlayerId: map['lastCapturerPlayerId'] as String?,
      targetScore: map['targetScore'] as int? ?? 21,
      roundNumber: map['roundNumber'] as int? ?? 1,
      isFinalMove: map['isFinalMove'] as bool? ?? false,
      winnerPlayerId: map['winnerPlayerId'] as String?,
      winnerTeamId: map['winnerTeamId'] as String?,
      startTime: DateTime.parse(map['startTime'] as String),
      lastActionTime: DateTime.parse(map['lastActionTime'] as String),
    );
  }

  // ==================== EQUATABLE IMPLEMENTATION ====================

  @override
  List<Object?> get props => [
        gameId,
        phase,
        players,
        teams,
        currentPlayerIndex,
        tableCards,
        deck,
        captureHistory,
        lastCapturerPlayerId,
        targetScore,
        roundNumber,
        isFinalMove,
        winnerPlayerId,
        winnerTeamId,
        startTime,
        lastActionTime,
      ];

  @override
  String toString() => 'GameState(Phase: $phase, Round: $roundNumber, '
      'Current: ${currentPlayer.name}, Table: ${tableCards.length})';
}
