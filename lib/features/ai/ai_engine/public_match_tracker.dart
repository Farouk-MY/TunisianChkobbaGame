import '../../game/domain/entities/card.dart';
import '../../game/domain/entities/game_state.dart';
import 'ai_legal_move_generator.dart';

/// Public-only observable match tracker for strategic AI reasoning.
///
/// Tracks ONLY cards visible on the table, in captured piles, in [captureHistory],
/// and in the controlled AI player's own hand. Never inspects `GameState.deck`
/// or opponent private hands.
class PublicMatchTracker {
  final Set<String> seenCardIds;
  final Map<int, int> seenByValue;
  final Map<String, Set<int>> opponentDroppedValues;
  final List<Card> unseenPool;
  final int unseenDiamonds;
  final int unseenSevens;
  final int unseenSixes;
  final bool unseenHasSevenOfDiamonds;

  const PublicMatchTracker._({
    required this.seenCardIds,
    required this.seenByValue,
    required this.opponentDroppedValues,
    required this.unseenPool,
    required this.unseenDiamonds,
    required this.unseenSevens,
    required this.unseenSixes,
    required this.unseenHasSevenOfDiamonds,
  });

  /// Builds an observable-only tracker snapshot from [state] for [playerIndex].
  factory PublicMatchTracker.fromObservableState(
    GameState state, {
    int? playerIndex,
  }) {
    final idx = playerIndex ?? state.currentPlayerIndex;
    final me = state.players[idx];
    final myTeam = state.isTeamMode ? state.getTeamForPlayer(me.id) : null;

    final seenIds = <String>{
      for (final c in me.hand) c.id,
      for (final c in state.tableCards) c.id,
      for (final p in state.players)
        for (final c in p.capturedCards) c.id,
    };

    final counts = <int, int>{for (var v = 1; v <= 10; v++) v: 0};
    void countList(List<Card> list) {
      for (final c in list) {
        counts[c.value] = (counts[c.value] ?? 0) + 1;
      }
    }

    countList(me.hand);
    countList(state.tableCards);
    for (final p in state.players) {
      countList(p.capturedCards);
    }

    final dropsByPlayer = <String, Set<int>>{};
    for (final cap in state.captureHistory) {
      if (cap.playerId == me.id) continue;
      if (myTeam != null && myTeam.hasPlayer(cap.playerId)) continue;
      if (!cap.isCaptureSuccessful) {
        dropsByPlayer
            .putIfAbsent(cap.playerId, () => <int>{})
            .add(cap.playedCard.value);
      }
    }

    final unseen = AiLegalMoveGenerator.observableUnseenCards(
      myHand: me.hand,
      tableCards: state.tableCards,
      allCapturedCards: [for (final p in state.players) ...p.capturedCards],
    );

    return PublicMatchTracker._(
      seenCardIds: seenIds,
      seenByValue: Map<int, int>.unmodifiable(counts),
      opponentDroppedValues: dropsByPlayer,
      unseenPool: unseen,
      unseenDiamonds: unseen.where((c) => c.isDiamond).length,
      unseenSevens: unseen.where((c) => c.isSeven).length,
      unseenSixes: unseen.where((c) => c.isSix).length,
      unseenHasSevenOfDiamonds: unseen.any((c) => c.isSevenOfDiamonds),
    );
  }

  /// Remaining count of unseen cards of exact value [value] (0..4).
  int remainingOfValue(int value) =>
      (4 - (seenByValue[value] ?? 0)).clamp(0, 4);

  /// Relative likelihood weight that an opponent still holds [card], based strictly
  /// on public drops observed earlier in the round.
  double samplingWeightForOpponent(String opponentId, Card card) {
    final drops = opponentDroppedValues[opponentId];
    if (drops == null || drops.isEmpty) return 1.0;
    // Players rarely drop a pair-forming card value if they held multiples; slightly downweight repeat of a recently dropped value if table wasn't cleared.
    if (drops.contains(card.value)) {
      return 0.72;
    }
    return 1.0;
  }
}
