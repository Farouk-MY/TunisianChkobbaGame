import '../../../core/constants/game_constants.dart';
import '../../game/domain/entities/capture.dart';
import '../../game/domain/entities/card.dart';
import '../../game/domain/entities/game_state.dart';
import '../../game/domain/usecases/validate_capture_usecase.dart';

/// Immutable representation of a strictly legal candidate AI decision.
class AiCandidateMove {
  final Card playedCard;
  final List<Card> capturedCards;
  final bool isChkobba;

  const AiCandidateMove({
    required this.playedCard,
    required this.capturedCards,
    required this.isChkobba,
  });

  bool get isCapture => capturedCards.isNotEmpty;
  bool get isSingleCapture => capturedCards.length == 1;
  bool get isSumCapture => capturedCards.length >= 2;
}

/// Generates and verifies legal candidate moves using the domain rules engine.
class AiLegalMoveGenerator {
  final ValidateCaptureUseCase validateCaptureUseCase;

  AiLegalMoveGenerator({ValidateCaptureUseCase? validateCaptureUseCase})
      : validateCaptureUseCase =
            validateCaptureUseCase ?? ValidateCaptureUseCase();

  /// Enumerate all strictly legal moves for [hand] against [tableCards].
  ///
  /// Delegates entirely to [ValidateCaptureUseCase] and [CaptureValidator]
  /// so mandatory capture, [GameConstants.singleMatchPriority], and
  /// [isFinalMove] Chkobba rules are enforced identically to human turns.
  List<AiCandidateMove> generate({
    required List<Card> hand,
    required List<Card> tableCards,
    required bool isFinalMove,
  }) {
    if (hand.isEmpty) return const [];

    final moves = <AiCandidateMove>[];
    final seenKeys = <String>{};

    for (final played in hand) {
      final options = validateCaptureUseCase.findPossibleCaptures(
        playedCard: played,
        tableCards: tableCards,
        isFinalMove: isFinalMove,
      );

      if (options.canCapture) {
        for (final single in options.singleMatches) {
          final captured = [single];
          final key = _moveKey(played, captured);
          if (seenKeys.add(key)) {
            moves.add(
              AiCandidateMove(
                playedCard: played,
                capturedCards: captured,
                isChkobba: CaptureValidator.isChkobba(
                  captured,
                  tableCards,
                  isFinalMove,
                ),
              ),
            );
          }
        }

        // Note: findPossibleCaptures already excludes sumCombinations when
        // GameConstants.singleMatchPriority && options.hasSingleMatch.
        for (final combo in options.sumCombinations) {
          final key = _moveKey(played, combo);
          if (seenKeys.add(key)) {
            final copy = List<Card>.unmodifiable(combo);
            moves.add(
              AiCandidateMove(
                playedCard: played,
                capturedCards: copy,
                isChkobba: CaptureValidator.isChkobba(
                  copy,
                  tableCards,
                  isFinalMove,
                ),
              ),
            );
          }
        }
      } else {
        final key = _moveKey(played, const []);
        if (seenKeys.add(key)) {
          moves.add(
            AiCandidateMove(
              playedCard: played,
              capturedCards: const [],
              isChkobba: false,
            ),
          );
        }
      }
    }

    return moves;
  }

  /// Enumerate legal moves directly from [GameState] for the current player.
  List<AiCandidateMove> generateForState(GameState state) {
    if (!state.isPlaying) {
      throw StateError('Cannot generate AI moves in phase ${state.phase}');
    }
    return generate(
      hand: state.currentPlayer.hand,
      tableCards: state.tableCards,
      isFinalMove: state.isFinalMoveForCurrentPlay,
    );
  }

  /// Re-validate a selected move against authoritative domain rules.
  bool validateSelection({
    required GameState state,
    required Card playedCard,
    required List<Card> capturedCards,
  }) {
    if (!state.isPlaying) return false;
    return validateCaptureUseCase.isValidCapture(
      playedCard: playedCard,
      selectedCards: capturedCards,
      tableCards: state.tableCards,
      playerHand: state.currentPlayer.hand,
    );
  }

  /// Build canonical unseen-card pool strictly from observable sets:
  /// `All40 \ (myHand U tableCards U allCapturedPiles)`.
  ///
  /// Never accesses [GameState.deck] or other players' hidden hands.
  static List<Card> observableUnseenCards({
    required List<Card> myHand,
    required List<Card> tableCards,
    required Iterable<Card> allCapturedCards,
  }) {
    final seenIds = <String>{
      for (final c in myHand) c.id,
      for (final c in tableCards) c.id,
      for (final c in allCapturedCards) c.id,
    };

    final unseen = <Card>[];
    for (final suit in GameConstants.allSuits) {
      for (final rank in GameConstants.allRanks) {
        final c = Card.fromRankAndSuit(rank, suit);
        if (!seenIds.contains(c.id)) {
          unseen.add(c);
        }
      }
    }
    return unseen;
  }

  static String _moveKey(Card played, List<Card> captured) {
    if (captured.isEmpty) return '${played.id}|drop';
    final ids = captured.map((c) => c.id).toList()..sort();
    return '${played.id}|${ids.join(",")}';
  }
}
