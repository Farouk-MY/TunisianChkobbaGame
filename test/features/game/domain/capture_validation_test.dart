import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/features/game/domain/entities/capture.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';

void main() {
  late ValidateCaptureUseCase validateCapture;

  setUp(() {
    validateCapture = ValidateCaptureUseCase();
  });

  Card card(int rank, String suit) => Card.fromRankAndSuit(rank, suit);

  group('Capture validation rules (CHK-004 single source of truth)', () {
    test('single card match is detected, validated, and created', () {
      final played = card(12, GameConstants.hearts); // Queen = 8
      final tableMatch = card(12, GameConstants.clubs); // Queen = 8
      final tableOther = card(3, GameConstants.spades);
      final table = [tableOther, tableMatch];

      final options = validateCapture.findPossibleCaptures(
        playedCard: played,
        tableCards: table,
        isFinalMove: false,
      );

      expect(options.canCapture, isTrue);
      expect(options.singleMatches, [tableMatch]);
      expect(options.sumCombinations, isEmpty);

      expect(
        validateCapture.isValidCapture(
          playedCard: played,
          selectedCards: [tableMatch],
          tableCards: table,
        ),
        isTrue,
      );

      final capture = validateCapture.createCapture(
        playedCard: played,
        selectedCards: [tableMatch],
        tableCards: table,
        playerId: 'p1',
        isFinalMove: false,
      );

      expect(capture.type, CaptureType.single);
      expect(capture.capturedCards, [tableMatch]);
      expect(capture.isChkobba, isFalse);
      expect(capture.isValid(), isTrue);
    });

    test('sum combination is allowed when no single match exists', () {
      final played = card(13, GameConstants.diamonds); // King = 10
      final four = card(4, GameConstants.hearts);
      final six = card(6, GameConstants.clubs);
      final two = card(2, GameConstants.spades);
      final table = [four, six, two];

      final options = validateCapture.findPossibleCaptures(
        playedCard: played,
        tableCards: table,
        isFinalMove: false,
      );

      expect(options.canCapture, isTrue);
      expect(options.singleMatches, isEmpty);
      expect(options.sumCombinations.length, 1);
      expect(options.sumCombinations.first.toSet(), {four, six});

      expect(
        validateCapture.isValidCapture(
          playedCard: played,
          selectedCards: [four, six],
          tableCards: table,
        ),
        isTrue,
      );

      final capture = validateCapture.createCapture(
        playedCard: played,
        selectedCards: [four, six],
        tableCards: table,
        playerId: 'p1',
        isFinalMove: false,
      );

      expect(capture.type, CaptureType.sum);
      expect(capture.isValid(), isTrue);
    });

    test(
        'single-match priority rejects sum combinations and hides them from options',
        () {
      final played = card(7, GameConstants.hearts);
      final singleSeven = card(7, GameConstants.clubs);
      final four = card(4, GameConstants.diamonds);
      final three = card(3, GameConstants.spades);
      final table = [singleSeven, four, three];

      final options = validateCapture.findPossibleCaptures(
        playedCard: played,
        tableCards: table,
        isFinalMove: false,
      );

      expect(options.canCapture, isTrue);
      expect(options.singleMatches, [singleSeven]);
      expect(options.sumCombinations, isEmpty);

      expect(
        validateCapture.isValidCapture(
          playedCard: played,
          selectedCards: [four, three],
          tableCards: table,
        ),
        isFalse,
      );

      expect(
        validateCapture.isValidCapture(
          playedCard: played,
          selectedCards: [singleSeven],
          tableCards: table,
        ),
        isTrue,
      );

      expect(
        () => validateCapture.createCapture(
          playedCard: played,
          selectedCards: [four, three],
          tableCards: table,
          playerId: 'p1',
          isFinalMove: false,
        ),
        throwsStateError,
      );

      expect(
        validateCapture.getBestCapture(playedCard: played, tableCards: table),
        [singleSeven],
      );
    });

    test('mandatory capture rejects empty drop when any legal capture exists',
        () {
      final playedWithSingle = card(5, GameConstants.hearts);
      final tableWithSingle = [
        card(5, GameConstants.clubs),
        card(2, GameConstants.spades)
      ];

      expect(
        validateCapture.isValidCapture(
          playedCard: playedWithSingle,
          selectedCards: const [],
          tableCards: tableWithSingle,
        ),
        isFalse,
      );

      expect(
        () => validateCapture.createCapture(
          playedCard: playedWithSingle,
          selectedCards: const [],
          tableCards: tableWithSingle,
          playerId: 'p1',
          isFinalMove: false,
        ),
        throwsStateError,
      );

      final playedWithSum = card(6, GameConstants.hearts);
      final tableWithSum = [
        card(4, GameConstants.clubs),
        card(2, GameConstants.spades)
      ];

      expect(
        validateCapture.isValidCapture(
          playedCard: playedWithSum,
          selectedCards: const [],
          tableCards: tableWithSum,
        ),
        isFalse,
      );
    });

    test('no-capture drop is valid only when no legal capture exists', () {
      final played = card(5, GameConstants.hearts);
      final table = [
        card(2, GameConstants.clubs),
        card(2, GameConstants.diamonds)
      ];

      final options = validateCapture.findPossibleCaptures(
        playedCard: played,
        tableCards: table,
        isFinalMove: false,
      );

      expect(options.canCapture, isFalse);
      expect(options.singleMatches, isEmpty);
      expect(options.sumCombinations, isEmpty);

      expect(
        validateCapture.isValidCapture(
          playedCard: played,
          selectedCards: const [],
          tableCards: table,
        ),
        isTrue,
      );

      final drop = validateCapture.createCapture(
        playedCard: played,
        selectedCards: const [],
        tableCards: table,
        playerId: 'p1',
        isFinalMove: false,
      );

      expect(drop.type, CaptureType.none);
      expect(drop.capturedCards, isEmpty);
      expect(drop.isChkobba, isFalse);
      expect(drop.isValid(), isTrue);
    });

    test(
        'rejects duplicate selected cards, off-table cards, and non-hand played cards',
        () {
      final twoHearts = card(2, GameConstants.hearts);
      final threeClubs = card(3, GameConstants.clubs);
      final fourSpades = card(4, GameConstants.spades);
      final offTableTwo = card(2, GameConstants.diamonds);
      final table = [twoHearts, threeClubs];

      // Duplicate card selection attempting 2 + 2 == 4
      expect(
        validateCapture.isValidCapture(
          playedCard: fourSpades,
          selectedCards: [twoHearts, twoHearts],
          tableCards: table,
        ),
        isFalse,
      );

      // Card not on table
      expect(
        validateCapture.isValidCapture(
          playedCard: fourSpades,
          selectedCards: [twoHearts, offTableTwo],
          tableCards: table,
        ),
        isFalse,
      );

      // Played card not in active player hand
      final hand = [card(1, GameConstants.clubs)];
      final played = card(2, GameConstants.spades);
      expect(
        validateCapture.isValidCapture(
          playedCard: played,
          selectedCards: [twoHearts],
          tableCards: table,
          playerHand: hand,
        ),
        isFalse,
      );
    });

    test('Capture entity isValid rejects malformed sum and drop captures', () {
      final played = card(5, GameConstants.hearts);
      final five = card(5, GameConstants.clubs);

      final singleItemSum = Capture.sum(
        playedCard: played,
        capturedCards: [five],
        playerId: 'p1',
        isChkobba: false,
      );
      expect(singleItemSum.isValid(), isFalse);

      final dupFour = Capture.sum(
        playedCard: card(4, GameConstants.hearts),
        capturedCards: [
          card(2, GameConstants.clubs),
          card(2, GameConstants.clubs)
        ],
        playerId: 'p1',
        isChkobba: false,
      );
      expect(dupFour.isValid(), isFalse);

      final chkobbaDrop = Capture(
        playedCard: played,
        capturedCards: const [],
        type: CaptureType.none,
        isChkobba: true,
        playerId: 'p1',
        timestamp: DateTime(2026),
      );
      expect(chkobbaDrop.isValid(), isFalse);
    });

    test('findPossibleCaptures options strictly agree with isValidCapture', () {
      final played = card(11, GameConstants.spades); // Jack = 9
      final table = [
        card(4, GameConstants.hearts),
        card(5, GameConstants.clubs),
        card(3, GameConstants.diamonds),
        card(6, GameConstants.spades),
        card(1, GameConstants.hearts),
        card(12, GameConstants.diamonds), // Queen (rank 12, value 8)
      ];

      final options = validateCapture.findPossibleCaptures(
        playedCard: played,
        tableCards: table,
        isFinalMove: false,
      );

      expect(options.singleMatches, isEmpty);
      expect(options.sumCombinations.length, greaterThanOrEqualTo(3));

      for (final match in options.singleMatches) {
        expect(
          validateCapture.isValidCapture(
            playedCard: played,
            selectedCards: [match],
            tableCards: table,
          ),
          isTrue,
        );
      }

      for (final combo in options.sumCombinations) {
        expect(combo.length, greaterThanOrEqualTo(2));
        expect(
          validateCapture.isValidCapture(
            playedCard: played,
            selectedCards: combo,
            tableCards: table,
          ),
          isTrue,
        );
      }

      if (options.canCapture) {
        expect(
          validateCapture.isValidCapture(
            playedCard: played,
            selectedCards: const [],
            tableCards: table,
          ),
          isFalse,
        );
      }
    });

    test(
        'Chkobba awarded on non-final full table sweep and suppressed on final move or partial capture',
        () {
      final played = card(7, GameConstants.spades);
      final t1 = card(4, GameConstants.hearts);
      final t2 = card(3, GameConstants.clubs);
      final extra = card(2, GameConstants.diamonds);

      final sweep = validateCapture.createCapture(
        playedCard: played,
        selectedCards: [t1, t2],
        tableCards: [t1, t2],
        playerId: 'p1',
        isFinalMove: false,
      );
      expect(sweep.isChkobba, isTrue);

      final finalSweep = validateCapture.createCapture(
        playedCard: played,
        selectedCards: [t1, t2],
        tableCards: [t1, t2],
        playerId: 'p1',
        isFinalMove: true,
      );
      expect(finalSweep.isChkobba, isFalse);

      final partial = validateCapture.createCapture(
        playedCard: played,
        selectedCards: [t1, t2],
        tableCards: [t1, t2, extra],
        playerId: 'p1',
        isFinalMove: false,
      );
      expect(partial.isChkobba, isFalse);

      expect(CaptureValidator.isChkobba(const [], const [], false), isFalse);
      expect(CaptureValidator.isChkobba([t1, t1], [t1, t2], false), isFalse);
    });
  });
}
