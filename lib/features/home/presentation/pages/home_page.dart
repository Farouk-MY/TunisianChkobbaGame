// lib/features/home/presentation/pages/home_page.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:math' as math;
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/localization/app_directionality.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/services/profile_service.dart';
import '../../../profile/data/services/statistics_service.dart';
import '../../../social/data/social_provider.dart';
import '../../../wallet/data/wallet_provider.dart';
import '../../../game/presentation/pages/game_board_page.dart';
import '../../../game/presentation/widgets/game_setup_dialog.dart';

class ChkobaHomePage extends StatefulWidget {
  const ChkobaHomePage({super.key});

  @override
  State<ChkobaHomePage> createState() => _ChkobaHomePageState();
}

class _ChkobaHomePageState extends State<ChkobaHomePage>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _cardController;
  late AnimationController _sparkleController;
  late AnimationController _pulseController;
  final AudioService _audioService = AudioService();

  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _initAudio();
  }

  void _initAudio() async {
    await _audioService.initialize();
    _audioService.startLobbyMusic();
  }

  void _initAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _cardController = AnimationController(
      duration: const Duration(seconds: 4),
      vsync: this,
    );

    _sparkleController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );

    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );

    _fadeController.forward();
    _cardController.repeat();
    _sparkleController.repeat();
    _pulseController.repeat();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _cardController.dispose();
    _sparkleController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _startQuickGame() async {
    _audioService.playButtonTap();
    final config = await GameSetupDialog.show(context);

    if (config != null && mounted) {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              GameBoardPage(config: config),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.95, end: 1.0).animate(
                  CurvedAnimation(parent: animation, curve: Curves.easeOut),
                ),
                child: child,
              ),
            );
          },
          transitionDuration: const Duration(milliseconds: 400),
        ),
      ).then((_) {
        if (!mounted) return;
        _audioService.enterLobby();
        context.read<StatisticsService>().refresh();
        context.read<WalletProvider>().refresh();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: themeProvider.isRedTheme
                  ? AppColors.primaryGradient
                  : AppColors.whiteGradient,
            ),
            child: Stack(
              children: [
                RepaintBoundary(child: _buildBackground(themeProvider)),
                SafeArea(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: _buildContent(themeProvider),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBackground(ThemeProvider themeProvider) {
    return Stack(
      children: [
        Positioned(
          top: 40,
          left: 30,
          child: AnimatedBuilder(
            animation: _sparkleController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _sparkleController.value * 2 * math.pi,
                child: Icon(
                  Icons.star,
                  color: themeProvider.isRedTheme
                      ? AppColors.goldOpacity(0.3)
                      : AppColors.primaryRedOpacity(0.3),
                  size: 20,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildContent(ThemeProvider themeProvider) {
    return Column(
      children: [
        _buildHeader(themeProvider),
        const SizedBox(height: 8),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gap = constraints.maxWidth < 680 ? 10.0 : 14.0;
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: gap),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 5,
                      child: _buildGameModesSection(themeProvider),
                    ),
                    SizedBox(width: gap),
                    Expanded(
                      flex: 3,
                      child: _buildStatsSection(themeProvider),
                    ),
                    SizedBox(width: gap),
                    Expanded(
                      flex: 2,
                      child: _buildQuickActionsColumn(themeProvider),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildHeader(ThemeProvider themeProvider) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // Logo
          SizedBox(
            width: 60,
            height: 45,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _cardController,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(
                        -12 + 2 * math.sin(_cardController.value * 2 * math.pi),
                        math.sin(_cardController.value * 2 * math.pi + 1),
                      ),
                      child: _buildMiniCard(
                          AppStrings.heartSymbol, AppColors.primaryRed),
                    );
                  },
                ),
                AnimatedBuilder(
                  animation: _cardController,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(
                        12 +
                            2 *
                                math.sin(
                                    _cardController.value * 2 * math.pi + 2),
                        math.sin(_cardController.value * 2 * math.pi + 3),
                      ),
                      child: _buildMiniCard(
                          AppStrings.diamondSymbol, AppColors.gold),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: themeProvider.isRedTheme
                  ? [AppColors.white, AppColors.gold]
                  : [AppColors.primaryRed, AppColors.gold],
            ).createShader(bounds),
            child: Text(
              context.l10n.brandName,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: AppColors.white,
              ),
            ),
          ),

          const Spacer(),

          // Wallet coin pill
          Consumer<WalletProvider>(
            builder: (context, wallet, _) {
              final available = wallet.summary.availableCoins;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  onTap: () {
                    _audioService.playButtonTap();
                    Navigator.pushNamed(context, '/wallet');
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.goldOpacity(0.18),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.goldOpacity(0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.monetization_on_rounded,
                          color: AppColors.gold,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        LtrProtectedText(
                          '$available',
                          style: TextStyle(
                            color: themeProvider.textColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),

          // Friends button
          IconButton(
            tooltip: context.l10n.termFriends,
            onPressed: () {
              _audioService.playButtonTap();
              Navigator.pushNamed(context, '/friends');
            },
            icon: Icon(Icons.group_rounded, color: themeProvider.textColor),
          ),

          // Notifications bell with unread badge
          Consumer<SocialProvider>(
            builder: (context, social, _) {
              final unread = social.unreadNotificationCount;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    tooltip: context.l10n.termNotifications,
                    onPressed: () {
                      _audioService.playButtonTap();
                      Navigator.pushNamed(context, '/notifications');
                    },
                    icon: Icon(
                      Icons.notifications_rounded,
                      color: themeProvider.textColor,
                    ),
                  ),
                  if (unread > 0)
                    PositionedDirectional(
                      top: 6,
                      end: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          unread > 9 ? '9+' : '$unread',
                          style: const TextStyle(
                            color: AppColors.darkRed,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),

          // Theme Toggle
          IconButton(
            onPressed: () => themeProvider.toggleTheme(),
            icon: Icon(
              themeProvider.themeIconAlt,
              color: themeProvider.textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniCard(String symbol, Color color) {
    return Container(
      width: 22,
      height: 32,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(
            color: AppColors.blackOpacity(0.2),
            offset: const Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Center(
        child: Text(
          symbol,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ),
    );
  }

  Widget _buildGameModesSection(ThemeProvider themeProvider) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: themeProvider.isRedTheme
              ? [AppColors.whiteOpacity(0.15), AppColors.whiteOpacity(0.05)]
              : [AppColors.white, AppColors.grey50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: themeProvider.borderColor),
        boxShadow: themeProvider.isRedTheme
            ? null
            : [
                BoxShadow(
                  color: AppColors.grey300.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.games,
                color: themeProvider.accentColor,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                context.l10n.homeGameModes,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: themeProvider.textColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 8.0;
                final itemWidth = (constraints.maxWidth - spacing) / 2;
                final itemHeight =
                    ((constraints.maxHeight - spacing) / 2).clamp(48.0, 220.0);
                final ratio = (itemWidth / itemHeight).clamp(1.1, 4.2);

                return GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: spacing,
                  crossAxisSpacing: spacing,
                  childAspectRatio: ratio,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    RepaintBoundary(
                      child: _buildGameModeCard(
                        context.l10n.homeQuickPlayTitle,
                        context.l10n.homeQuickPlaySubtitle,
                        Icons.flash_on,
                        _startQuickGame,
                        themeProvider,
                        isPrimary: true,
                      ),
                    ),
                    _buildGameModeCard(
                      context.l10n.homeMultiplayerTitle,
                      context.l10n.homeMultiplayerSubtitle,
                      Icons.people,
                      () => Navigator.pushNamed(context, '/lobby'),
                      themeProvider,
                    ),
                    _buildGameModeCard(
                      context.l10n.homeTutorialTitle,
                      context.l10n.homeTutorialSubtitle,
                      Icons.school,
                      () => Navigator.pushNamed(context, '/tutorial'),
                      themeProvider,
                    ),
                    _buildGameModeCard(
                      context.l10n.homeRulesTitle,
                      context.l10n.homeRulesSubtitle,
                      Icons.menu_book_rounded,
                      () => Navigator.pushNamed(context, '/rules'),
                      themeProvider,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameModeCard(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback onTap,
    ThemeProvider themeProvider, {
    bool isPrimary = false,
    bool isComingSoon = false,
  }) {
    return AnimatedBuilder(
      animation: isPrimary ? _pulseController : _fadeController,
      builder: (context, child) {
        final scale = isPrimary
            ? 1 + 0.02 * math.sin(_pulseController.value * 2 * math.pi)
            : 1.0;

        return Transform.scale(
          scale: scale,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  gradient: isPrimary
                      ? AppColors.goldGradient
                      : LinearGradient(
                          colors: themeProvider.isRedTheme
                              ? [
                                  AppColors.whiteOpacity(0.15),
                                  AppColors.whiteOpacity(0.05)
                                ]
                              : [AppColors.white, AppColors.grey50],
                        ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isPrimary
                        ? AppColors.whiteOpacity(0.3)
                        : themeProvider.borderColor,
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: 18,
                            color: isPrimary
                                ? AppColors.darkRed
                                : isComingSoon
                                    ? themeProvider.secondaryTextColor
                                    : themeProvider.accentColor,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isPrimary
                                  ? AppColors.darkRed
                                  : themeProvider.textColor,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 9,
                              color: isPrimary
                                  ? AppColors.darkRed.withOpacity(0.8)
                                  : themeProvider.secondaryTextColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (isComingSoon)
                      PositionedDirectional(
                        top: 4,
                        end: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.gold,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            context.l10n.homeComingSoon,
                            style: const TextStyle(
                              fontSize: 7,
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkRed,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatsSection(ThemeProvider themeProvider) {
    final l10n = context.l10n;
    return Consumer2<ProfileService, StatisticsService>(
      builder: (context, profile, statsService, _) {
        final stats = statsService.stats;
        final matches =
            stats.matchesPlayed > 0 ? stats.matchesPlayed : profile.gamesPlayed;
        final wins = stats.matchesPlayed > 0 ? stats.wins : profile.gamesWon;
        final chkobbas = stats.matchesPlayed > 0
            ? stats.totalChkobbas
            : profile.totalChkobbas;
        final bestScore = stats.highestRoundScore;
        return GestureDetector(
          onTap: () => Navigator.pushNamed(context, '/profile'),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: themeProvider.isRedTheme
                    ? [
                        AppColors.whiteOpacity(0.1),
                        AppColors.whiteOpacity(0.05)
                      ]
                    : [AppColors.white, AppColors.grey50],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: themeProvider.borderColor),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(Icons.person,
                          color: AppColors.orangeSection, size: 16),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          l10n.homeMyProfile,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: themeProvider.textColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Spacer(),
                      Icon(Icons.chevron_right,
                          color: themeProvider.secondaryTextColor, size: 16),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: CircleAvatar(
                      radius: 25,
                      backgroundColor: AppColors.gold,
                      backgroundImage: profile.avatarUrl != null
                          ? NetworkImage(profile.avatarUrl!)
                          : null,
                      child: profile.avatarUrl == null
                          ? LtrProtectedText(
                              profile.initials,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkRed,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      profile.displayName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: themeProvider.textColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        l10n.homeEloLevelBadge(
                            profile.eloRating, profile.level),
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkRed,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildStatItem(l10n.homeStatMatches, '$matches', Icons.games,
                      themeProvider),
                  const SizedBox(height: 4),
                  _buildStatItem(
                      l10n.homeStatWins, '$wins', Icons.star, themeProvider),
                  const SizedBox(height: 4),
                  _buildStatItem(l10n.homeStatBest, '$bestScore',
                      Icons.emoji_events, themeProvider),
                  const SizedBox(height: 4),
                  _buildStatItem(l10n.homeStatChkobbas, '$chkobbas',
                      Icons.auto_awesome, themeProvider),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatItem(
      String label, String value, IconData icon, ThemeProvider themeProvider) {
    return Row(
      children: [
        Icon(icon, color: AppColors.orangeSection, size: 14),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: themeProvider.secondaryTextColor,
              fontSize: 11,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: themeProvider.textColor,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionsColumn(ThemeProvider themeProvider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: themeProvider.isRedTheme
              ? [AppColors.whiteOpacity(0.1), AppColors.whiteOpacity(0.05)]
              : [AppColors.white, AppColors.grey50],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: themeProvider.borderColor),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildQuickActionButton(
                    Icons.bar_chart_rounded,
                    context.l10n.termStatistics,
                    themeProvider,
                    () => Navigator.pushNamed(context, '/statistics'),
                  ),
                  _buildQuickActionButton(
                    Icons.emoji_events,
                    context.l10n.homeActionLeaderboard,
                    themeProvider,
                    () => Navigator.pushNamed(context, '/leaderboard'),
                  ),
                  _buildQuickActionButton(
                    Icons.history,
                    context.l10n.homeActionHistory,
                    themeProvider,
                    () => Navigator.pushNamed(context, '/history'),
                  ),
                  _buildQuickActionButton(
                    Icons.settings,
                    context.l10n.homeActionSettings,
                    themeProvider,
                    () => Navigator.pushNamed(context, '/settings'),
                  ),
                  _buildQuickActionButton(
                    Icons.help_outline,
                    context.l10n.homeActionHelp,
                    themeProvider,
                    () => Navigator.pushNamed(context, '/rules'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickActionButton(
    IconData icon,
    String label,
    ThemeProvider themeProvider,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: themeProvider.accentColor,
              size: 22,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: themeProvider.textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
