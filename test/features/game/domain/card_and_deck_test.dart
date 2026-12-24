import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';

void main() {
  group('Card and Deck domain rules', () {
    test('full deck has 40 unique valid Chkobba cards', () {
      final deck = Deck.createFullDeck();

      expect(deck.length, GameConstants.totalCards);
      expect(deck.map((c) => c.id).toSet().length, GameConstants.totalCards);

      for (final suit in GameConstants.allSuits) {
        final suitCards = deck.where((c) => c.suit == suit).toList();
        expect(suitCards.length, 10);
        expect(
          suitCards.map((c) => c.rank).toSet(),
          GameConstants.allRanks.toSet(),
        );
      }

      // Traditional Tunisian Chkobba excludes ranks 8, 9, and 10.
      expect(deck.where((c) => c.rank == 8 || c.rank == 9 || c.rank == 10),
          isEmpty);
    });

    test('card values follow Chkobba mapping (Ace=1, 2-7=face, Q=8, J=9, K=10)',
        () {
      final expectedValues = <int, int>{
        1: GameConstants.aceValue,
        2: 2,
        3: 3,
        4: 4,
        5: 5,
        6: 6,
        7: 7,
        11: GameConstants.jackValue,
        12: GameConstants.queenValue,
        13: GameConstants.kingValue,
      };

      for (final entry in expectedValues.entries) {
        final card = Card.fromRankAndSuit(entry.key, GameConstants.hearts);
        expect(card.value, entry.value);
      }

      expect(GameConstants.aceValue, 1);
      expect(GameConstants.queenValue, 8);
      expect(GameConstants.jackValue, 9);
      expect(GameConstants.kingValue, 10);
    });

    test(
        'special scoring flags identify 7 of Diamonds, sevens, sixes, and diamonds',
        () {
      final sevenDiamonds = Card.sevenOfDiamonds();
      final sevenHearts = Card.fromRankAndSuit(7, GameConstants.hearts);
      final sixClubs = Card.fromRankAndSuit(6, GameConstants.clubs);
      final kingDiamonds = Card.fromRankAndSuit(
        13,
        GameConstants.diamonds,
      );

      expect(sevenDiamonds.isSevenOfDiamonds, isTrue);
      expect(sevenDiamonds.isSeven, isTrue);
      expect(sevenDiamonds.isDiamond, isTrue);
      expect(sevenDiamonds.isSix, isFalse);

      expect(sevenHearts.isSevenOfDiamonds, isFalse);
      expect(sevenHearts.isSeven, isTrue);
      expect(sevenHearts.isDiamond, isFalse);

      expect(sixClubs.isSix, isTrue);
      expect(sixClubs.isNumberCard, isTrue);
      expect(sixClubs.isFaceCard, isFalse);

      expect(kingDiamonds.isDiamond, isTrue);
      expect(kingDiamonds.isFaceCard, isTrue);
      expect(kingDiamonds.isNumberCard, isFalse);
    });

    test('shuffle preserves all 40 unique cards without loss or duplication',
        () {
      final original = Deck.createFullDeck();
      final shuffled = Deck.shuffle(original);

      expect(shuffled.length, GameConstants.totalCards);
      expect(
          shuffled.map((c) => c.id).toSet(), original.map((c) => c.id).toSet());
    });

    test('fromRankAndSuit rejects invalid ranks and suits', () {
      for (final invalidRank in [0, 8, 9, 10, 14, -1]) {
        expect(
          () => Card.fromRankAndSuit(invalidRank, GameConstants.spades),
          throwsArgumentError,
        );
      }

      expect(
        () => Card.fromRankAndSuit(5, 'joker'),
        throwsArgumentError,
      );
    });

    test('toMap and fromMap roundtrip preserves card identity and properties',
        () {
      final card = Card.fromRankAndSuit(12, GameConstants.clubs);
      final restored = Card.fromMap(card.toMap());

      expect(restored, equals(card));
      expect(restored.rank, card.rank);
      expect(restored.suit, card.suit);
      expect(restored.id, card.id);
      expect(restored.value, card.value);
    });

    test(
        'target score policy restricts targets to [11, 21, 31] with default 21',
        () {
      expect(GameConstants.availableTargetScores, [11, 21, 31]);
      expect(GameConstants.defaultTargetScore, 21);

      expect(GameConstants.isValidTargetScore(11), isTrue);
      expect(GameConstants.isValidTargetScore(21), isTrue);
      expect(GameConstants.isValidTargetScore(31), isTrue);

      for (final invalid in [0, 10, 15, 16, 20, 41]) {
        expect(GameConstants.isValidTargetScore(invalid), isFalse);
      }
    });
  });
}
