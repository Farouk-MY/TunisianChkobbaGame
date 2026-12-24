// lib/features/game/presentation/widgets/game_setup_dialog.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/constants/game_constants.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/services/app_settings_provider.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/services/profile_service.dart';
import '../../../../core/theme/theme_provider.dart';

/// Game configuration result from the Nouvelle Partie setup screen.
class GameConfig {
  final int playerCount;
  final int targetScore;
  final String aiDifficulty;
  final String playerName;
  final bool isTeamMode;
  final int turnTimeoutSeconds;

  const GameConfig({
    required this.playerCount,
    required this.targetScore,
    required this.aiDifficulty,
    required this.playerName,
    required this.isTeamMode,
    this.turnTimeoutSeconds = GameConstants.turnTimeout,
  });
}

class GameSetupDialog extends StatelessWidget {
  const GameSetupDialog({super.key});

  /// Opens the full-screen themed Nouvelle Partie screen edge-to-edge.
  static Future<GameConfig?> show(BuildContext context) {
    return Navigator.of(context).push<GameConfig>(
      PageRouteBuilder<GameConfig>(
        pageBuilder: (_, __, ___) => const _GameSetupScreen(),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: const Duration(milliseconds: 180),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => const _GameSetupScreen();
}

class _DifficultyOption {
  final String id;
  final String emoji;
  final String label;
  final String tag;
  final String description;

  const _DifficultyOption({
    required this.id,
    required this.emoji,
    required this.label,
    required this.tag,
    required this.description,
  });
}

class _TimerOption {
  final int seconds;
  final String label;
  final String subLabel;

  const _TimerOption({
    required this.seconds,
    required this.label,
    required this.subLabel,
  });
}

class _GameSetupScreen extends StatefulWidget {
  const _GameSetupScreen();

  @override
  State<_GameSetupScreen> createState() => _GameSetupScreenState();
}

class _GameSetupScreenState extends State<_GameSetupScreen> {
  static const List<int> _scores = GameConstants.availableTargetScores;

  static const List<_DifficultyOption> _difficulties = [
    _DifficultyOption(
      id: GameConstants.aiEasy,
      emoji: '🌿',
      label: 'Facile',
      tag: 'Détente',
      description: 'Captures simples et jeu accessible pour s\'entraîner.',
    ),
    _DifficultyOption(
      id: GameConstants.aiMedium,
      emoji: '⚔️',
      label: 'Moyen',
      tag: 'LiteRT IA',
      description: 'IA neuronale équilibrée pour des duels compétitifs.',
    ),
    _DifficultyOption(
      id: GameConstants.aiHard,
      emoji: '🔥',
      label: 'Pro',
      tag: 'Tactique',
      description: 'IA LiteRT + anticipation des réponses adverses.',
    ),
    _DifficultyOption(
      id: GameConstants.aiExpert,
      emoji: '👑',
      label: 'Expert',
      tag: 'Maître',
      description: 'Priorité Bermila, Dinari & contrôle du plateau.',
    ),
  ];

  static const List<_TimerOption> _timers = [
    _TimerOption(seconds: 0, label: 'Sans', subLabel: 'Illimité'),
    _TimerOption(seconds: 30, label: '30s', subLabel: 'Rapide'),
    _TimerOption(seconds: 45, label: '45s', subLabel: 'Standard'),
    _TimerOption(seconds: 60, label: '60s', subLabel: 'Confort'),
  ];

  static const String _prefNameKey = 'player_name';
  static const String _prefScoreKey = 'setup_target_score';
  static const String _prefDiffKey = 'setup_ai_difficulty';
  static const String _prefTimerKey = 'setup_turn_timer';
  static const String _prefTeamModeKey = 'setup_team_mode';

  int _score = GameConstants.defaultTargetScore;
  String _difficulty = GameConstants.aiMedium;
  int _turnTimeoutSeconds = GameConstants.turnTimeout;
  bool _isTeamMode = false;
  final TextEditingController _nameCtrl = TextEditingController(text: 'Joueur');
  final AudioService _audio = AudioService();

  @override
  void initState() {
    super.initState();
    _loadSavedPrefs();
  }

  String? _readProfileDisplayName() {
    try {
      final profile = Provider.of<ProfileService>(context, listen: false);
      final name = profile.displayName.trim();
      if (name.isNotEmpty && name != 'Joueur') {
        return name;
      }
    } catch (_) {
      // Isolated tests may mount GameSetupDialog without ProfileService.
    }
    return null;
  }

  Future<void> _loadSavedPrefs() async {
    final profileName = _readProfileDisplayName();
    try {
      final appSettings = context.read<AppSettingsProvider>();
      _difficulty = appSettings.defaultAiDifficulty;
      _turnTimeoutSeconds = appSettings.effectiveTimeoutSeconds;
    } catch (_) {
      // Isolated widget tests may mount without AppSettingsProvider.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final savedName = prefs.getString(_prefNameKey);
      final savedScore = prefs.getInt(_prefScoreKey);
      final savedDiff = prefs.getString(_prefDiffKey);
      final savedTimer = prefs.getInt(_prefTimerKey);
      final savedTeam = prefs.getBool(_prefTeamModeKey);

      setState(() {
        if (savedName != null &&
            savedName.trim().isNotEmpty &&
            savedName.trim() != 'Joueur') {
          _nameCtrl.text = savedName.trim();
        } else if (profileName != null) {
          _nameCtrl.text = profileName;
        }
        if (savedScore != null && _scores.contains(savedScore)) {
          _score = savedScore;
        }
        if (savedDiff != null && _difficulties.any((d) => d.id == savedDiff)) {
          _difficulty = savedDiff;
        }
        if (savedTimer != null && _timers.any((t) => t.seconds == savedTimer)) {
          _turnTimeoutSeconds = savedTimer;
        }
        if (savedTeam != null) {
          _isTeamMode = savedTeam;
        }
      });
    } catch (_) {
      if (mounted && profileName != null) {
        setState(() => _nameCtrl.text = profileName);
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _tap() => _audio.playButtonTap();

  Future<void> _start() async {
    _tap();
    final trimmed = _nameCtrl.text.trim();
    final playerName = trimmed.isEmpty ? 'Joueur' : trimmed;

    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setString(_prefNameKey, playerName),
        prefs.setInt(_prefScoreKey, _score),
        prefs.setString(_prefDiffKey, _difficulty),
        prefs.setInt(_prefTimerKey, _turnTimeoutSeconds),
        prefs.setBool(_prefTeamModeKey, _isTeamMode),
      ]);
    } catch (_) {}

    if (!mounted) return;
    Navigator.pop(
      context,
      GameConfig(
        playerCount: _isTeamMode ? 4 : 2,
        targetScore: _score,
        aiDifficulty: _difficulty,
        playerName: playerName,
        isTeamMode: _isTeamMode,
        turnTimeoutSeconds: _turnTimeoutSeconds,
      ),
    );
  }

  String _localizedDiffLabel(BuildContext context, String id) {
    final l10n = context.l10n;
    switch (id) {
      case GameConstants.aiEasy:
        return l10n.settingsDifficultyEasy;
      case GameConstants.aiMedium:
        return l10n.settingsDifficultyMedium;
      case GameConstants.aiHard:
        return l10n.settingsDifficultyHard;
      case GameConstants.aiExpert:
        return l10n.settingsDifficultyExpert;
      default:
        return id;
    }
  }

  _DifficultyOption get _selectedDifficulty =>
      _difficulties.firstWhere((d) => d.id == _difficulty);

  String _timerBadgeTextFor(BuildContext context) => _turnTimeoutSeconds == 0
      ? context.l10n.setupTimerOff
      : context.l10n.settingsTimerSeconds(_turnTimeoutSeconds);

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final isRed = theme.isRedTheme;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Container(
        decoration: BoxDecoration(
          gradient: isRed ? AppColors.primaryGradient : AppColors.whiteGradient,
        ),
        child: Stack(
          children: [
            RepaintBoundary(child: _buildBackgroundAccents(isRed)),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compactH = constraints.maxHeight < 370;
                  final horizontalPad =
                      constraints.maxWidth < 680 ? 12.0 : 20.0;
                  final twoColumns = constraints.maxWidth >= 560;
                  final needsScroll =
                      !twoColumns || constraints.maxHeight < 325;

                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      compactH ? 6 : 10,
                      horizontalPad,
                      compactH ? 8 : 12,
                    ),
                    child: Column(
                      children: [
                        _buildTopBar(theme, isRed, compactH),
                        SizedBox(height: compactH ? 6 : 10),
                        Expanded(
                          child: needsScroll
                              ? SingleChildScrollView(
                                  child: _buildDashboard(
                                    isRed: isRed,
                                    twoColumns: twoColumns,
                                    compactH: compactH,
                                    fillHeight: false,
                                  ),
                                )
                              : _buildDashboard(
                                  isRed: isRed,
                                  twoColumns: twoColumns,
                                  compactH: compactH,
                                  fillHeight: true,
                                ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackgroundAccents(bool isRed) {
    final symbolColor =
        isRed ? Colors.white.withAlpha(18) : AppColors.primaryRed.withAlpha(16);
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: 28,
            right: 48,
            child: Text(
              AppStrings.diamondSymbol,
              style: TextStyle(fontSize: 42, color: symbolColor),
            ),
          ),
          Positioned(
            bottom: 18,
            left: 32,
            child: Text(
              AppStrings.heartSymbol,
              style: TextStyle(fontSize: 46, color: symbolColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(ThemeProvider theme, bool isRed, bool compact) {
    final titleColor = isRed ? AppColors.white : AppColors.grey900;
    final accent = isRed ? AppColors.gold : AppColors.primaryRed;
    final pillBg = isRed ? Colors.white.withAlpha(24) : AppColors.white;
    final pillBorder =
        isRed ? Colors.white.withAlpha(65) : AppColors.primaryRed.withAlpha(45);

    return Row(
      children: [
        _IconCircleButton(
          key: const ValueKey('setup_back_button'),
          icon: Icons.arrow_back_ios_new_rounded,
          color: titleColor,
          background: pillBg,
          borderColor: pillBorder,
          onTap: () {
            _tap();
            Navigator.pop(context);
          },
        ),
        const SizedBox(width: 10),
        _MiniSuitEmblem(isRed: isRed),
        const SizedBox(width: 10),
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: isRed
                        ? const [AppColors.white, AppColors.gold]
                        : const [AppColors.primaryRed, AppColors.gold],
                  ).createShader(bounds),
                  child: Text(
                    context.l10n.setupTitle,
                    style: TextStyle(
                      fontSize: compact ? 18 : 21,
                      fontWeight: FontWeight.w900,
                      color: AppColors.white,
                      letterSpacing: 0.9,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: pillBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sports_esports_rounded, size: 13, color: accent),
                    const SizedBox(width: 5),
                    Text(
                      '${_isTeamMode ? context.l10n.setupMode2v2 : context.l10n.setupMode1v1} • 40',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _IconCircleButton(
          key: const ValueKey('setup_theme_toggle'),
          icon: theme.themeIconAlt,
          color: titleColor,
          background: pillBg,
          borderColor: pillBorder,
          onTap: () {
            _tap();
            theme.toggleTheme();
          },
        ),
      ],
    );
  }

  Widget _buildDashboard({
    required bool isRed,
    required bool twoColumns,
    required bool compactH,
    required bool fillHeight,
  }) {
    final leftCard = _buildGlassPanel(
      isRed: isRed,
      padding: EdgeInsets.all(compactH ? 8 : 12),
      child: _buildLeftPanel(isRed: isRed, compact: compactH),
    );
    final rightCard = _buildGlassPanel(
      isRed: isRed,
      padding: EdgeInsets.all(compactH ? 8 : 12),
      child: _buildRightPanel(
        isRed: isRed,
        compact: compactH,
        expandToFill: fillHeight,
      ),
    );

    if (!twoColumns) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          leftCard,
          const SizedBox(height: 10),
          rightCard,
        ],
      );
    }

    return Row(
      crossAxisAlignment:
          fillHeight ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: leftCard),
        SizedBox(width: compactH ? 10 : 14),
        Expanded(flex: 6, child: rightCard),
      ],
    );
  }

  Widget _buildGlassPanel({
    required bool isRed,
    required EdgeInsetsGeometry padding,
    required Widget child,
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isRed
              ? [Colors.white.withAlpha(34), Colors.white.withAlpha(14)]
              : const [AppColors.white, AppColors.grey50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isRed ? Colors.white.withAlpha(65) : AppColors.grey300,
          width: 1.2,
        ),
        boxShadow: isRed
            ? null
            : [
                BoxShadow(
                  color: AppColors.grey300.withAlpha(90),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: child,
    );
  }

  Widget _wrapBoundedScrollable(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) return child;
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildLeftPanel({required bool isRed, required bool compact}) {
    final accent = isRed ? AppColors.gold : AppColors.primaryRed;
    final txt = isRed ? AppColors.white : AppColors.grey900;
    final sub = isRed ? Colors.white.withAlpha(190) : AppColors.grey600;
    final tileBg = isRed ? Colors.black.withAlpha(46) : AppColors.grey100;
    final tileBorder = isRed ? Colors.white.withAlpha(42) : AppColors.grey300;
    final onSelected = isRed ? AppColors.darkRed : AppColors.white;

    final l10n = context.l10n;
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHeader(
              icon: Icons.groups_rounded,
              label: l10n.setupModeLabel,
              color: accent,
            ),
            SizedBox(height: compact ? 4 : 6),
            Row(
              children: [
                Expanded(
                  child: _ThemeOptionPill(
                    key: const ValueKey('mode_1v1'),
                    title: l10n.setupMode1v1,
                    subTitle: l10n.termPlayer,
                    selected: !_isTeamMode,
                    isRedTheme: isRed,
                    tileBg: tileBg,
                    tileBorder: tileBorder,
                    txt: txt,
                    sub: sub,
                    onSelected: onSelected,
                    onTap: () {
                      _tap();
                      setState(() => _isTeamMode = false);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ThemeOptionPill(
                    key: const ValueKey('mode_2v2'),
                    title: l10n.setupMode2v2,
                    subTitle: l10n.gamePartnerLabel,
                    selected: _isTeamMode,
                    isRedTheme: isRed,
                    tileBg: tileBg,
                    tileBorder: tileBorder,
                    txt: txt,
                    sub: sub,
                    onSelected: onSelected,
                    onTap: () {
                      _tap();
                      setState(() => _isTeamMode = true);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
        SizedBox(height: compact ? 6 : 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHeader(
              icon: Icons.person_rounded,
              label: l10n.setupPlayerLabel,
              color: accent,
            ),
            SizedBox(height: compact ? 4 : 6),
            Container(
              constraints: const BoxConstraints(minHeight: 42),
              decoration: BoxDecoration(
                color: tileBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tileBorder),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Icon(Icons.badge_outlined, size: 18, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _nameCtrl,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: txt,
                      ),
                      decoration: InputDecoration(
                        hintText: l10n.setupPlayerHint,
                        hintStyle: TextStyle(color: sub, fontSize: 12.5),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 6 : 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHeader(
              icon: Icons.emoji_events_rounded,
              label: l10n.setupTargetLabel,
              color: accent,
            ),
            SizedBox(height: compact ? 4 : 6),
            Row(
              children: _scores.map((scoreValue) {
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: scoreValue == _scores.last ? 0 : 7,
                    ),
                    child: _ThemeOptionPill(
                      key: ValueKey('score_$scoreValue'),
                      title: '$scoreValue',
                      subTitle: l10n.termScore,
                      selected: _score == scoreValue,
                      isRedTheme: isRed,
                      tileBg: tileBg,
                      tileBorder: tileBorder,
                      txt: txt,
                      sub: sub,
                      onSelected: onSelected,
                      onTap: () {
                        _tap();
                        setState(() => _score = scoreValue);
                      },
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
        SizedBox(height: compact ? 6 : 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHeader(
              icon: Icons.timer_outlined,
              label: l10n.setupTimerLabel,
              color: accent,
            ),
            SizedBox(height: compact ? 4 : 6),
            Row(
              children: _timers.map((option) {
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: option == _timers.last ? 0 : 6,
                    ),
                    child: _ThemeOptionPill(
                      key: ValueKey('timer_${option.seconds}'),
                      title: option.seconds == 0
                          ? l10n.setupTimerOff
                          : l10n.settingsTimerSeconds(option.seconds),
                      subTitle: option.subLabel,
                      selected: _turnTimeoutSeconds == option.seconds,
                      isRedTheme: isRed,
                      tileBg: tileBg,
                      tileBorder: tileBorder,
                      txt: txt,
                      sub: sub,
                      onSelected: onSelected,
                      onTap: () {
                        _tap();
                        setState(() => _turnTimeoutSeconds = option.seconds);
                      },
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ],
    );
    return _wrapBoundedScrollable(column);
  }

  Widget _buildRightPanel({
    required bool isRed,
    required bool compact,
    required bool expandToFill,
  }) {
    final accent = isRed ? AppColors.gold : AppColors.primaryRed;
    final txt = isRed ? AppColors.white : AppColors.grey900;
    final sub = isRed ? Colors.white.withAlpha(195) : AppColors.grey600;
    final tileBg = isRed ? Colors.black.withAlpha(46) : AppColors.grey100;
    final tileBorder = isRed ? Colors.white.withAlpha(42) : AppColors.grey300;
    final onSelected = isRed ? AppColors.darkRed : AppColors.white;

    Widget buildDiffPair(_DifficultyOption left, _DifficultyOption right) {
      return Row(
        children: [
          Expanded(
            child: _DiffCardTile(
              option: _DifficultyOption(
                id: left.id,
                emoji: left.emoji,
                label: _localizedDiffLabel(context, left.id),
                tag: left.tag,
                description: left.description,
              ),
              selected: _difficulty == left.id,
              isRedTheme: isRed,
              tileBg: tileBg,
              tileBorder: tileBorder,
              txt: txt,
              sub: sub,
              onSelected: onSelected,
              onTap: () {
                _tap();
                setState(() => _difficulty = left.id);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _DiffCardTile(
              option: _DifficultyOption(
                id: right.id,
                emoji: right.emoji,
                label: _localizedDiffLabel(context, right.id),
                tag: right.tag,
                description: right.description,
              ),
              selected: _difficulty == right.id,
              isRedTheme: isRed,
              tileBg: tileBg,
              tileBorder: tileBorder,
              txt: txt,
              sub: sub,
              onSelected: onSelected,
              onTap: () {
                _tap();
                setState(() => _difficulty = right.id);
              },
            ),
          ),
        ],
      );
    }

    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHeader(
              icon: Icons.psychology_rounded,
              label: context.l10n.setupDifficultyLabel,
              color: accent,
            ),
            SizedBox(height: compact ? 4 : 6),
            buildDiffPair(_difficulties[0], _difficulties[1]),
            SizedBox(height: compact ? 6 : 8),
            buildDiffPair(_difficulties[2], _difficulties[3]),
          ],
        ),
        SizedBox(height: compact ? 6 : 8),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: 10,
            vertical: compact ? 6 : 8,
          ),
          decoration: BoxDecoration(
            color: tileBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: tileBorder),
          ),
          child: Row(
            children: [
              Text(
                _selectedDifficulty.emoji,
                style: const TextStyle(fontSize: 15),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _selectedDifficulty.description,
                  style: TextStyle(fontSize: 11.5, color: sub),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 6 : 8),
        _buildLaunchButton(isRed: isRed, onSelected: onSelected),
      ],
    );
    return expandToFill ? _wrapBoundedScrollable(column) : column;
  }

  Widget _buildLaunchButton({
    required bool isRed,
    required Color onSelected,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('start_game_button'),
        onTap: _start,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            gradient: isRed
                ? AppColors.goldGradient
                : const LinearGradient(
                    colors: [AppColors.primaryRed, AppColors.secondaryRed],
                  ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: (isRed ? AppColors.gold : AppColors.primaryRed)
                    .withAlpha(75),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.play_arrow_rounded, size: 24, color: onSelected),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${context.l10n.setupStartButton} • ${_localizedDiffLabel(context, _selectedDifficulty.id).toUpperCase()} • $_score • ${_timerBadgeTextFor(context)}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: onSelected,
                    letterSpacing: 0.6,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconCircleButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color background;
  final Color borderColor;
  final VoidCallback onTap;

  const _IconCircleButton({
    super.key,
    required this.icon,
    required this.color,
    required this.background,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Icon(icon, size: 19, color: color),
        ),
      ),
    );
  }
}

class _MiniSuitEmblem extends StatelessWidget {
  final bool isRed;

  const _MiniSuitEmblem({required this.isRed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 36,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: const Offset(-9, 1),
            child: _miniCard(AppStrings.heartSymbol, AppColors.primaryRed),
          ),
          Transform.translate(
            offset: const Offset(9, -1),
            child: _miniCard(AppStrings.diamondSymbol, AppColors.gold),
          ),
        ],
      ),
    );
  }

  Widget _miniCard(String symbol, Color color) {
    return Container(
      width: 20,
      height: 29,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isRed ? Colors.transparent : AppColors.grey300,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x36000000),
            offset: Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Center(
        child: Text(
          symbol,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _SectionHeader({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }
}

class _ThemeOptionPill extends StatelessWidget {
  final String title;
  final String subTitle;
  final bool selected;
  final bool isRedTheme;
  final Color tileBg;
  final Color tileBorder;
  final Color txt;
  final Color sub;
  final Color onSelected;
  final VoidCallback onTap;

  const _ThemeOptionPill({
    super.key,
    required this.title,
    required this.subTitle,
    required this.selected,
    required this.isRedTheme,
    required this.tileBg,
    required this.tileBorder,
    required this.txt,
    required this.sub,
    required this.onSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          decoration: BoxDecoration(
            gradient: selected
                ? (isRedTheme
                    ? AppColors.goldGradient
                    : const LinearGradient(
                        colors: [AppColors.primaryRed, AppColors.secondaryRed],
                      ))
                : null,
            color: selected ? null : tileBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? (isRedTheme ? AppColors.gold : AppColors.primaryRed)
                  : tileBorder,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  color: selected ? onSelected : txt,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subTitle,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? onSelected.withAlpha(210) : sub,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiffCardTile extends StatelessWidget {
  final _DifficultyOption option;
  final bool selected;
  final bool isRedTheme;
  final Color tileBg;
  final Color tileBorder;
  final Color txt;
  final Color sub;
  final Color onSelected;
  final VoidCallback onTap;

  const _DiffCardTile({
    required this.option,
    required this.selected,
    required this.isRedTheme,
    required this.tileBg,
    required this.tileBorder,
    required this.txt,
    required this.sub,
    required this.onSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('diff_${option.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            gradient: selected
                ? (isRedTheme
                    ? AppColors.goldGradient
                    : const LinearGradient(
                        colors: [AppColors.primaryRed, AppColors.secondaryRed],
                      ))
                : null,
            color: selected ? null : tileBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? (isRedTheme ? AppColors.gold : AppColors.primaryRed)
                  : tileBorder,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Text(option.emoji, style: const TextStyle(fontSize: 17)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      option.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: selected ? onSelected : txt,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      option.tag,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? onSelected.withAlpha(205) : sub,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, size: 15, color: onSelected),
            ],
          ),
        ),
      ),
    );
  }
}
