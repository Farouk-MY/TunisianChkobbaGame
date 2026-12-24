import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';
import 'package:chkobba_tn/features/game/domain/entities/team.dart';
import 'package:chkobba_tn/features/game/domain/usecases/calculate_score_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/initialize_game_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/play_card_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';

Card _c(int rank, String suit) => Card.fromRankAndSuit(rank, suit);

void main() {
  group('2v2 Team Mode Lifecycle, Scoring & Hidden-Card Masking', () {
    test(
        'InitializeGameUseCase.createTeamGameVsAI deals 4x3 hands + 4 table + 24 deck',
        () {
      final init = InitializeGameUseCase();
      final state = init.createTeamGameVsAI(
        playerName: 'Amine',
        partnerName: 'Sami',
        targetScore: 21,
      );

      expect(state.isTeamMode, isTrue);
      expect(state.players.length, 4);
      expect(state.teams.length, 2);
      expect(state.tableCards.length, 4);
      expect(state.deck.length, 24);
      for (final p in state.players) {
        expect(p.hand.length, 3);
      }
      // Team 0 holds seats 0 & 2; Team 1 holds seats 1 & 3.
      expect(state.teams[0].hasPlayer(state.players[0].id), isTrue);
      expect(state.teams[0].hasPlayer(state.players[2].id), isTrue);
      expect(state.teams[1].hasPlayer(state.players[1].id), isTrue);
      expect(state.teams[1].hasPlayer(state.players[3].id), isTrue);
    });

    test(
        'CalculateScoreUseCase pools partners captures and resolves Bermila tiebreak & Chkobbas',
        () {
      final p0 = Player.human(id: 'p0', name: 'A1').copyWith(
        capturedCards: [
          for (var i = 1; i <= 7; i++) _c(i, 'hearts'),
          _c(11, 'hearts'),
          _c(12, 'hearts'),
          _c(13, 'hearts'),
          _c(1, 'spades'),
        ], // 11 cards, one 7, one 6
        chkobbas: 1,
      );
      final p2 = Player.ai(id: 'p2', name: 'A2').copyWith(
        capturedCards: [
          for (var i = 1; i <= 7; i++) _c(i, 'diamonds'),
          _c(11, 'diamonds'),
          _c(12, 'diamonds'),
          _c(13, 'diamonds'),
        ], // 10 cards, 10♦, 7♦, one 7, one 6 -> Team A total: 21 cards, 10♦, 7♦, 2×7, 2×6, 1 chkobba
        chkobbas: 0,
      );
      final p1 = Player.ai(id: 'p1', name: 'B1').copyWith(
        capturedCards: [
          for (var i = 2; i <= 7; i++) _c(i, 'spades'),
          _c(11, 'spades'),
          _c(12, 'spades'),
          _c(13, 'spades'),
          _c(1, 'clubs'),
        ], // 10 cards, one 7, one 6
        chkobbas: 2,
      );
      final p3 = Player.ai(id: 'p3', name: 'B2').copyWith(
        capturedCards: [
          for (var i = 2; i <= 7; i++) _c(i, 'clubs'),
          _c(11, 'clubs'),
          _c(12, 'clubs'),
          _c(13, 'clubs'),
        ], // 9 cards, one 7, one 6 -> Team B total: 19 cards, 0♦, 2×7, 2×6, 2 chkobbas
        chkobbas: 0,
      );

      final t0 = Team(id: 'team_0', name: 'T0', players: [p0, p2])
          .syncFromPlayers([p0, p1, p2, p3]);
      final t1 = Team(id: 'team_1', name: 'T1', players: [p1, p3])
          .syncFromPlayers([p0, p1, p2, p3]);

      final calc = CalculateScoreUseCase();
      final roundScores =
          calc.calculateTeamRoundScores([p0, p1, p2, p3], [t0, t1]);

      final s0 = roundScores.getPlayerScore('team_0')!;
      final s1 = roundScores.getPlayerScore('team_1')!;

      // Team 0 wins Carta (21 > 19), Dinari (10 > 0), El Haya (7♦), tied Bermila (2×7 & 2×6 -> 0), + 1 Chkobba = 4
      expect(s0.carta, 1);
      expect(s0.dinari, 1);
      expect(s0.sevenOfDiamonds, 1);
      expect(s0.bermila, 0);
      expect(s0.chkobba, 1);
      expect(s0.totalScore, 4);

      // Team 1 wins 2 Chkobbas only
      expect(s1.totalScore, 2);
    });

    test(
        '2v2 PlayCardUseCase assigns last-capturer remainder and requires 2-point lead at target',
        () {
      final now = DateTime(2026, 12, 14, 12, 0);
      final p0 = Player.human(id: 'p0', name: 'P0').copyWith(
        hand: [_c(5, 'hearts')],
        isCurrentTurn: true,
      );
      final p1 = Player.ai(id: 'p1', name: 'P1');
      final p2 = Player.ai(id: 'p2', name: 'P2');
      final p3 = Player.ai(id: 'p3', name: 'P3');

      final t0Close =
          Team(id: 'team_0', name: 'T0', score: 10, players: [p0, p2]);
      final t1Close =
          Team(id: 'team_1', name: 'T1', score: 11, players: [p1, p3]);

      final state = GameState(
        gameId: 'team_end_test',
        players: [p0, p1, p2, p3],
        teams: [t0Close, t1Close],
        currentPlayerIndex: 0,
        tableCards: [_c(5, 'clubs'), _c(2, 'spades')],
        deck: const [],
        captureHistory: const [],
        targetScore: 11,
        phase: GamePhase.playing,
        startTime: now,
        lastActionTime: now,
      );

      final validate = ValidateCaptureUseCase();
      final play = PlayCardUseCase(
        validateCaptureUseCase: validate,
        calculateScoreUseCase: CalculateScoreUseCase(),
      );

      // Single final move: Team 0 captures 5♣ (remaining 2♠ goes to last capturer p0)
      final updated = play.execute(
        gameState: state,
        playedCard: _c(5, 'hearts'),
        selectedCards: [_c(5, 'clubs')],
      );
      expect(updated.isRoundOver, isTrue);
      expect(updated.winnerTeamId, isNull);

      final calc = CalculateScoreUseCase();
      expect(
        calc.checkTeamWinner(
            [t0Close.copyWith(score: 12), t1Close.copyWith(score: 11)], 11),
        isNull,
      );
      expect(
        calc.checkTeamWinner(
            [t0Close.copyWith(score: 13), t1Close.copyWith(score: 11)], 11),
        'team_0',
      );
    });

    test(
        'GameState.toMap(forPlayer: ...) masks opponent hands AND unrevealed deck cards',
        () {
      final state = InitializeGameUseCase().createTeamGameVsAI(
        playerName: 'Host',
        partnerName: 'Partner',
      );
      final viewerId = state.players[0].id;
      final projected = state.toMap(forPlayer: viewerId);

      // Deck length preserved, actual card identities replaced with hidden placeholders
      final projectedDeck = projected['deck'] as List<dynamic>;
      expect(projectedDeck.length, state.deck.length);
      for (final raw in projectedDeck) {
        final m = raw as Map<String, dynamic>;
        expect(m['rank'], 0);
        expect(m['suit'], 'hidden');
        expect(m['id'], 'hidden');
      }

      // Only viewer's own hand is revealed
      final projectedPlayers = projected['players'] as List<dynamic>;
      final p0Hand = (projectedPlayers[0] as Map<String, dynamic>)['hand']
          as List<dynamic>;
      expect((p0Hand.first as Map<String, dynamic>)['suit'], isNot('hidden'));
      for (var i = 1; i < projectedPlayers.length; i++) {
        final otherHand = (projectedPlayers[i] as Map<String, dynamic>)['hand']
            as List<dynamic>;
        expect(otherHand.length, 3);
        for (final raw in otherHand) {
          expect((raw as Map<String, dynamic>)['suit'], 'hidden');
        }
      }
    });
  });
}
