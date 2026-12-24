// lib/features/game/domain/usecases/validate_capture_usecase.dart

import '../entities/card.dart';
import '../entities/capture.dart';

class ValidateCaptureUseCase {
  /// Find all legal captures for a given card
  CaptureOptions findPossibleCaptures({
    required Card playedCard,
    required List<Card> tableCards,
    required bool isFinalMove,
  }) {
    final singleMatches = CaptureValidator.findSingleMatches(
      playedCard,
      tableCards,
    );
    final sumCombinations = CaptureValidator.findLegalSumCombinations(
      playedCard,
      tableCards,
    );

    return CaptureOptions(
      playedCard: playedCard,
      singleMatches: singleMatches,
      sumCombinations: sumCombinations,
      canCapture: singleMatches.isNotEmpty || sumCombinations.isNotEmpty,
      isFinalMove: isFinalMove,
    );
  }

  /// Create a validated capture based on player selection
  Capture createCapture({
    required Card playedCard,
    required List<Card> selectedCards,
    required List<Card> tableCards,
    required String playerId,
    required bool isFinalMove,
    List<Card>? playerHand,
  }) {
    final isValid = isValidCapture(
      playedCard: playedCard,
      selectedCards: selectedCards,
      tableCards: tableCards,
      playerHand: playerHand,
    );

    if (!isValid) {
      throw StateError(
          'Invalid capture selection for ${playedCard.getShortName()}');
    }

    if (selectedCards.isEmpty) {
      return Capture.noCapture(
        playedCard: playedCard,
        playerId: playerId,
      );
    }

    final isChkobba = CaptureValidator.isChkobba(
      selectedCards,
      tableCards,
      isFinalMove,
    );

    if (selectedCards.length == 1) {
      return Capture.single(
        playedCard: playedCard,
        capturedCard: selectedCards.first,
        playerId: playerId,
        isChkobba: isChkobba,
      );
    }

    return Capture.sum(
      playedCard: playedCard,
      capturedCards: List<Card>.from(selectedCards),
      playerId: playerId,
      isChkobba: isChkobba,
    );
  }

  /// Validate if a capture is legal according to Chkobba rules
  bool isValidCapture({
    required Card playedCard,
    required List<Card> selectedCards,
    required List<Card> tableCards,
    List<Card>? playerHand,
  }) {
    return CaptureValidator.isValidCaptureSelection(
      playedCard: playedCard,
      selectedCards: selectedCards,
      tableCards: tableCards,
      playerHand: playerHand,
    );
  }

  /// Get best legal capture automatically (for AI or auto-play)
  List<Card> getBestCapture({
    required Card playedCard,
    required List<Card> tableCards,
  }) {
    return CaptureValidator.getBestCapture(
      playedCard: playedCard,
      tableCards: tableCards,
    );
  }
}

class CaptureOptions {
  final Card playedCard;
  final List<Card> singleMatches;
  final List<List<Card>> sumCombinations;
  final bool canCapture;
  final bool isFinalMove;

  const CaptureOptions({
    required this.playedCard,
    required this.singleMatches,
    required this.sumCombinations,
    required this.canCapture,
    required this.isFinalMove,
  });

  bool get hasSingleMatch => singleMatches.isNotEmpty;
  bool get hasSumCombinations => sumCombinations.isNotEmpty;
  int get totalOptions => singleMatches.length + sumCombinations.length;
}
