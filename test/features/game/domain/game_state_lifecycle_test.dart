import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/features/game/domain/entities/capture.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';
import 'package:chkobba_tn/features/game/domain/usecases/calculate_score_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/initialize_game_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/play_card_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';

void main() {
  late InitializeGameUseCase initGame;
  late ValidateCaptureUseCase validateCapture;
  late CalculateScoreUseCase calculateScore;
  late PlayCardUseCase playCardUseCase;

  setUp(() {
    initGame = InitializeGameUseCase();
    validateCapture = ValidateCaptureUseCase();
    calculateScore = CalculateScoreUseCase();
    playCardUseCase = PlayCardUseCase(
      validateCaptureUseCase: validateCapture,
      calculateScoreUseCase: calculateScore,
    );
  });

  Card card(int rank, String suit) => Card.fromRankAndSuit(rank, suit);

  List<Card> collectAllCards(GameState state) {
    return [
      ...state.deck,
      ...state.tableCards,
      for (final player in state.players) ...player.hand,
      for (final player in state.players) ...player.capturedCards,
    ];
  }

  void expectConserved40Cards(GameState state) {
    final all = collectAllCards(state);
    expect(all.length, GameConstants.totalCards);
    expect(all.map((c) => c.id).toSet().length, GameConstants.totalCards);
  }

  group('Game initialization and target scores', () {
    test(
        'rejects invalid player counts and unsupported target scores such as 16',
        () {
      final p1 = Player.human(id: 'p1', name: 'P1');
      final p2 = Player.human(id: 'p2', name: 'P2');
      final p3 = Player.human(id: 'p3', name: 'P3');
      final p4 = Player.human(id: 'p4', name: 'P4');
      final p5 = Player.human(id: 'p5', name: 'P5');

      expect(() => initGame.execute(players: [p1]), throwsArgumentError);
      expect(
        () => initGame.execute(players: [p1, p2, p3, p4, p5]),
        throwsArgumentError,
      );
      expect(
        () => initGame.execute(players: [p1, p2], targetScore: 16),
        throwsArgumentError,
      );

      for (final target in GameConstants.availableTargetScores) {
        final state = initGame.execute(players: [p1, p2], targetScore: target);
        expect(state.targetScore, target);
        expectConserved40Cards(state);
      }
    });

    test(
        'deals 3 cards per player, 4 to table, and isolates round starter policy',
        () {
      final state =
          initGame.createLocalMultiplayer(playerNames: ['Amina', 'Youssef']);

      expect(state.phase, GamePhase.playing);
      expect(state.players.length, 2);
      expect(state.players[0].hand.length, 3);
      expect(state.players[1].hand.length, 3);
      expect(state.tableCards.length, 4);
      expect(state.deck.length, 30);
      expect(state.isFinalMove, isFalse);
      expect(
        state.currentPlayerIndex,
        GameState.resolveStartingPlayerIndex(
          players: state.players,
          roundNumber: 1,
        ),
      );
      expect(state.players[0].isCurrentTurn, isTrue);
      expect(state.players[1].isCurrentTurn, isFalse);
      expectConserved40Cards(state);
    });
  });

  group('GameState.copyWith nullable clear semantics (CHK-005)', () {
    test(
        'copyWith clears lastCapturerPlayerId and winnerPlayerId when null or clear flag passed',
        () {
      final p1 = Player.human(id: 'p1', name: 'P1');
      final p2 = Player.human(id: 'p2', name: 'P2');
      final base = GameState.newGame(
        gameId: 'g1',
        players: [p1, p2],
      ).copyWith(
        lastCapturerPlayerId: 'p1',
        winnerPlayerId: 'p2',
      );

      expect(base.lastCapturerPlayerId, 'p1');
      expect(base.winnerPlayerId, 'p2');

      // Omitting fields preserves them.
      final preserved = base.copyWith(roundNumber: 2);
      expect(preserved.lastCapturerPlayerId, 'p1');
      expect(preserved.winnerPlayerId, 'p2');

      // Passing explicit null clears them.
      final clearedByNull = base.copyWith(
        lastCapturerPlayerId: null,
        winnerPlayerId: null,
      );
      expect(clearedByNull.lastCapturerPlayerId, isNull);
      expect(clearedByNull.winnerPlayerId, isNull);

      // Passing explicit clear flags also clears them.
      final clearedByFlags = base.copyWith(
        clearLastCapturer: true,
        clearWinner: true,
      );
      expect(clearedByFlags.lastCapturerPlayerId, isNull);
      expect(clearedByFlags.winnerPlayerId, isNull);
    });
  });

  group('Final move Chkobba rule (CHK-006) & full round lifecycle', () {
    test(
        'isFinalMove stays false during final deal and becomes true only on actual last card of round',
        () {
      final p1 = Player.human(id: 'p1', name: 'P1');
      final p2 = Player.human(id: 'p2', name: 'P2');

      // Deterministic 10-card end-of-round deck slice:
      // 4 initial-like/table cards don't matter; build final deal state right after 5th deal,
      // then play final deal through 6 turns. Also verify a 40-card deterministic round!
      final orderedDeck = [
        // Initial deal: P1(3), P2(3), Table(4)
        card(1, GameConstants.hearts),
        card(2, GameConstants.hearts),
        card(3, GameConstants.hearts),
        card(4, GameConstants.hearts),
        card(5, GameConstants.hearts),
        card(6, GameConstants.hearts),
        card(7, GameConstants.hearts),
        card(12, GameConstants.hearts),
        card(11, GameConstants.hearts),
        card(13, GameConstants.hearts),
        // Remaining 30 cards (deals 2..6 in order)
        ...Deck.createFullDeck().where((c) => c.suit != GameConstants.hearts),
      ];

      final now = DateTime(2026);
      var state = GameState(
        gameId: 'det_round',
        phase: GamePhase.setup,
        players: [p1.setCurrentTurn(true), p2],
        currentPlayerIndex: 0,
        tableCards: const [],
        deck: orderedDeck,
        captureHistory: const [],
        targetScore: 21,
        roundNumber: 1,
        startTime: now,
        lastActionTime: now,
      ).dealInitialCards();

      expectConserved40Cards(state);
      expect(state.isFinalMove, isFalse);

      var turnCount = 0;
      var observedFinalDealEarlyMove = false;
      var observedFinalCardTrue = false;

      while (state.phase == GamePhase.playing) {
        final hand = state.currentPlayer.hand;
        final played = hand.first;
        final selected = validateCapture.getBestCapture(
          playedCard: played,
          tableCards: state.tableCards,
        );

        if (state.deck.isEmpty) {
          final remainingInHands = state.players.fold<int>(
            0,
            (sum, p) => sum + p.hand.length,
          );
          if (remainingInHands > 1) {
            observedFinalDealEarlyMove = true;
            expect(state.isFinalMove, isFalse);
          } else if (remainingInHands == 1) {
            observedFinalCardTrue = true;
            expect(state.isFinalMove, isTrue);
          }
        } else {
          expect(state.isFinalMove, isFalse);
        }

        state = playCardUseCase.execute(
          gameState: state,
          playedCard: played,
          selectedCards: selected,
        );
        turnCount++;
        expectConserved40Cards(state);
      }

      expect(turnCount, 36); // 40 - 4 initial table cards
      expect(observedFinalDealEarlyMove, isTrue);
      expect(observedFinalCardTrue, isTrue);
      expect(state.phase, anyOf(GamePhase.roundEnd, GamePhase.gameEnd));
      expect(state.tableCards, isEmpty);
      expect(state.deck, isEmpty);
      expect(state.allPlayersOutOfCards, isTrue);
      expect(state.isFinalMove, isFalse);
      expect(
        state.players.fold<int>(0, (s, p) => s + p.capturedCardCount),
        GameConstants.totalCards,
      );
    });

    test(
        'final deal awards valid Chkobba before final card, forbids Chkobba on very last card',
        () {
      final p1 = Player.human(id: 'p1', name: 'P1');
      final p2 = Player.human(id: 'p2', name: 'P2');

      // Deck has exact 6 cards left for final deal:
      // P1 gets [7S, 2H, 3H], P2 gets [4H, 5H, 6S].
      final finalDeck = [
        card(7, GameConstants.spades),
        card(2, GameConstants.hearts),
        card(3, GameConstants.hearts),
        card(4, GameConstants.hearts),
        card(5, GameConstants.hearts),
        card(6, GameConstants.spades),
      ];
      final now = DateTime(2026);

      // Turn 1 of final deal: P1 sweeps 7D on table -> valid Chkobba!
      // Turn 6 (last card of round): P2 holds 6S and sweeps 6H on table -> NOT a Chkobba!
      var state = GameState(
        gameId: 'final_deal_chkobba',
        phase: GamePhase.playing,
        players: [p1.setCurrentTurn(true), p2],
        currentPlayerIndex: 0,
        tableCards: [card(7, GameConstants.diamonds)],
        deck: finalDeck,
        captureHistory: const [],
        targetScore: 21,
        roundNumber: 1,
        startTime: now,
        lastActionTime: now,
      ).dealNextRound();

      expect(state.deck, isEmpty);
      expect(state.isFinalMove, isFalse);

      // 1. P1 plays 7S capturing 7D -> table swept on early move of final deal => CHKOBBA!
      state = playCardUseCase.execute(
        gameState: state,
        playedCard: card(7, GameConstants.spades),
        selectedCards: [card(7, GameConstants.diamonds)],
      );
      expect(state.players[0].chkobbas, 1);
      expect(state.isFinalMove, isFalse);

      // 2. P2 drops 4H onto empty table
      state = playCardUseCase.execute(
        gameState: state,
        playedCard: card(4, GameConstants.hearts),
        selectedCards: const [],
      );
      expect(state.isFinalMove, isFalse);

      // 3. P1 drops 2H (table now [4H, 2H], sum=6, P1 has 3H left)
      state = playCardUseCase.execute(
        gameState: state,
        playedCard: card(2, GameConstants.hearts),
        selectedCards: const [],
      );
      expect(state.isFinalMove, isFalse);

      // 4. P2 drops 5H (no capture on [4H, 2H]) -> table [4H, 2H, 5H]
      state = playCardUseCase.execute(
        gameState: state,
        playedCard: card(5, GameConstants.hearts),
        selectedCards: const [],
      );
      expect(state.isFinalMove, isFalse);

      // 5. P1 plays 3H -> no match on [4H, 2H, 5H] (WAIT: 2+5=7, 4+2=6; no 3) -> table [4H, 2H, 5H, 3H]
      //Wait: after P1's 3rd card, P2 holds ONLY 6S -> state becomes final move!
      state = playCardUseCase.execute(
        gameState: state,
        playedCard: card(3, GameConstants.hearts),
        selectedCards: const [],
      );

      // Right before final card: P2 has 1 card left -> isFinalMove MUST be true.
      // Let's also verify on a clean 1-card sweep table right before the final move:
      expect(state.isFinalMove, isTrue);

      // Build explicit 1-card remaining final sweep state where table has single 6C.
      final p1Final = p1.copyWith(hand: const [], isCurrentTurn: false);
      final p2Final = p2.copyWith(
        hand: [card(6, GameConstants.spades)],
        isCurrentTurn: true,
        capturedCards: const [],
        chkobbas: 0,
      );
      final oneCardLeftState = GameState(
        gameId: 'last_card_sweep',
        phase: GamePhase.playing,
        players: [p1Final, p2Final],
        currentPlayerIndex: 1,
        tableCards: [card(6, GameConstants.clubs)],
        deck: const [],
        captureHistory: const [],
        lastCapturerPlayerId: 'p1',
        targetScore: 21,
        roundNumber: 1,
        isFinalMove: true,
        startTime: now,
        lastActionTime: now,
      );

      final afterFinal = playCardUseCase.execute(
        gameState: oneCardLeftState,
        playedCard: card(6, GameConstants.spades),
        selectedCards: [card(6, GameConstants.clubs)],
      );

      expect(afterFinal.captureHistory.last.isChkobba, isFalse);
      expect(afterFinal.players[1].chkobbas, 0);
      expect(afterFinal.phase, GamePhase.roundEnd);
    });

    test(
        '4-player final deal sets isFinalMove only when 1 card remains across all hands',
        () {
      final p1 = Player.human(id: 'p1', name: 'P1');
      final p2 = Player.human(id: 'p2', name: 'P2');
      final p3 = Player.human(id: 'p3', name: 'P3');
      final p4 = Player.human(id: 'p4', name: 'P4');

      var state = initGame.execute(players: [p1, p2, p3, p4]);
      expect(state.deck.length, 24);
      expect(state.isFinalMove, isFalse);

      var turns = 0;
      var checkedFinalDealEarly = false;
      var checkedFinalCard = false;

      while (state.phase == GamePhase.playing) {
        final played = state.currentPlayer.hand.first;
        final selected = validateCapture.getBestCapture(
          playedCard: played,
          tableCards: state.tableCards,
        );

        if (state.deck.isEmpty) {
          final remainingInHands = state.players.fold<int>(
            0,
            (sum, p) => sum + p.hand.length,
          );
          if (remainingInHands > 1) {
            checkedFinalDealEarly = true;
            expect(state.isFinalMove, isFalse);
          } else {
            checkedFinalCard = true;
            expect(state.isFinalMove, isTrue);
          }
        }

        state = playCardUseCase.execute(
          gameState: state,
          playedCard: played,
          selectedCards: selected,
        );
        turns++;
        expectConserved40Cards(state);
      }

      expect(turns, 36);
      expect(checkedFinalDealEarly, isTrue);
      expect(checkedFinalCard, isTrue);
    });

    test(
        'startNewRound clears lastCapturerPlayerId, winnerPlayerId, stale isCurrentTurn, and preserves scores',
        () {
      final p1 = Player.human(id: 'p1', name: 'P1').copyWith(
        score: 7,
        chkobbas: 2,
        isCurrentTurn: false,
      );
      final p2 = Player.human(id: 'p2', name: 'P2').copyWith(
        score: 5,
        chkobbas: 1,
        isCurrentTurn: true, // Stale turn left over from round end
      );

      final roundEndedState = GameState(
        gameId: 'g_round_reset',
        phase: GamePhase.roundEnd,
        players: [p1, p2],
        currentPlayerIndex: 1,
        tableCards: const [],
        deck: const [],
        captureHistory: [
          Capture.noCapture(
              playedCard: card(1, GameConstants.hearts), playerId: 'p2'),
        ],
        lastCapturerPlayerId: 'p2',
        winnerPlayerId: null,
        targetScore: 21,
        roundNumber: 1,
        isFinalMove: false,
        startTime: DateTime(2026),
        lastActionTime: DateTime(2026),
      );

      final newRound = roundEndedState.startNewRound().dealInitialCards();

      expect(newRound.roundNumber, 2);
      expect(newRound.phase, GamePhase.playing);
      expect(newRound.lastCapturerPlayerId, isNull);
      expect(newRound.winnerPlayerId, isNull);
      expect(newRound.captureHistory, isEmpty);
      expect(newRound.isFinalMove, isFalse);

      // Starter isolation check & stale turn cleared on non-starting player
      expect(newRound.currentPlayerIndex, 0);
      expect(newRound.players[0].isCurrentTurn, isTrue);
      expect(newRound.players[1].isCurrentTurn, isFalse);

      // Scores preserved, round stats cleared
      expect(newRound.players[0].score, 7);
      expect(newRound.players[1].score, 5);
      expect(newRound.players[0].chkobbas, 0);
      expect(newRound.players[1].chkobbas, 0);
      expect(newRound.players[0].capturedCards, isEmpty);
      expect(newRound.players[1].capturedCards, isEmpty);

      expectConserved40Cards(newRound);
    });

    test(
        'rejected moves throw StateError and leave prior state unchanged; endRound cannot collect twice',
        () {
      final fourH = card(4, GameConstants.hearts);
      final fourC = card(4, GameConstants.clubs);
      final twoD = card(2, GameConstants.diamonds);
      final twoS = card(2, GameConstants.spades);
      final sevenS = card(7, GameConstants.spades);

      final p1 = Player.human(id: 'p1', name: 'P1').copyWith(
        hand: [fourH],
        isCurrentTurn: true,
      );
      final p2 = Player.human(id: 'p2', name: 'P2').copyWith(
        hand: [sevenS],
        isCurrentTurn: false,
      );

      final state = GameState(
        gameId: 'reject_check',
        phase: GamePhase.playing,
        players: [p1, p2],
        currentPlayerIndex: 0,
        tableCards: [fourC, twoD, twoS],
        deck: const [],
        captureHistory: const [],
        targetScore: 21,
        roundNumber: 1,
        startTime: DateTime(2026),
        lastActionTime: DateTime(2026),
      );

      // Illegal drop when single capture exists
      expect(
        () => playCardUseCase.execute(
          gameState: state,
          playedCard: fourH,
          selectedCards: const [],
        ),
        throwsStateError,
      );

      // Illegal sum capture when single match exists
      expect(
        () => playCardUseCase.execute(
          gameState: state,
          playedCard: fourH,
          selectedCards: [twoD, twoS],
        ),
        throwsStateError,
      );

      // Card not in hand
      expect(
        () => playCardUseCase.execute(
          gameState: state,
          playedCard: sevenS,
          selectedCards: const [],
        ),
        throwsStateError,
      );

      // Direct GameState.playCard rejects forged Chkobba flag
      expect(
        () => state.playCard(
          fourH,
          Capture.single(
            playedCard: fourH,
            capturedCard: fourC,
            playerId: 'p1',
            isChkobba: true, // Illegal: 2 cards remain on table!
          ),
        ),
        throwsStateError,
      );

      // Original state remains completely intact
      expect(state.players[0].hand, [fourH]);
      expect(state.tableCards, [fourC, twoD, twoS]);
      expect(state.captureHistory, isEmpty);

      // endRound collects remaining cards once and forbids duplicate endRound
      final ended = state.copyWith(lastCapturerPlayerId: 'p2').endRound();
      expect(ended.phase, GamePhase.roundEnd);
      expect(ended.tableCards, isEmpty);
      expect(ended.players[1].capturedCards.toSet(), {fourC, twoD, twoS});
      expect(() => ended.endRound(), throwsStateError);
    });
  });
}
