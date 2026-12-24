import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../data/services/statistics_service.dart';
import '../../domain/models/player_career_stats.dart';

/// Complete player statistics and recent match breakdown page.
class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  String _filterMode = 'all'; // 'all', 'offline', 'online', '2v2'
  int _visibleCount = 20;

  String _formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final mins = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${mins}m';
    if (mins > 0) return '${mins}m';
    return '${totalSeconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final statsService = context.watch<StatisticsService>();
    final l = context.l10n;
    final stats = statsService.stats;
    final isRed = theme.isRedTheme;
    final txt = theme.textColor;
    final sub = theme.secondaryTextColor;
    final cardBg = isRed ? AppColors.whiteOpacity(0.08) : Colors.white;

    final filteredRecords = statsService.records.where((r) {
      if (_filterMode == 'offline') return !r.isOnline;
      if (_filterMode == 'online') return r.isOnline;
      if (_filterMode == '2v2') return r.mode == '2v2';
      return true;
    }).toList();

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: isRed ? AppColors.primaryGradient : AppColors.whiteGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.arrow_back_ios, color: txt),
                    ),
                    const Icon(Icons.bar_chart_rounded,
                        color: AppColors.gold, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.statisticsTitle,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: txt,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: statsService.refresh,
                      icon: const Icon(Icons.refresh_rounded,
                          color: AppColors.gold),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: statsService.isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: AppColors.gold),
                      )
                    : stats.matchesPlayed == 0
                        ? Center(
                            child: Container(
                              margin: const EdgeInsets.all(24),
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: theme.borderColor),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.analytics_outlined,
                                    size: 44,
                                    color: AppColors.gold,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    l.statisticsEmptyTitle,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: txt,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    l.statisticsEmptySubtitle,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 13, color: sub),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            children: [
                              _buildOverviewGrid(
                                  l, stats, cardBg, txt, sub, theme),
                              const SizedBox(height: 14),
                              _buildScoringBreakdownCard(
                                  l, stats, cardBg, txt, sub, theme),
                              const SizedBox(height: 14),
                              _buildComparisonCard(
                                  l, stats, cardBg, txt, sub, theme),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Text(
                                    l.statisticsRecentMatches,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: txt,
                                    ),
                                  ),
                                  const Spacer(),
                                  for (final f in const [
                                    'all',
                                    'offline',
                                    'online',
                                    '2v2'
                                  ])
                                    Padding(
                                      padding: const EdgeInsets.only(left: 6),
                                      child: ChoiceChip(
                                        label: Text(
                                          f == 'all'
                                              ? l.statsFilterAll
                                              : f == 'offline'
                                                  ? l.statsFilterOffline
                                                  : f == 'online'
                                                      ? l.statsFilterOnline
                                                      : '2v2',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                        selected: _filterMode == f,
                                        selectedColor:
                                            AppColors.goldOpacity(0.28),
                                        onSelected: (_) => setState(() {
                                          _filterMode = f;
                                          _visibleCount = 20;
                                        }),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              for (final rec
                                  in filteredRecords.take(_visibleCount))
                                _buildMatchTile(
                                    l, rec, cardBg, txt, sub, theme),
                              if (filteredRecords.length > _visibleCount)
                                Center(
                                  child: TextButton(
                                    onPressed: () =>
                                        setState(() => _visibleCount += 20),
                                    child: Text(l.statsLoadMore),
                                  ),
                                ),
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewGrid(
    dynamic l,
    PlayerCareerStats stats,
    Color cardBg,
    Color txt,
    Color sub,
    ThemeProvider theme,
  ) {
    final items = [
      (
        l.statsMatchesPlayed,
        '${stats.matchesPlayed}',
        Icons.sports_esports,
        AppColors.gold
      ),
      (
        l.statsWinRate,
        '${stats.winRate.toStringAsFixed(0)}%',
        Icons.trending_up,
        AppColors.success
      ),
      (
        l.statsWinsLossesDraws,
        '${stats.wins}/${stats.losses}/${stats.draws}',
        Icons.emoji_events,
        AppColors.gold
      ),
      (
        l.statsStreaks,
        '${stats.currentWinStreak} (${stats.bestWinStreak})',
        Icons.local_fire_department,
        Colors.orangeAccent
      ),
      (
        l.statsTotalChkobbas,
        '${stats.totalChkobbas}',
        Icons.auto_awesome,
        AppColors.gold
      ),
      (
        l.statsHighScore,
        '${stats.highestMatchScore} (${stats.highestRoundScore})',
        Icons.military_tech,
        AppColors.blueSection
      ),
      (
        l.statsTotalCards,
        '${stats.totalCardsCaptured}',
        Icons.style,
        Colors.tealAccent
      ),
      (
        l.statsPlayTime,
        _formatDuration(stats.totalPlayTimeSeconds),
        Icons.timer_outlined,
        sub
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.5,
      ),
      itemBuilder: (_, i) {
        final it = items[i];
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.borderColor),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(it.$3, size: 18, color: it.$4),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    it.$2,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: txt,
                    ),
                  ),
                ),
              ),
              Text(
                it.$1,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, color: sub),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScoringBreakdownCard(
    dynamic l,
    PlayerCareerStats stats,
    Color cardBg,
    Color txt,
    Color sub,
    ThemeProvider theme,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.statsScoringBreakdownTitle,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold, color: txt),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _chip('${l.categoryCarta}: ${stats.cartaPoints}', txt, sub),
              _chip('${l.categoryDinari}: ${stats.dinariPoints}', txt, sub),
              _chip(
                  '${l.categorySevenDiamonds}: ${stats.elHayaCount}', txt, sub),
              _chip('${l.categoryBermila}: ${stats.bermilaPoints}', txt, sub),
              _chip('${l.categoryChkobba}: ${stats.totalChkobbas}', txt, sub),
              _chip('${l.statsRoundsPlayed}: ${stats.totalRounds}', txt, sub),
              _chip('${l.statsAbandoned}: ${stats.abandonedMatches}', txt, sub),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonCard(
    dynamic l,
    PlayerCareerStats stats,
    Color cardBg,
    Color txt,
    Color sub,
    ThemeProvider theme,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.statsModeComparisonTitle,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold, color: txt),
          ),
          const SizedBox(height: 8),
          _bucketRow(l.statsFilterOffline, stats.offlineStats, txt, sub),
          _bucketRow(l.statsFilterOnline, stats.onlineStats, txt, sub),
          _bucketRow('1v1', stats.mode1v1Stats, txt, sub),
          _bucketRow('2v2', stats.mode2v2Stats, txt, sub),
          for (final entry in stats.aiDifficultyStats.entries)
            _bucketRow('AI ${entry.key}', entry.value, txt, sub),
        ],
      ),
    );
  }

  Widget _bucketRow(
      String title, ModeStatsBucket bucket, Color txt, Color sub) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: TextStyle(fontSize: 12, color: txt)),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '${bucket.wins}W / ${bucket.played}P (${bucket.winRate.toStringAsFixed(0)}%)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: sub,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMatchTile(
    dynamic l,
    MatchResultRecord rec,
    Color cardBg,
    Color txt,
    Color sub,
    ThemeProvider theme,
  ) {
    final badgeColor = rec.isWin
        ? AppColors.success
        : rec.isAbandoned
            ? Colors.amber
            : Colors.redAccent;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 32,
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${rec.outcome.toUpperCase()} • ${rec.mode}${rec.aiDifficulty != null ? " (${rec.aiDifficulty})" : " (Online)"}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: txt,
                  ),
                ),
                Text(
                  'Chkobbas: ${rec.chkobbas} • Cards: ${rec.cardsCaptured}',
                  style: TextStyle(fontSize: 11, color: sub),
                ),
              ],
            ),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '${rec.playerScore} - ${rec.opponentScore}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: AppColors.gold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color txt, Color sub) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.goldOpacity(0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: txt),
      ),
    );
  }
}
