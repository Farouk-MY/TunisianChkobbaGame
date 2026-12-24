// lib/features/splash/presentation/pages/splash_page.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/constants/app_durations.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/services/profile_service.dart';
import 'dart:math' as math;

class SplashPage extends StatefulWidget {
  final bool enableNavigation;

  const SplashPage({
    super.key,
    this.enableNavigation = true,
  });

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _cardController;
  late AnimationController _progressController;
  late AnimationController _sparkleController;

  late Animation<double> _fadeAnimation;

  Timer? _navTimer;

  int _currentMessageIndex = 0;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startAnimations();
    _initAudio();
  }

  void _initAudio() async {
    final audioService = AudioService();
    await audioService.initialize();
    if (!mounted) return;
    audioService.startLobbyMusic();
  }

  void _initAnimations() {
    _fadeController = AnimationController(
      duration: AppDurations.slower,
      vsync: this,
    );

    _cardController = AnimationController(
      duration: AppDurations.veryLong,
      vsync: this,
    );

    _progressController = AnimationController(
      duration: AppDurations.extraLong,
      vsync: this,
    );

    _sparkleController = AnimationController(
      duration: AppDurations.long,
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
  }

  void _startAnimations() {
    _fadeController.forward();
    _cardController.repeat();
    _sparkleController.repeat();

    _progressController.addListener(_onProgressChanged);
    _progressController.forward().then((_) {
      if (mounted && widget.enableNavigation) {
        _navigateToLogin();
      }
    });
  }

  void _onProgressChanged() {
    if (_progressController.value > 0.3 && _currentMessageIndex == 0) {
      setState(() {
        _currentMessageIndex = 1;
      });
    } else if (_progressController.value > 0.7 && _currentMessageIndex == 1) {
      setState(() {
        _currentMessageIndex = 2;
      });
    }
  }

  void _navigateToLogin() {
    _navTimer?.cancel();
    _navTimer = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted || !widget.enableNavigation) return;

      // 1. Check if there is an active Supabase session (persisted between app launches)
      final session = SupabaseService.auth.currentSession;
      if (session != null) {
        // Already signed in — load profile cache then go home
        final profile = context.read<ProfileService>();
        if (!profile.loaded) {
          await profile.load(session.user.id);
        }
        if (mounted) Navigator.pushReplacementNamed(context, '/home');
        return;
      }

      // 2. No session — check internet (web-safe Supabase ping) and go to login
      bool hasInternet = false;
      try {
        await SupabaseService.client
            .from('economy_config')
            .select('key')
            .limit(1)
            .timeout(const Duration(seconds: 3));
        hasInternet = true;
      } catch (_) {
        hasInternet = false;
      }
      if (!mounted) return;
      if (hasInternet) {
        Navigator.pushReplacementNamed(context, '/login');
      } else {
        Navigator.pushReplacementNamed(context, '/home');
      }
    });
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _navTimer = null;
    _fadeController.dispose();
    _cardController.dispose();
    _progressController.dispose();
    _sparkleController.dispose();
    super.dispose();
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
        _buildSparkle(themeProvider, top: 60, left: 50, size: 25),
        _buildSparkle(themeProvider, top: 100, right: 70, size: 20),
        _buildSparkle(themeProvider, bottom: 80, left: 80, size: 18),
      ],
    );
  }

  Widget _buildSparkle(ThemeProvider themeProvider,
      {double? top,
      double? bottom,
      double? left,
      double? right,
      required double size}) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: AnimatedBuilder(
        animation: _sparkleController,
        builder: (context, child) {
          return Transform.rotate(
            angle: _sparkleController.value * 2 * math.pi,
            child: Icon(
              Icons.star,
              color: themeProvider.isRedTheme
                  ? AppColors.goldOpacity(0.4)
                  : AppColors.primaryRedOpacity(0.4),
              size: size,
            ),
          );
        },
      ),
    );
  }

  Widget _buildContent(ThemeProvider themeProvider) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactWidth = constraints.maxWidth < 540;
        final isShort = constraints.maxHeight < 380;

        if (isCompactWidth) {
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildAnimatedCards(themeProvider),
                  const SizedBox(height: 24),
                  _buildTextContent(themeProvider, centered: true),
                ],
              ),
            ),
          );
        }

        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildAnimatedCards(themeProvider),
                  SizedBox(width: isShort ? 36 : 56),
                  _buildTextContent(themeProvider, centered: false),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnimatedCards(ThemeProvider themeProvider) {
    return SizedBox(
      width: 140,
      height: 180,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _buildCard(themeProvider, isBack: true, offset: 0, rotation: -12),
          _buildCard(themeProvider,
              symbol: AppStrings.diamondSymbol,
              color: AppColors.primaryRed,
              offset: 1,
              rotation: -4),
          _buildCard(themeProvider,
              symbol: AppStrings.heartSymbol,
              color: AppColors.primaryRed,
              offset: 2,
              rotation: 4),
        ],
      ),
    );
  }

  Widget _buildCard(ThemeProvider themeProvider,
      {String? symbol,
      Color? color,
      bool isBack = false,
      required double offset,
      required double rotation}) {
    return AnimatedBuilder(
      animation: _cardController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(
            rotation +
                2 * math.sin(_cardController.value * 2 * math.pi + offset),
            3 * math.sin(_cardController.value * 2 * math.pi + offset + 1),
          ),
          child: Transform.rotate(
            angle: (rotation * 0.01) +
                0.03 * math.sin(_cardController.value * 2 * math.pi + offset),
            child: Container(
              width: 85,
              height: 130,
              decoration: BoxDecoration(
                color: isBack ? AppColors.grey100 : AppColors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.blackOpacity(0.25),
                    offset: const Offset(0, 6),
                    blurRadius: 12,
                  ),
                ],
                border: Border.all(
                  color: isBack ? AppColors.grey300 : AppColors.grey200,
                  width: 1,
                ),
              ),
              child: isBack
                  ? null
                  : Center(
                      child: Text(
                        symbol ?? '',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: color ?? AppColors.black,
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTextContent(
    ThemeProvider themeProvider, {
    bool centered = false,
  }) {
    final l10n = context.l10n;
    final currentLoadingText = switch (_currentMessageIndex) {
      0 => l10n.loadingShufflingCards,
      1 => l10n.loadingPreparingTable,
      _ => l10n.loadingWelcome,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            colors: themeProvider.isRedTheme
                ? [AppColors.white, AppColors.gold]
                : [AppColors.primaryRed, AppColors.gold],
          ).createShader(bounds),
          child: Text(
            l10n.brandName,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              fontSize: centered ? 46 : 56,
              fontWeight: FontWeight.bold,
              color: AppColors.white,
              shadows: [
                Shadow(
                  offset: const Offset(2, 2),
                  blurRadius: 8,
                  color: themeProvider.isRedTheme
                      ? Colors.black54
                      : Colors.grey.withAlpha(128),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.traditionalGameBadge,
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            fontSize: 16,
            color: themeProvider.isRedTheme
                ? AppColors.gold
                : AppColors.primaryRed,
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: centered ? 28 : 40),
        _buildProgressBar(themeProvider),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: AppDurations.quick,
          child: Text(
            currentLoadingText,
            key: ValueKey(currentLoadingText),
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              color: themeProvider.textColor,
              fontSize: 15,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressBar(ThemeProvider themeProvider) {
    return Container(
      width: 200,
      height: 6,
      decoration: BoxDecoration(
        color: themeProvider.isRedTheme
            ? AppColors.whiteOpacity(0.2)
            : AppColors.grey300,
        borderRadius: BorderRadius.circular(3),
      ),
      child: AnimatedBuilder(
        animation: _progressController,
        builder: (context, child) {
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              width: 200 * _progressController.value,
              height: 6,
              decoration: BoxDecoration(
                gradient: themeProvider.isRedTheme
                    ? AppColors.goldGradient
                    : AppColors.redToWhiteGradient,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          );
        },
      ),
    );
  }
}
