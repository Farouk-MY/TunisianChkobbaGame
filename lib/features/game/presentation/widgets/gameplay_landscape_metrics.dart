import 'dart:math' as math;
import '../../domain/entities/game_state.dart';
import '../../domain/entities/player.dart';

/// Four compass seats around the Tunisian Chkobba landscape tabletop.
enum TableSeatPosition {
  bottom,
  top,
  left,
  right,
}

/// Resolved seat assignment tying a domain [Player] to a visual compass seat.
class ResolvedTableSeat {
  final TableSeatPosition position;
  final Player player;
  final int playerIndex;
  final bool isLocal;
  final bool isAlly;
  final int? teamScore;

  const ResolvedTableSeat({
    required this.position,
    required this.player,
    required this.playerIndex,
    required this.isLocal,
    required this.isAlly,
    this.teamScore,
  });
}

/// Maps [GameState.players] onto 1v1 (`bottom`, `top`) or 2v2 (`bottom`, `top`,
/// `left`, `right`) seats from the local player's perspective.
///
/// In 2v2 alternating turn order `[A0, B0, A1, B1]`:
/// - `bottom` = local player (`localIdx`) -> Team Ally
/// - `top`    = teammate (`(localIdx + 2) % 4`) -> Team Ally
/// - `left`   = first opponent (`(localIdx + 1) % 4`) -> Rival Team
/// - `right`  = second opponent (`(localIdx + 3) % 4`) -> Rival Team
class SeatLayoutResolver {
  const SeatLayoutResolver._();

  static Map<TableSeatPosition, ResolvedTableSeat> resolve({
    required GameState gameState,
    required String localPlayerId,
  }) {
    final players = gameState.players;
    if (players.isEmpty) return const {};

    var localIdx = players.indexWhere((p) => p.id == localPlayerId);
    if (localIdx < 0) localIdx = 0;

    int? teamScoreFor(String playerId) {
      if (!gameState.isTeamMode || gameState.teams.isEmpty) return null;
      return gameState.getTeamForPlayer(playerId)?.score;
    }

    final result = <TableSeatPosition, ResolvedTableSeat>{};
    final local = players[localIdx];
    result[TableSeatPosition.bottom] = ResolvedTableSeat(
      position: TableSeatPosition.bottom,
      player: local,
      playerIndex: localIdx,
      isLocal: true,
      isAlly: true,
      teamScore: teamScoreFor(local.id),
    );

    if (players.length == 2) {
      final oppIdx = 1 - localIdx;
      final opp = players[oppIdx];
      result[TableSeatPosition.top] = ResolvedTableSeat(
        position: TableSeatPosition.top,
        player: opp,
        playerIndex: oppIdx,
        isLocal: false,
        isAlly: false,
      );
      return result;
    }

    if (players.length >= 4) {
      final leftIdx = (localIdx + 1) % 4;
      final topIdx = (localIdx + 2) % 4;
      final rightIdx = (localIdx + 3) % 4;

      final partner = players[topIdx];
      final leftOpp = players[leftIdx];
      final rightOpp = players[rightIdx];

      result[TableSeatPosition.top] = ResolvedTableSeat(
        position: TableSeatPosition.top,
        player: partner,
        playerIndex: topIdx,
        isLocal: false,
        isAlly: true,
        teamScore: teamScoreFor(partner.id),
      );
      result[TableSeatPosition.left] = ResolvedTableSeat(
        position: TableSeatPosition.left,
        player: leftOpp,
        playerIndex: leftIdx,
        isLocal: false,
        isAlly: false,
        teamScore: teamScoreFor(leftOpp.id),
      );
      result[TableSeatPosition.right] = ResolvedTableSeat(
        position: TableSeatPosition.right,
        player: rightOpp,
        playerIndex: rightIdx,
        isLocal: false,
        isAlly: false,
        teamScore: teamScoreFor(rightOpp.id),
      );
      return result;
    }

    // Fallback for any unexpected 3-player state
    if (players.length > 1) {
      final otherIdx = (localIdx + 1) % players.length;
      result[TableSeatPosition.top] = ResolvedTableSeat(
        position: TableSeatPosition.top,
        player: players[otherIdx],
        playerIndex: otherIdx,
        isLocal: false,
        isAlly: false,
      );
    }
    return result;
  }

  static TableSeatPosition positionForPlayer({
    required GameState gameState,
    required String localPlayerId,
    required String targetPlayerId,
  }) {
    final map = resolve(gameState: gameState, localPlayerId: localPlayerId);
    for (final entry in map.entries) {
      if (entry.value.player.id == targetPlayerId) {
        return entry.key;
      }
    }
    return TableSeatPosition.top;
  }
}

/// Adaptive landscape layout measurements computed from actual usable viewport
/// constraints, safe-area insets, player count (1v1 vs 2v2), and card counts.
///
/// Designed specifically for landscape mobile viewports (`568x320` through
/// `932x430`) and larger landscape tablets (`1024x600+`), prioritizing card
/// readability and zero overflow/clipping.
class GameplayLandscapeMetrics {
  final double usableWidth;
  final double usableHeight;
  final bool isUltraCompact;
  final bool isCompact;
  final bool isTablet;

  final double topBarHeight;
  final double bottomBarHeight;
  final double sideSeatWidth;
  final double tableMarginH;
  final double tableMarginV;

  final double tableCardWidth;
  final double tableCardHeight;
  final double tableCardSpacing;

  final double handCardWidth;
  final double handCardHeight;
  final double handCardSpacing;

  final double bottomSeatMaxWidth;
  final double commsLauncherWidth;
  final double avatarRadius;
  final double sideAvatarRadius;

  final double reactionCardWidth;
  final double reactionWebpSize;
  final double quickBubbleMaxWidth;
  final double chatPanelWidth;

  const GameplayLandscapeMetrics({
    required this.usableWidth,
    required this.usableHeight,
    required this.isUltraCompact,
    required this.isCompact,
    required this.isTablet,
    required this.topBarHeight,
    required this.bottomBarHeight,
    required this.sideSeatWidth,
    required this.tableMarginH,
    required this.tableMarginV,
    required this.tableCardWidth,
    required this.tableCardHeight,
    required this.tableCardSpacing,
    required this.handCardWidth,
    required this.handCardHeight,
    required this.handCardSpacing,
    required this.bottomSeatMaxWidth,
    required this.commsLauncherWidth,
    required this.avatarRadius,
    required this.sideAvatarRadius,
    required this.reactionCardWidth,
    required this.reactionWebpSize,
    required this.quickBubbleMaxWidth,
    required this.chatPanelWidth,
  });

  factory GameplayLandscapeMetrics.compute({
    required double maxWidth,
    required double maxHeight,
    required bool isTeamMode,
    required int tableCardCount,
    required int handCardCount,
  }) {
    final w = maxWidth.clamp(320.0, 2400.0);
    final h = maxHeight.clamp(240.0, 1600.0);

    final isUltraCompact = w < 610 || h <= 332;
    final isCompact = !isUltraCompact && (w < 780 || h <= 376);
    final isTablet = w >= 1000 && h >= 540;

    final double topBarH = isUltraCompact
        ? 38.0
        : isCompact
            ? 40.0
            : isTablet
                ? 50.0
                : (h <= 405 ? 42.0 : 45.0);

    final double bottomBarH = isUltraCompact
        ? 72.0
        : isCompact
            ? 82.0
            : isTablet
                ? 118.0
                : (h <= 405 ? 92.0 : 102.0);

    final double sideW = !isTeamMode
        ? 0.0
        : isUltraCompact
            ? 54.0
            : isCompact
                ? 62.0
                : isTablet
                    ? 86.0
                    : (w < 890 ? 68.0 : 76.0);

    final double tableMarginH = isUltraCompact ? 4.0 : (isCompact ? 6.0 : 8.0);
    final double tableMarginV = isUltraCompact ? 2.0 : (isCompact ? 4.0 : 5.0);

    // Compute exact inner green felt dimensions available for table cards
    final double tableAvailW = math.max(
      180.0,
      w - (sideW * 2) - (tableMarginH * 2) - 24.0,
    );
    final double tableAvailH = math.max(
      92.0,
      h - topBarH - bottomBarH - (tableMarginV * 2) - 18.0,
    );

    final int effectiveTableCount = math.max(1, tableCardCount);
    final bool twoRows = effectiveTableCount > 5 ||
        (effectiveTableCount > 4 && tableAvailW < 340);
    final int cols = twoRows
        ? ((effectiveTableCount + 1) ~/ 2).clamp(3, 6)
        : effectiveTableCount.clamp(4, 5);
    final int rows = twoRows ? 2 : 1;

    final double tSpacing = isUltraCompact ? 4.0 : (isCompact ? 6.0 : 8.0);
    final double maxCardWByWidth =
        (tableAvailW - tSpacing * (cols - 1) - 18.0) / cols;
    final double maxCardHByHeight =
        (tableAvailH - tSpacing * (rows - 1) - 10.0) / rows;
    final double maxCardWByHeight = maxCardHByHeight / 1.42;

    final double targetMaxTableCardW = isTablet
        ? 82.0
        : isUltraCompact
            ? 50.0
            : isCompact
                ? 58.0
                : 66.0;
    final double tableCardW = math
        .min(math.min(maxCardWByWidth, maxCardWByHeight), targetMaxTableCardW)
        .clamp(34.0, targetMaxTableCardW);
    final double tableCardH = tableCardW * 1.42;

    // Bottom row budget: [bottomSeat] -- [fanned hand] -- [comms launcher]
    final double commsW = isUltraCompact
        ? 106.0
        : isCompact
            ? 116.0
            : isTablet
                ? 144.0
                : 126.0;

    final double bottomSeatMaxW = isUltraCompact
        ? (w * 0.285).clamp(138.0, 168.0)
        : isCompact
            ? (w * 0.275).clamp(158.0, 198.0)
            : isTablet
                ? 250.0
                : (w * 0.265).clamp(182.0, 224.0);

    final double handZoneW = math.max(110.0, w - bottomSeatMaxW - commsW - 20.0);
    final double maxHandH = (bottomBarH - 8.0).clamp(58.0, 108.0);
    final double handCardH = maxHandH;
    final double handCardW = (handCardH * 0.69).clamp(42.0, 78.0);

    final int hCount = math.max(1, handCardCount);
    double handSpacing = isUltraCompact ? 3.0 : (isCompact ? 5.0 : 7.0);
    if (hCount > 1) {
      final needed = hCount * handCardW + (hCount - 1) * handSpacing;
      if (needed > handZoneW) {
        // Gracefully tighten / overlap hand cards on narrow widths without clipping
        handSpacing =
            ((handZoneW - hCount * handCardW) / (hCount - 1)).clamp(-handCardW * 0.34, handSpacing);
      }
    }

    final double avatarR = isUltraCompact
        ? 13.0
        : isCompact
            ? 14.5
            : isTablet
                ? 19.0
                : 16.0;

    final double sideAvatarR = isUltraCompact
        ? 13.5
        : isCompact
            ? 15.0
            : isTablet
                ? 20.0
                : 17.0;

    final double reactionW = isUltraCompact
        ? 116.0
        : isCompact
            ? 132.0
            : isTablet
                ? 176.0
                : 148.0;

    final double reactionWebp = isUltraCompact
        ? 52.0
        : isCompact
            ? 60.0
            : isTablet
                ? 78.0
                : 66.0;

    final double bubbleMaxW = isUltraCompact
        ? 146.0
        : isCompact
            ? 168.0
            : isTablet
                ? 230.0
                : 192.0;

    final double chatW = (w * (isUltraCompact ? 0.56 : 0.44)).clamp(250.0, 360.0);

    return GameplayLandscapeMetrics(
      usableWidth: w,
      usableHeight: h,
      isUltraCompact: isUltraCompact,
      isCompact: isCompact,
      isTablet: isTablet,
      topBarHeight: topBarH,
      bottomBarHeight: bottomBarH,
      sideSeatWidth: sideW,
      tableMarginH: tableMarginH,
      tableMarginV: tableMarginV,
      tableCardWidth: tableCardW,
      tableCardHeight: tableCardH,
      tableCardSpacing: tSpacing,
      handCardWidth: handCardW,
      handCardHeight: handCardH,
      handCardSpacing: handSpacing,
      bottomSeatMaxWidth: bottomSeatMaxW,
      commsLauncherWidth: commsW,
      avatarRadius: avatarR,
      sideAvatarRadius: sideAvatarR,
      reactionCardWidth: reactionW,
      reactionWebpSize: reactionWebp,
      quickBubbleMaxWidth: bubbleMaxW,
      chatPanelWidth: chatW,
    );
  }
}
