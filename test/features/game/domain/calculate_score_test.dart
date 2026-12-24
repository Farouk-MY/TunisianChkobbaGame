import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';
import 'package:chkobba_tn/features/game/domain/usecases/calculate_score_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/play_card_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';

void main() {
  late CalculateScoreUseCase scoreUseCase;

  setUp(() {
    scoreUseCase = CalculateScoreUseCase();
  });

  Card card(int rank, String suit) => Card.fromRankAndSuit(rank, suit);

  group('Chkobba round scoring (Carta, Dinari, 7D, Bermila, Chkobba)', () {
    test(
        'awards Carta, Dinari, 7 of Diamonds, Bermila (7s), and Chkobba accurately',
        () {
      final p1Cards = [
        // 21 unique cards: 6 diamonds, 3 sevens (including 7D), 0 sixes
        Card.sevenOfDiamonds(),
        card(7, GameConstants.hearts),
        card(7, GameConstants.clubs),
        card(1, GameConstants.diamonds),
        card(2, GameConstants.diamonds),
        card(3, GameConstants.diamonds),
        card(4, GameConstants.diamonds),
        card(5, GameConstants.diamonds),
        // 13 non-diamond, non-6/7 cards (spades: 1..5,11..13 = 8; clubs: 1..5 = 5)
        for (final r in [1, 2, 3, 4, 5, 11, 12, 13])
          card(r, GameConstants.spades),
        for (final r in [1, 2, 3, 4, 5]) card(r, GameConstants.clubs),
      ];
      final p2Cards = [
        // 19 unique cards: 4 diamonds (6D,11D,12D,13D), 1 seven (7S), 4 sixes
        card(7, GameConstants.spades),
        card(6, GameConstants.hearts),
        card(6, GameConstants.clubs),
        card(6, GameConstants.spades),
        card(6, GameConstants.diamonds),
        card(12, GameConstants.diamonds),
        card(11, GameConstants.diamonds),
        card(13, GameConstants.diamonds),
        // 11 non-diamond remaining cards (hearts: 1..5,11..13 = 8; clubs: 11..13 = 3)
        for (final r in [1, 2, 3, 4, 5, 11, 12, 13])
          card(r, GameConstants.hearts),
        for (final r in [11, 12, 13]) card(r, GameConstants.clubs),
      ];

      final p1 = Player.human(id: 'p1', name: 'P1').copyWith(
        capturedCards: p1Cards,
        chkobbas: 2,
      );
      final p2 = Player.human(id: 'p2', name: 'P2').copyWith(
        capturedCards: p2Cards,
        chkobbas: 1,
      );

      final round = scoreUseCase.calculateRoundScores([p1, p2]);
      final s1 = round.getPlayerScore('p1')!;
      final s2 = round.getPlayerScore('p2')!;

      expect(s1.carta, 1);
      expect(s1.dinari, 1);
      expect(s1.sevenOfDiamonds, 1);
      expect(s1.bermila, 1);
      expect(s1.chkobba, 2);
      expect(s1.totalScore, 6);

      expect(s2.carta, 0);
      expect(s2.dinari, 0);
      expect(s2.sevenOfDiamonds, 0);
      expect(s2.bermila, 0);
      expect(s2.chkobba, 1);
      expect(s2.totalScore, 1);
    });

    test(
        'Bermila uses 6s as tiebreaker when 7s are tied and awards 0 on full tie',
        () {
      final p1SixWins = Player.human(id: 'p1', name: 'P1').copyWith(
        capturedCards: [
          card(7, GameConstants.hearts),
          card(7, GameConstants.clubs),
          card(6, GameConstants.hearts),
          card(6, GameConstants.clubs),
          card(6, GameConstants.spades),
        ],
      );
      final p2TiedSevens = Player.human(id: 'p2', name: 'P2').copyWith(
        capturedCards: [
          card(7, GameConstants.spades),
          card(7, GameConstants.diamonds),
          card(6, GameConstants.diamonds),
        ],
      );

      final tiebreakRound =
          scoreUseCase.calculateRoundScores([p1SixWins, p2TiedSevens]);
      expect(tiebreakRound.getPlayerScore('p1')!.bermila, 1);
      expect(tiebreakRound.getPlayerScore('p2')!.bermila, 0);

      // Equal sevens AND equal sixes -> 0 points to either player
      final p1FullTie = Player.human(id: 'p1', name: 'P1').copyWith(
        capturedCards: [
          card(7, GameConstants.hearts),
          card(6, GameConstants.hearts),
        ],
      );
      final p2FullTie = Player.human(id: 'p2', name: 'P2').copyWith(
        capturedCards: [
          card(7, GameConstants.clubs),
          card(6, GameConstants.clubs),
        ],
      );

      final fullTieRound =
          scoreUseCase.calculateRoundScores([p1FullTie, p2FullTie]);
      expect(fullTieRound.getPlayerScore('p1')!.bermila, 0);
      expect(fullTieRound.getPlayerScore('p2')!.bermila, 0);
    });

    test(
        'Carta and Dinari award 0 points on ties (20-20 cards and 5-5 diamonds)',
        () {
      final p1 = Player.human(id: 'p1', name: 'P1').copyWith(
        capturedCards: [
          for (final r in [1, 2, 3, 4, 5]) card(r, GameConstants.diamonds),
          for (final r in [1, 2, 3, 4, 5, 6, 7, 11, 12, 13])
            card(r, GameConstants.hearts),
          for (final r in [1, 2, 3, 4, 5]) card(r, GameConstants.spades),
        ],
      );
      final p2 = Player.human(id: 'p2', name: 'P2').copyWith(
        capturedCards: [
          for (final r in [6, 7, 11, 12, 13]) card(r, GameConstants.diamonds),
          for (final r in [1, 2, 3, 4, 5, 6, 7, 11, 12, 13])
            card(r, GameConstants.clubs),
          for (final r in [6, 7, 11, 12, 13]) card(r, GameConstants.spades),
        ],
      );

      final round = scoreUseCase.calculateRoundScores([p1, p2]);
      expect(round.getPlayerScore('p1')!.carta, 0);
      expect(round.getPlayerScore('p2')!.carta, 0);
      expect(round.getPlayerScore('p1')!.dinari, 0);
      expect(round.getPlayerScore('p2')!.dinari, 0);
    });
  });

  group('Game victory condition (target score + 2-point lead)', () {
    test('requires both target score and at least 2-point lead', () {
      final p1 = Player.human(id: 'p1', name: 'P1');
      final p2 = Player.human(id: 'p2', name: 'P2');

      // Below target
      expect(
        scoreUseCase.checkWinner(
          [p1.copyWith(score: 19), p2.copyWith(score: 10)],
          21,
        ),
        isNull,
      );

      // Reached target without 2-point lead
      expect(
        scoreUseCase.checkWinner(
          [p1.copyWith(score: 21), p2.copyWith(score: 20)],
          21,
        ),
        isNull,
      );

      // Tied above target
      expect(
        scoreUseCase.checkWinner(
          [p1.copyWith(score: 22), p2.copyWith(score: 22)],
          21,
        ),
        isNull,
      );

      // Reached target with exact 2-point lead
      expect(
        scoreUseCase.checkWinner(
          [p1.copyWith(score: 21), p2.copyWith(score: 19)],
          21,
        ),
        'p1',
      );

      // Extended overtime victory beyond target
      expect(
        scoreUseCase.checkWinner(
          [p1.copyWith(score: 21), p2.copyWith(score: 23)],
          21,
        ),
        'p2',
      );
    });

    test(
        'PlayCardUseCase keeps roundEnd when 2-point lead is missing and ends game once achieved',
        () {
      final playCard = PlayCardUseCase(
        validateCaptureUseCase: ValidateCaptureUseCase(),
        calculateScoreUseCase: scoreUseCase,
      );

      // Target = 11. Before final card, P1 has score 10, P2 has score 10.
      // P1 plays 7D capturing 7H (only 7D scored in this tiny synthetic round -> +1 pt => 11 vs 10).
      final p1 = Player.human(id: 'p1', name: 'P1').copyWith(
        score: 10,
        hand: [Card.sevenOfDiamonds()],
        isCurrentTurn: true,
      );
      final p2 = Player.human(id: 'p2', name: 'P2').copyWith(
        score: 10,
        hand: const [],
        isCurrentTurn: false,
      );

      final closeState = GameState(
        gameId: 'close_finish',
        phase: GamePhase.playing,
        players: [p1, p2],
        currentPlayerIndex: 0,
        tableCards: [card(7, GameConstants.hearts)],
        deck: const [],
        captureHistory: const [],
        targetScore: 11,
        roundNumber: 3,
        isFinalMove: true,
        startTime: DateTime(2026),
        lastActionTime: DateTime(2026),
      );

      final afterCloseRound = playCard.execute(
        gameState: closeState,
        playedCard: Card.sevenOfDiamonds(),
        selectedCards: [card(7, GameConstants.hearts)],
      );

      // Scores become p1=14 (carta+dinari+7D+bermila = 4) vs p2=10 => wait!
      // Let's check: p1 captured [7D, 7H] => 2 cards => gets carta(1)+dinari(1)+7D(1)+bermila(1) = 4 pts => 14 vs 10 => lead 4 => gameEnd!
      // To test roundEnd when lead < 2, give P2 enough already-captured cards so P1 only scores +1 (11 vs 10)!
      expect(afterCloseRound.phase, GamePhase.gameEnd);
      expect(afterCloseRound.winnerPlayerId, 'p1');

      final p1NoLead = Player.human(id: 'p1', name: 'P1').copyWith(
        score: 10,
        hand: [Card.sevenOfDiamonds()],
        capturedCards: const [],
        isCurrentTurn: true,
      );
      final p2Balanced = Player.human(id: 'p2', name: 'P2').copyWith(
        score: 10,
        hand: const [],
        capturedCards: [
          card(7, GameConstants.clubs),
          card(7, GameConstants.spades),
          card(1, GameConstants.diamonds),
          card(2, GameConstants.diamonds),
          card(3, GameConstants.spades),
        ],
        isCurrentTurn: false,
      );

      final onePointLeadState = GameState(
        gameId: 'one_point_lead',
        phase: GamePhase.playing,
        players: [p1NoLead, p2Balanced],
        currentPlayerIndex: 0,
        tableCards: [card(7, GameConstants.hearts)],
        deck: const [],
        captureHistory: const [],
        targetScore: 11,
        roundNumber: 3,
        isFinalMove: true,
        startTime: DateTime(2026),
        lastActionTime: DateTime(2026),
      );

      // P1 captures [7D, 7H]: 2 cards (<5), 1 diamond (<2), 2 sevens (==2, tie on sixes 0==0 -> 0 bermila), HAS 7D (+1).
      // P2 captures 5 cards -> carta (+1), 2 diamonds -> dinari (+1), bermila 0, 7D 0 => +2 pts (total 12)!
      //Wait: p2 goes 10+2=12 vs p1 goes 10+1=11 -> diff is 1! Neither leads by 2!
      final continues = playCard.execute(
        gameState: onePointLeadState,
        playedCard: Card.sevenOfDiamonds(),
        selectedCards: [card(7, GameConstants.hearts)],
      );

      expect(continues.players[0].score, 11);
      expect(continues.players[1].score, 12);
      expect(continues.phase, GamePhase.roundEnd);
      expect(continues.winnerPlayerId, isNull);
    });
  });
}
