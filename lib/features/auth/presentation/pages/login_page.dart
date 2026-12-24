// lib/features/auth/presentation/pages/login_page.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:math' as math;
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/services/auth_service.dart';
import '../../../profile/data/services/statistics_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _cardController;
  late AnimationController _shimmerController;

  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  bool _isLoading = false;
  String _loadingProvider = '';

  @override
  void initState() {
    super.initState();
    _initAnimations();
  }

  void _initAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _cardController = AnimationController(
      duration: const Duration(seconds: 4),
      vsync: this,
    );

    _shimmerController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    ));

    _fadeController.forward();
    _cardController.repeat();
    _shimmerController.repeat();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _cardController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  Future<void> _handleSocialLogin(String provider) async {
    debugPrint('[LoginPage] _handleSocialLogin: $provider');
    if (_isLoading) {
      debugPrint('[LoginPage] Already loading, ignoring click.');
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingProvider = provider;
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final statsService = context.read<StatisticsService>();
      final wasAnonymous = authService.isAnonymous;
      final response = await authService.signInWithGoogle();
      if (wasAnonymous && response.user != null) {
        await statsService.migrateGuestToAccount(response.user!.id);
      }

      if (mounted) {
        Navigator.pushReplacementNamed(context, '/home');
      }
    } on GoogleAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadingProvider = '';
      });

      if (e.type == GoogleAuthFailureType.cancelled) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(context.l10n.loginGoogleCancelled),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        return;
      }

      final l10n = context.l10n;
      final localizedMsg = switch (e.type) {
        GoogleAuthFailureType.developerConfig => l10n.authErrDeveloperConfig,
        GoogleAuthFailureType.networkOrSupabase => l10n.authErrNetwork,
        GoogleAuthFailureType.playServicesUnavailable =>
          l10n.authErrPlayServices,
        _ => e.userMessage,
      };

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(localizedMsg),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
    } catch (e, stack) {
      debugPrint('[LoginPage] Auth error: $e');
      debugPrint(stack.toString());
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingProvider = '';
        });
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                context.l10n.loginConnectionError(
                  e.toString().split(']').last.trim(),
                ),
              ),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    }
  }

  Future<void> _handleGuestLogin() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _loadingProvider = 'guest';
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      await authService.signInAnonymous();

      if (mounted) {
        Navigator.pushReplacementNamed(context, '/home');
      }
    } catch (e) {
      // If Supabase fails (no internet, etc.), navigate anyway for offline play
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/home');
      }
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
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: _buildContent(themeProvider),
                    ),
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
          top: 60,
          left: 50,
          child: AnimatedBuilder(
            animation: _shimmerController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _shimmerController.value * 2 * math.pi,
                child: Icon(
                  Icons.star,
                  color: themeProvider.isRedTheme
                      ? AppColors.goldOpacity(0.4)
                      : AppColors.primaryRedOpacity(0.4),
                  size: 25,
                ),
              );
            },
          ),
        ),
        Positioned(
          top: 80,
          right: 100,
          child: AnimatedBuilder(
            animation: _cardController,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(
                  3 * math.sin(_cardController.value * 2 * math.pi),
                  6 * math.sin(_cardController.value * 2 * math.pi + 1),
                ),
                child: Container(
                  width: 24,
                  height: 34,
                  decoration: BoxDecoration(
                    color: themeProvider.isRedTheme
                        ? AppColors.whiteOpacity(0.12)
                        : AppColors.white,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: themeProvider.isRedTheme
                          ? AppColors.goldOpacity(0.3)
                          : AppColors.primaryRedOpacity(0.3),
                    ),
                  ),
                  child: const Center(
                    child: Text(
                      AppStrings.heartSymbol,
                      style: TextStyle(
                        color: AppColors.primaryRed,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildContent(ThemeProvider themeProvider) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 400;
        final isNarrowWidth = constraints.maxWidth < 540;
        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 20 : 32,
              vertical: compact ? 12 : 20,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: isNarrowWidth
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildLogo(themeProvider),
                        const SizedBox(height: 24),
                        _buildLoginCard(themeProvider, compact: compact),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 2,
                          child: _buildLogo(themeProvider),
                        ),
                        SizedBox(width: compact ? 24 : 40),
                        Expanded(
                          flex: 3,
                          child:
                              _buildLoginCard(themeProvider, compact: compact),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLogo(ThemeProvider themeProvider) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 80,
          height: 60,
          child: Stack(
            alignment: Alignment.center,
            children: [
              _buildMiniCard(
                  AppStrings.heartSymbol, AppColors.primaryRed, -10, 0),
              _buildMiniCard(AppStrings.diamondSymbol, AppColors.gold, 10, 2),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            colors: themeProvider.isRedTheme
                ? [AppColors.white, AppColors.gold]
                : [AppColors.primaryRed, AppColors.gold],
          ).createShader(bounds),
          child: Text(
            l10n.brandName,
            style: const TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.w900,
              color: AppColors.white,
              letterSpacing: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: themeProvider.isRedTheme
                ? AppColors.goldOpacity(0.15)
                : AppColors.primaryRedOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: themeProvider.isRedTheme
                  ? AppColors.goldOpacity(0.3)
                  : AppColors.primaryRedOpacity(0.3),
            ),
          ),
          child: Text(
            l10n.traditionalGameBadge,
            style: TextStyle(
              fontSize: 11,
              color: themeProvider.accentColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniCard(
      String symbol, Color color, double offsetX, double animOffset) {
    return AnimatedBuilder(
      animation: _cardController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(
            offsetX +
                2 * math.sin(_cardController.value * 2 * math.pi + animOffset),
            2 * math.sin(_cardController.value * 2 * math.pi + animOffset + 1),
          ),
          child: Container(
            width: 28,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(5),
              boxShadow: [
                BoxShadow(
                  color: AppColors.blackOpacity(0.2),
                  offset: const Offset(0, 2),
                  blurRadius: 6,
                ),
              ],
            ),
            child: Center(
              child: Text(
                symbol,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoginCard(ThemeProvider themeProvider, {bool compact = false}) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 22 : 30,
        vertical: compact ? 18 : 26,
      ),
      decoration: BoxDecoration(
        color: themeProvider.isRedTheme
            ? AppColors.whiteOpacity(0.1)
            : AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: themeProvider.borderColor,
        ),
        boxShadow: [
          BoxShadow(
            color: themeProvider.shadowColor,
            offset: const Offset(0, 8),
            blurRadius: 32,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSocialButton(
            context.l10n.loginContinueGoogle,
            Icons.g_mobiledata,
            AppColors.white,
            themeProvider,
            isGoogle: true,
          ),
          SizedBox(height: compact ? 10 : 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed:
                  _isLoading ? null : () => _showEmailAuthSheet(themeProvider),
              style: OutlinedButton.styleFrom(
                foregroundColor: themeProvider.textColor,
                side: BorderSide(color: themeProvider.borderColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.email_outlined, size: 20),
              label: Text(
                context.l10n.loginWithEmailButton,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          SizedBox(height: compact ? 12 : 16),
          _buildDivider(themeProvider),
          SizedBox(height: compact ? 12 : 16),
          _buildGuestButton(themeProvider),
          SizedBox(height: compact ? 12 : 18),
          _buildFooter(themeProvider),
        ],
      ),
    );
  }

  Widget _buildSocialButton(
      String label, IconData icon, Color bgColor, ThemeProvider themeProvider,
      {bool isGoogle = false}) {
    final isLoadingThis = _isLoading && _loadingProvider == label;

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : () => _handleSocialLogin(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: isGoogle ? AppColors.grey900 : AppColors.white,
          elevation: isGoogle ? 0 : 2,
          side: isGoogle ? const BorderSide(color: AppColors.grey300) : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: isLoadingThis
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, size: 24),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildDivider(ThemeProvider themeProvider) {
    return Row(
      children: [
        Expanded(child: Divider(color: themeProvider.dividerColor)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            context.l10n.loginOr,
            style: TextStyle(
              color: themeProvider.secondaryTextColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(child: Divider(color: themeProvider.dividerColor)),
      ],
    );
  }

  Widget _buildGuestButton(ThemeProvider themeProvider) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: TextButton(
        onPressed: _isLoading ? null : _handleGuestLogin,
        style: TextButton.styleFrom(
          foregroundColor: themeProvider.accentColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          context.l10n.loginContinueGuest,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(ThemeProvider themeProvider) {
    final l10n = context.l10n;
    return Text.rich(
      TextSpan(
        text: l10n.loginByContinuing,
        style: TextStyle(
          color: themeProvider.secondaryTextColor,
          fontSize: 11,
        ),
        children: [
          TextSpan(
            text: ' ${l10n.loginTerms}',
            style: TextStyle(
              color: themeProvider.accentColor,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
          TextSpan(text: l10n.loginAnd),
          TextSpan(
            text: l10n.loginPrivacy,
            style: TextStyle(
              color: themeProvider.accentColor,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }

  Future<void> _showEmailAuthSheet(ThemeProvider themeProvider) async {
    final l10n = context.l10n;
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    var isSignUp = false;
    var submitting = false;
    String? errorMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          themeProvider.isRedTheme ? const Color(0xFF2B0A10) : AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                20,
                24,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isSignUp ? l10n.loginRegisterTitle : l10n.loginEmailTitle,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: themeProvider.textColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (isSignUp) ...[
                      TextField(
                        controller: nameCtrl,
                        style: TextStyle(color: themeProvider.textColor),
                        decoration: InputDecoration(
                          labelText: l10n.loginDisplayNameHint,
                          prefixIcon: const Icon(Icons.person_outline),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      style: TextStyle(color: themeProvider.textColor),
                      decoration: InputDecoration(
                        labelText: l10n.loginEmailHint,
                        prefixIcon: const Icon(Icons.email_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: passCtrl,
                      obscureText: true,
                      style: TextStyle(color: themeProvider.textColor),
                      decoration: InputDecoration(
                        labelText: l10n.loginPasswordHint,
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorMsg!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              final email = emailCtrl.text.trim();
                              final pass = passCtrl.text;
                              final name = nameCtrl.text.trim();
                              if (!email.contains('@') || pass.length < 6) {
                                setSheetState(() {
                                  errorMsg = l10n.authErrInvalidCredentials;
                                });
                                return;
                              }
                              setSheetState(() {
                                submitting = true;
                                errorMsg = null;
                              });
                              try {
                                final auth = context.read<AuthService>();
                                final stats = context.read<StatisticsService>();
                                final wasAnonymous = auth.isAnonymous;
                                final res = isSignUp
                                    ? await auth.signUpWithEmail(
                                        email: email,
                                        password: pass,
                                        displayName:
                                            name.isEmpty ? 'Player' : name,
                                      )
                                    : await auth.signInWithEmail(
                                        email: email,
                                        password: pass,
                                      );
                                if (wasAnonymous && res.user != null) {
                                  await stats
                                      .migrateGuestToAccount(res.user!.id);
                                }
                                if (sheetCtx.mounted) {
                                  Navigator.pop(sheetCtx);
                                }
                                if (mounted) {
                                  Navigator.pushReplacementNamed(
                                      context, '/home');
                                }
                              } catch (e) {
                                final msg = e.toString().toLowerCase();
                                setSheetState(() {
                                  submitting = false;
                                  errorMsg = msg.contains('network') ||
                                          msg.contains('socket')
                                      ? l10n.authErrNetwork
                                      : l10n.authErrInvalidCredentials;
                                });
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.darkRed,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              isSignUp
                                  ? l10n.loginSubmitSignUp
                                  : l10n.loginSubmitSignIn,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: submitting
                          ? null
                          : () => setSheetState(() {
                                isSignUp = !isSignUp;
                                errorMsg = null;
                              }),
                      child: Text(
                        isSignUp
                            ? l10n.loginSwitchToSignIn
                            : l10n.loginSwitchToSignUp,
                        style: TextStyle(color: themeProvider.accentColor),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    emailCtrl.dispose();
    passCtrl.dispose();
    nameCtrl.dispose();
  }
}
