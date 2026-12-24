import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/card.dart' as game_card;
import '../../domain/entities/player.dart';
import 'draggable_card_widget.dart';
import 'gameplay_landscape_metrics.dart';
import 'gameplay_table_surface.dart';

/// Shared circular player portrait avatar with subtle team/turn ring compatible
/// with both existing Red and White themes.
class PlayerSeatAvatar extends StatelessWidget {
  const PlayerSeatAvatar({
    super.key,
    required this.player,
    required this.radius,
    required this.isCurrentTurn,
    required this.isAlly,
    required this.isTeamMode,
    required this.isRedTheme,
  });

  final Player player;
  final double radius;
  final bool isCurrentTurn;
  final bool isAlly;
  final bool isTeamMode;
  final bool isRedTheme;

  @override
  Widget build(BuildContext context) {
    final ringColor = isCurrentTurn
        ? AppColors.gold
        : isTeamMode
            ? (isAlly
                ? const Color(0xFF4CAF50)
                : (isRedTheme
                    ? const Color(0xFFFF6B81)
                    : AppColors.primaryRed))
            : (isRedTheme
                ? Colors.white.withAlpha(90)
                : AppColors.primaryRed.withAlpha(110));

    final bgColor = isRedTheme
        ? const Color(0xFF3A0D20)
        : const Color(0xFFFCEEEF);
    final iconColor = isCurrentTurn
        ? AppColors.gold
        : (isRedTheme ? Colors.white : AppColors.primaryRed);

    final trimmed = player.name.trim();
    final initial = trimmed.isNotEmpty ? trimmed.characters.first.toUpperCase() : '?';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: ringColor,
          width: isCurrentTurn ? 2.2 : 1.4,
        ),
        boxShadow: isCurrentTurn
            ? [
                BoxShadow(
                  color: AppColors.gold.withAlpha(135),
                  blurRadius: 8,
                  spreadRadius: 0.5,
                ),
              ]
            : null,
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: bgColor,
        backgroundImage: (player.avatarUrl != null &&
                player.avatarUrl!.startsWith('http'))
            ? NetworkImage(player.avatarUrl!)
            : null,
        child: (player.avatarUrl == null ||
                !player.avatarUrl!.startsWith('http'))
            ? player.isAI
                ? Icon(
                    isAlly && isTeamMode
                        ? Icons.handshake_rounded
                        : Icons.smart_toy_rounded,
                    size: radius * 1.05,
                    color: iconColor,
                  )
                : Text(
                    initial,
                    style: TextStyle(
                      fontSize: (radius * 0.92).clamp(10.0, 16.0),
                      fontWeight: FontWeight.w900,
                      color: iconColor,
                    ),
                  )
            : null,
      ),
    );
  }
}

/// Top-center player seat capsule: Opponent in 1v1, or User's Teammate in 2v2.
class TopPlayerSeatCapsule extends StatelessWidget {
  const TopPlayerSeatCapsule({
    super.key,
    required this.seat,
    required this.isTeamMode,
    required this.isRedTheme,
    required this.metrics,
    this.partnerTagLabel,
  });

  final ResolvedTableSeat seat;
  final bool isTeamMode;
  final bool isRedTheme;
  final GameplayLandscapeMetrics metrics;
  final String? partnerTagLabel;

  @override
  Widget build(BuildContext context) {
    final p = seat.player;
    final isTurn = p.isCurrentTurn;
    final bg = isRedTheme
        ? Colors.black.withAlpha(isTurn ? 135 : 92)
        : Colors.white.withAlpha(235);
    final borderColor = isTurn
        ? AppColors.gold
        : isTeamMode
            ? const Color(0xFF4CAF50).withAlpha(isRedTheme ? 150 : 175)
            : (isRedTheme
                ? Colors.white.withAlpha(42)
                : AppColors.primaryRed.withAlpha(55));
    final txt = isRedTheme ? Colors.white : const Color(0xFF1E1016);
    final sub = isRedTheme ? Colors.white70 : AppColors.grey700;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: EdgeInsets.symmetric(
        horizontal: metrics.isUltraCompact ? 6 : 9,
        vertical: metrics.isUltraCompact ? 2 : 3.5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor,
          width: isTurn ? 1.5 : 1.0,
        ),
        boxShadow: isTurn
            ? [
                BoxShadow(
                  color: AppColors.gold.withAlpha(65),
                  blurRadius: 8,
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlayerSeatAvatar(
            player: p,
            radius: metrics.isUltraCompact ? 10.5 : 12.0,
            isCurrentTurn: isTurn,
            isAlly: seat.isAlly,
            isTeamMode: isTeamMode,
            isRedTheme: isRedTheme,
          ),
          SizedBox(width: metrics.isUltraCompact ? 4 : 6),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: metrics.isUltraCompact
                  ? 68
                  : (isTeamMode ? 128 : 98),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      flex: 3,
                      child: Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: metrics.isUltraCompact ? 10 : 11,
                          fontWeight: FontWeight.w800,
                          color: isTurn && isRedTheme ? AppColors.gold : txt,
                          height: 1.05,
                        ),
                      ),
                    ),
                    if (isTeamMode &&
                        partnerTagLabel != null &&
                        !metrics.isUltraCompact) ...[
                      const SizedBox(width: 4),
                      Flexible(
                        flex: 2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4CAF50).withAlpha(42),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(0xFF4CAF50).withAlpha(140),
                              width: 0.7,
                            ),
                          ),
                          child: Text(
                            partnerTagLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 8.0,
                              fontWeight: FontWeight.w800,
                              color: isRedTheme
                                  ? const Color(0xFF81C784)
                                  : const Color(0xFF2E7D32),
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (!metrics.isUltraCompact)
                  Text(
                    '📥 ${p.capturedCardCount}${p.chkobbas > 0 ? ' • ⭐${p.chkobbas}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 8.8,
                      fontWeight: FontWeight.w600,
                      color: sub,
                      height: 1.1,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(width: metrics.isUltraCompact ? 5 : 7),
          MiniCardBackStack(
            count: p.handSize,
            cardWidth: metrics.isUltraCompact ? 10 : 12,
            cardHeight: metrics.isUltraCompact ? 14 : 17,
            showCountBadge: true,
            isRedTheme: isRedTheme,
          ),
        ],
      ),
    );
  }
}

/// Compact vertical side seat panel for Left & Right opponents in 2v2 landscape.
/// Strictly positioned outside the central green table so it never overlaps cards.
class SideOpponentSeatPanel extends StatelessWidget {
  const SideOpponentSeatPanel({
    super.key,
    required this.seat,
    required this.isRedTheme,
    required this.metrics,
  });

  final ResolvedTableSeat seat;
  final bool isRedTheme;
  final GameplayLandscapeMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final p = seat.player;
    final isTurn = p.isCurrentTurn;
    final bg = isRedTheme
        ? Colors.black.withAlpha(isTurn ? 135 : 88)
        : Colors.white.withAlpha(235);
    final rivalAccent =
        isRedTheme ? const Color(0xFFFF6B81) : AppColors.primaryRed;
    final borderColor = isTurn
        ? AppColors.gold
        : rivalAccent.withAlpha(isRedTheme ? 105 : 85);
    final txt = isRedTheme ? Colors.white : const Color(0xFF1E1016);
    final sub = isRedTheme ? Colors.white70 : AppColors.grey700;

    return SizedBox(
      width: metrics.sideSeatWidth,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: metrics.sideSeatWidth - 4,
            padding: EdgeInsets.symmetric(
              horizontal: metrics.isUltraCompact ? 3 : 5,
              vertical: metrics.isUltraCompact ? 6 : 8,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: borderColor,
                width: isTurn ? 1.8 : 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: isTurn
                      ? AppColors.gold.withAlpha(85)
                      : Colors.black.withAlpha(isRedTheme ? 65 : 22),
                  blurRadius: isTurn ? 10 : 6,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PlayerSeatAvatar(
                  player: p,
                  radius: metrics.sideAvatarRadius,
                  isCurrentTurn: isTurn,
                  isAlly: false,
                  isTeamMode: true,
                  isRedTheme: isRedTheme,
                ),
                const SizedBox(height: 4),
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: metrics.isUltraCompact ? 9.0 : 10.0,
                    fontWeight: FontWeight.w800,
                    color: isTurn && isRedTheme ? AppColors.gold : txt,
                  ),
                ),
                const SizedBox(height: 5),
                MiniCardBackStack(
                  count: p.handSize,
                  cardWidth: metrics.isUltraCompact ? 9.5 : 11.5,
                  cardHeight: metrics.isUltraCompact ? 13.5 : 16.5,
                  showCountBadge: true,
                  isRedTheme: isRedTheme,
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: rivalAccent.withAlpha(isRedTheme ? 32 : 20),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '📥${p.capturedCardCount}',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: metrics.isUltraCompact ? 8.5 : 9.5,
                      fontWeight: FontWeight.w700,
                      color: sub,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom-left current user identity capsule integrating avatar, active turn
/// countdown badge (`ValueKey('turn_timer_badge')`), captured count & Chkobbas.
class BottomPlayerSeatCapsule extends StatelessWidget {
  const BottomPlayerSeatCapsule({
    super.key,
    required this.seat,
    required this.isTeamMode,
    required this.isRedTheme,
    required this.metrics,
    required this.isTimerEnabled,
    required this.isTimerPaused,
    required this.remainingSeconds,
  });

  final ResolvedTableSeat seat;
  final bool isTeamMode;
  final bool isRedTheme;
  final GameplayLandscapeMetrics metrics;
  final bool isTimerEnabled;
  final bool isTimerPaused;
  final int remainingSeconds;

  Color _timerColor() {
    if (isTimerPaused || !seat.player.isCurrentTurn) {
      return isRedTheme ? const Color(0xFF455A64) : const Color(0xFF78909C);
    }
    if (remainingSeconds <= 10) return const Color(0xFFD32F2F);
    if (remainingSeconds <= 20) return const Color(0xFFEF6C00);
    return const Color(0xFF00897B);
  }

  @override
  Widget build(BuildContext context) {
    final p = seat.player;
    final isTurn = p.isCurrentTurn;
    final bg = isRedTheme
        ? Colors.black.withAlpha(isTurn ? 135 : 92)
        : Colors.white.withAlpha(238);
    final borderColor = isTurn
        ? AppColors.gold
        : (isRedTheme
            ? AppColors.goldOpacity(0.32)
            : AppColors.primaryRed.withAlpha(65));
    final txt = isRedTheme ? Colors.white : const Color(0xFF1E1016);
    final accent = isRedTheme ? AppColors.gold : AppColors.primaryRed;
    final timerSize = metrics.isUltraCompact ? 26.0 : (metrics.isCompact ? 29.0 : 32.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: metrics.bottomSeatMaxWidth),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(
          horizontal: metrics.isUltraCompact ? 6 : 9,
          vertical: metrics.isUltraCompact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor,
            width: isTurn ? 1.6 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isTurn
                  ? AppColors.gold.withAlpha(70)
                  : Colors.black.withAlpha(isRedTheme ? 75 : 22),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlayerSeatAvatar(
              player: p,
              radius: metrics.avatarRadius,
              isCurrentTurn: isTurn,
              isAlly: true,
              isTeamMode: isTeamMode,
              isRedTheme: isRedTheme,
            ),
            SizedBox(width: metrics.isUltraCompact ? 5 : 7),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: metrics.isUltraCompact ? 10.5 : 12.0,
                      fontWeight: FontWeight.w800,
                      color: isTurn && isRedTheme ? AppColors.gold : txt,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '📥${p.capturedCardCount}',
                        style: TextStyle(
                          fontSize: metrics.isUltraCompact ? 9.5 : 10.5,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                      if (p.chkobbas > 0) ...[
                        const SizedBox(width: 5),
                        Text(
                          '⭐${p.chkobbas}',
                          style: TextStyle(
                            fontSize: metrics.isUltraCompact ? 9.5 : 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.gold,
                          ),
                        ),
                      ],
                      if (p.hasSevenOfDiamonds) ...[
                        const SizedBox(width: 4),
                        const Text(
                          '7♦',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFFF5252),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: metrics.isUltraCompact ? 5 : 7),
            if (isTimerEnabled)
              Container(
                key: const ValueKey('turn_timer_badge'),
                width: timerSize,
                height: timerSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _timerColor(),
                  border: Border.all(
                    color: Colors.white.withAlpha(90),
                    width: 1.6,
                  ),
                ),
                child: Center(
                  child: Text(
                    '$remainingSeconds',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: metrics.isUltraCompact ? 11.0 : 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              )
            else
              Container(
                width: timerSize,
                height: timerSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isRedTheme
                      ? Colors.white.withAlpha(18)
                      : AppColors.primaryRed.withAlpha(18),
                  border: Border.all(
                    color: accent.withAlpha(95),
                    width: 1.2,
                  ),
                ),
                child: Center(
                  child: Icon(
                    Icons.all_inclusive_rounded,
                    size: metrics.isUltraCompact ? 14 : 16,
                    color: accent,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Responsive fanned player hand that preserves generous card legibility and
/// handles tight horizontal budgets cleanly without overflowing.
class AdaptiveFannedHand extends StatelessWidget {
  const AdaptiveFannedHand({
    super.key,
    required this.cards,
    required this.canPlay,
    required this.hideCards,
    required this.metrics,
    this.feedbackGlowColor,
    required this.onCardTap,
    this.onDragStartCard,
    this.onDragUpdateCard,
    this.onDragEndOrCanceled,
  });

  final List<game_card.Card> cards;
  final bool canPlay;
  final bool hideCards;
  final GameplayLandscapeMetrics metrics;
  final ValueListenable<Color?>? feedbackGlowColor;
  final void Function(game_card.Card card) onCardTap;
  final void Function(game_card.Card card)? onDragStartCard;
  final void Function(game_card.Card card, Offset globalPosition)?
      onDragUpdateCard;
  final VoidCallback? onDragEndOrCanceled;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) {
      return const SizedBox.shrink();
    }

    final total = cards.length;
    final cardW = metrics.handCardWidth;
    final cardH = metrics.handCardHeight;
    final step = cardW + metrics.handCardSpacing;
    final totalW = total == 1
        ? cardW
        : math.max(cardW, cardW + (total - 1) * step);

    return Opacity(
      opacity: hideCards ? 0.0 : 1.0,
      child: SizedBox(
        width: totalW,
        height: cardH + 6,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            for (var i = 0; i < total; i++)
              Positioned(
                left: i * step,
                bottom: 0,
                child: Transform(
                  transform: Matrix4.identity()
                    ..rotateZ((i - (total - 1) / 2) * 0.045)
                    ..translateByDouble(
                      0.0,
                      (i - (total - 1) / 2).abs() * 2.5,
                      0.0,
                      1.0,
                    ),
                  alignment: Alignment.bottomCenter,
                  child: DraggableCardWidget(
                    key: ValueKey('hand_card_${cards[i].id}'),
                    card: cards[i],
                    isEnabled: canPlay && !hideCards,
                    width: cardW,
                    height: cardH,
                    feedbackGlowColor: feedbackGlowColor,
                    onTap: canPlay && !hideCards
                        ? () => onCardTap(cards[i])
                        : null,
                    onDragStartCard: onDragStartCard,
                    onDragUpdateCard: onDragUpdateCard,
                    onDragEndOrCanceled: onDragEndOrCanceled,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
