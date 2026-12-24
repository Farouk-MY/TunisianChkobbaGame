import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../domain/entities/game_state.dart';
import '../../domain/usecases/calculate_score_usecase.dart';

/// Compact, tappable in-game score capsule showing both sides/teams,
/// target score, round number, and current leader without obstructing play.
class LiveScoreHud extends StatelessWidget {
  LiveScoreHud({
    super.key,
    required this.gameState,
    required this.isRedTheme,
    this.localPlayerId,
    this.completedRoundsHistory = const [],
    CalculateScoreUseCase? calculateScoreUseCase,
  }) : _calculateScoreUseCase =
            calculateScoreUseCase ?? CalculateScoreUseCase();

  final GameState gameState;
  final bool isRedTheme;
  final String? localPlayerId;
  final List<ProvisionalRoundBreakdown> completedRoundsHistory;
  final CalculateScoreUseCase _calculateScoreUseCase;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final breakdown =
        _calculateScoreUseCase.calculateProvisionalBreakdown(gameState);
    if (breakdown.sides.length < 2) return const SizedBox.shrink();

    // Put local player/team on the first capsule when localPlayerId is known
    var sideA = breakdown.sides[0];
    var sideB = breakdown.sides[1];
    if (localPlayerId != null && gameState.isTeamMode) {
      final myTeam = gameState.getTeamForPlayer(localPlayerId!);
      if (myTeam != null && myTeam.id == breakdown.sides[1].sideId) {
        sideA = breakdown.sides[1];
        sideB = breakdown.sides[0];
      }
    } else if (localPlayerId != null && sideB.sideId == localPlayerId) {
      sideA = breakdown.sides[1];
      sideB = breakdown.sides[0];
    }

    final aLeads = sideA.confirmedScore > sideB.confirmedScore;
    final bLeads = sideB.confirmedScore > sideA.confirmedScore;
    final bg =
        isRedTheme ? Colors.black.withAlpha(115) : Colors.white.withAlpha(235);
    final border = isRedTheme
        ? AppColors.goldOpacity(0.42)
        : AppColors.primaryRed.withAlpha(55);
    final txt = isRedTheme ? Colors.white : AppColors.grey900;
    final sub = isRedTheme ? Colors.white70 : AppColors.grey700;

    return Semantics(
      button: true,
      label:
          '${l.liveScoreHudTitle}: ${sideA.sideName} ${sideA.confirmedScore} - ${sideB.confirmedScore} ${sideB.sideName}',
      child: InkWell(
        onTap: () => ExpandableScoreSheet.show(
          context: context,
          gameState: gameState,
          isRedTheme: isRedTheme,
          localPlayerId: localPlayerId,
          completedRoundsHistory: completedRoundsHistory,
          calculateScoreUseCase: _calculateScoreUseCase,
        ),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SideCapsule(
                name: sideA.sideName,
                score: sideA.confirmedScore,
                isLeading: aLeads,
                isPrimary: true,
                textColor: txt,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l.hudRoundShort(gameState.roundNumber),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.expand_more_rounded,
                          size: 13,
                          color: sub,
                        ),
                      ],
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '${gameState.targetScore} pts',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: sub,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _SideCapsule(
                name: sideB.sideName,
                score: sideB.confirmedScore,
                isLeading: bLeads,
                isPrimary: false,
                textColor: txt,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideCapsule extends StatelessWidget {
  const _SideCapsule({
    required this.name,
    required this.score,
    required this.isLeading,
    required this.isPrimary,
    required this.textColor,
  });

  final String name;
  final int score;
  final bool isLeading;
  final bool isPrimary;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLeading)
          const Padding(
            padding: EdgeInsets.only(right: 3),
            child: Icon(Icons.star_rounded, size: 13, color: AppColors.gold),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 68),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isPrimary ? FontWeight.w700 : FontWeight.w500,
              color: isPrimary ? AppColors.gold : textColor.withAlpha(220),
            ),
          ),
        ),
        const SizedBox(width: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: isPrimary
                ? AppColors.goldOpacity(0.22)
                : Colors.white.withAlpha(22),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '$score',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Expandable bottom sheet showing confirmed match score, completed rounds,
/// and current-round provisional counts for all 5 Chkobba categories.
class ExpandableScoreSheet extends StatelessWidget {
  ExpandableScoreSheet({
    super.key,
    required this.gameState,
    required this.isRedTheme,
    this.localPlayerId,
    this.completedRoundsHistory = const [],
    CalculateScoreUseCase? calculateScoreUseCase,
  }) : _calculateScoreUseCase =
            calculateScoreUseCase ?? CalculateScoreUseCase();

  final GameState gameState;
  final bool isRedTheme;
  final String? localPlayerId;
  final List<ProvisionalRoundBreakdown> completedRoundsHistory;
  final CalculateScoreUseCase _calculateScoreUseCase;

  static Future<void> show({
    required BuildContext context,
    required GameState gameState,
    required bool isRedTheme,
    String? localPlayerId,
    List<ProvisionalRoundBreakdown> completedRoundsHistory = const [],
    CalculateScoreUseCase? calculateScoreUseCase,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ExpandableScoreSheet(
        gameState: gameState,
        isRedTheme: isRedTheme,
        localPlayerId: localPlayerId,
        completedRoundsHistory: completedRoundsHistory,
        calculateScoreUseCase: calculateScoreUseCase,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final breakdown =
        _calculateScoreUseCase.calculateProvisionalBreakdown(gameState);
    if (breakdown.sides.length < 2) return const SizedBox.shrink();

    var sideA = breakdown.sides[0];
    var sideB = breakdown.sides[1];
    if (localPlayerId != null && gameState.isTeamMode) {
      final myTeam = gameState.getTeamForPlayer(localPlayerId!);
      if (myTeam != null && myTeam.id == breakdown.sides[1].sideId) {
        sideA = breakdown.sides[1];
        sideB = breakdown.sides[0];
      }
    } else if (localPlayerId != null && sideB.sideId == localPlayerId) {
      sideA = breakdown.sides[1];
      sideB = breakdown.sides[0];
    }

    final bg = isRedTheme ? const Color(0xFF1D0C17) : Colors.white;
    final txt = isRedTheme ? Colors.white : AppColors.grey900;
    final sub = isRedTheme ? Colors.white70 : AppColors.grey700;
    final cardBg = isRedTheme ? Colors.white.withAlpha(12) : AppColors.grey50;

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
        ),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.goldOpacity(0.5), width: 1.5),
          boxShadow: [
            BoxShadow(color: Colors.black.withAlpha(150), blurRadius: 24),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.leaderboard_rounded, color: AppColors.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l.liveScoreHudTitle,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: txt,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.goldOpacity(0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${l.hudRoundLabel(gameState.roundNumber)} • ${l.hudTargetScore(gameState.targetScore)}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: sub),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Confirmed Cumulative Match Score Header
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.goldOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    Text(
                      l.hudConfirmedScoreLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: sub,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _TeamTotalColumn(
                          name: sideA.sideName,
                          score: sideA.confirmedScore,
                          isWinner: sideA.confirmedScore > sideB.confirmedScore,
                          txt: txt,
                        ),
                        Text(
                          'VS',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: sub,
                          ),
                        ),
                        _TeamTotalColumn(
                          name: sideB.sideName,
                          score: sideB.confirmedScore,
                          isWinner: sideB.confirmedScore > sideA.confirmedScore,
                          txt: txt,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Current Round Live Breakdown (Provisional vs Confirmed badge)
              Row(
                children: [
                  Text(
                    l.hudRoundBreakdownTitle,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: txt,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (breakdown.isConfirmed
                              ? AppColors.success
                              : Colors.amber)
                          .withAlpha(35),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      breakdown.isConfirmed
                          ? l.hudStatusConfirmed
                          : l.hudStatusProvisional,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: breakdown.isConfirmed
                            ? AppColors.success
                            : AppColors.gold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              _CategoryRow(
                icon: '📚',
                label: l.categoryCarta,
                aValue: '${sideA.capturedCount}/40',
                bValue: '${sideB.capturedCount}/40',
                aLeads: sideA.provisionalScore.carta > 0,
                bLeads: sideB.provisionalScore.carta > 0,
                txt: txt,
                sub: sub,
                cardBg: cardBg,
              ),
              _CategoryRow(
                icon: '💎',
                label: l.categoryDinari,
                aValue: '${sideA.diamondsCount}/10',
                bValue: '${sideB.diamondsCount}/10',
                aLeads: sideA.provisionalScore.dinari > 0,
                bLeads: sideB.provisionalScore.dinari > 0,
                txt: txt,
                sub: sub,
                cardBg: cardBg,
              ),
              _CategoryRow(
                icon: '⭐',
                label: l.categorySevenDiamonds,
                aValue: sideA.hasSevenOfDiamonds ? '✓' : '—',
                bValue: sideB.hasSevenOfDiamonds ? '✓' : '—',
                aLeads: sideA.provisionalScore.sevenOfDiamonds > 0,
                bLeads: sideB.provisionalScore.sevenOfDiamonds > 0,
                txt: txt,
                sub: sub,
                cardBg: cardBg,
              ),
              _CategoryRow(
                icon: '7️⃣',
                label: l.categoryBermila,
                aValue: '${sideA.sevensCount}×7 (${sideA.sixesCount}×6)',
                bValue: '${sideB.sevensCount}×7 (${sideB.sixesCount}×6)',
                aLeads: sideA.provisionalScore.bermila > 0,
                bLeads: sideB.provisionalScore.bermila > 0,
                txt: txt,
                sub: sub,
                cardBg: cardBg,
              ),
              _CategoryRow(
                icon: '🏆',
                label: l.categoryChkobba,
                aValue: '+${sideA.chkobbasCount}',
                bValue: '+${sideB.chkobbasCount}',
                aLeads: sideA.chkobbasCount > sideB.chkobbasCount,
                bLeads: sideB.chkobbasCount > sideA.chkobbasCount,
                txt: txt,
                sub: sub,
                cardBg: cardBg,
              ),

              if (completedRoundsHistory.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  l.hudPreviousRoundsTitle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: txt,
                  ),
                ),
                const SizedBox(height: 6),
                for (final prev in completedRoundsHistory)
                  if (prev.sides.length >= 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l.hudRoundLabel(prev.roundNumber),
                              style: TextStyle(fontSize: 11, color: sub),
                            ),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                '+${prev.sides[0].provisionalScore.totalScore}  •  +${prev.sides[1].provisionalScore.totalScore}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: txt,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TeamTotalColumn extends StatelessWidget {
  const _TeamTotalColumn({
    required this.name,
    required this.score,
    required this.isWinner,
    required this.txt,
  });

  final String name;
  final int score;
  final bool isWinner;
  final Color txt;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isWinner ? AppColors.gold : txt,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '$score',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: isWinner ? AppColors.gold : txt,
          ),
        ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.icon,
    required this.label,
    required this.aValue,
    required this.bValue,
    required this.aLeads,
    required this.bLeads,
    required this.txt,
    required this.sub,
    required this.cardBg,
  });

  final String icon;
  final String label;
  final String aValue;
  final String bValue;
  final bool aLeads;
  final bool bLeads;
  final Color txt;
  final Color sub;
  final Color cardBg;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                aValue,
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: aLeads ? FontWeight.w900 : FontWeight.w600,
                  color: aLeads ? AppColors.gold : txt,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(icon, style: const TextStyle(fontSize: 13)),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: sub,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                bValue,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: bLeads ? FontWeight.w900 : FontWeight.w600,
                  color: bLeads ? AppColors.gold : txt,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
