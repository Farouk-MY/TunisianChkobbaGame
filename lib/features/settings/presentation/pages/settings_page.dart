// lib/features/settings/presentation/pages/settings_page.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/game_constants.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/localization/locale_provider.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/services/app_settings_provider.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/services/game_history_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/profile_service.dart';
import '../../../profile/data/services/statistics_service.dart';

/// Settings page — audio, visuals, and game preferences.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final AudioService _audioService = AudioService();
  bool _soundEnabled = true;
  bool _musicEnabled = true;
  bool _vibrationEnabled = true;
  double _musicVolume = 0.55;
  double _sfxVolume = 0.80;
  String _voiceGender = 'male';

  @override
  void initState() {
    super.initState();
    _loadAudioSettings();
  }

  void _loadAudioSettings() async {
    await _audioService.initialize();
    if (!mounted) return;
    setState(() {
      _soundEnabled = _audioService.isSoundEnabled;
      _musicEnabled = _audioService.isMusicEnabled;
      _vibrationEnabled = _audioService.isVibrationEnabled;
      _musicVolume = _audioService.musicVolume;
      _sfxVolume = _audioService.sfxVolume;
      _voiceGender = _audioService.voiceGender;
    });
  }

  void _selectVoiceGender(String gender) {
    setState(() => _voiceGender = gender);
    _audioService.setVoiceGender(gender);
    _audioService.playVoicePreview(genderOverride: gender);
    try {
      context
          .read<AppSettingsProvider>()
          .setPreferredMascot(gender == 'female' ? 'queen' : 'king');
    } catch (_) {}
    final auth = context.read<AuthService>();
    final profile = context.read<ProfileService>();
    if (auth.userId != null) {
      profile.updateGender(auth.userId!, gender);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        final isRed = themeProvider.isRedTheme;
        final accent = isRed ? AppColors.gold : AppColors.primaryRed;

        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient:
                  isRed ? AppColors.primaryGradient : AppColors.whiteGradient,
            ),
            child: SafeArea(
              child: Column(
                children: [
                  _buildHeader(themeProvider),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final audioSection = _buildSection(
                          l10n.settingsSectionAudioVoice,
                          Icons.volume_up,
                          [
                            _buildSwitchTile(
                              l10n.settingsBackgroundMusic,
                              l10n.settingsBackgroundMusicSubtitle,
                              Icons.library_music,
                              _musicEnabled,
                              (val) {
                                setState(() => _musicEnabled = val);
                                _audioService.setMusicEnabled(val);
                              },
                              themeProvider,
                            ),
                            _buildVolumeSlider(
                              l10n.settingsMusicVolume,
                              Icons.music_note,
                              _musicVolume,
                              (val) {
                                setState(() {
                                  _musicVolume = val;
                                  if (val > 0 && !_musicEnabled) {
                                    _musicEnabled = true;
                                    _audioService.setMusicEnabled(true);
                                  }
                                });
                                _audioService.setMusicVolume(val);
                              },
                              themeProvider,
                              accent,
                              sliderKey:
                                  const ValueKey('slider_Volume musique'),
                            ),
                            _buildSwitchTile(
                              l10n.settingsSoundEffects,
                              l10n.settingsSoundEffectsSubtitle,
                              Icons.surround_sound,
                              _soundEnabled,
                              (val) {
                                setState(() => _soundEnabled = val);
                                _audioService.setSoundEnabled(val);
                              },
                              themeProvider,
                            ),
                            _buildVolumeSlider(
                              l10n.settingsEffectsVolume,
                              Icons.graphic_eq,
                              _sfxVolume,
                              (val) {
                                setState(() => _sfxVolume = val);
                                _audioService.setSfxVolume(val);
                              },
                              themeProvider,
                              accent,
                              sliderKey: const ValueKey('slider_Volume effets'),
                            ),
                            _buildVoiceGenderSelector(themeProvider, accent),
                            _buildSwitchTile(
                              l10n.settingsVibration,
                              l10n.settingsVibrationSubtitle,
                              Icons.vibration,
                              _vibrationEnabled,
                              (val) {
                                setState(() => _vibrationEnabled = val);
                                _audioService.setVibrationEnabled(val);
                              },
                              themeProvider,
                            ),
                          ],
                          themeProvider,
                        );

                        final appearanceSection = _buildSection(
                          l10n.settingsSectionAppearance,
                          Icons.palette,
                          [
                            _buildThemeToggle(themeProvider),
                            Divider(
                              height: 1,
                              color: isRed
                                  ? Colors.white.withAlpha(22)
                                  : AppColors.grey200,
                              indent: 16,
                              endIndent: 16,
                            ),
                            _buildLanguageSelector(themeProvider, accent),
                          ],
                          themeProvider,
                        );

                        final accountSection =
                            _buildAccountSection(themeProvider);
                        final appSettings =
                            context.watch<AppSettingsProvider>();

                        final gameSection = _buildSection(
                          l10n.settingsSectionGame,
                          Icons.games,
                          [
                            _buildSwitchTile(
                              l10n.settingsTurnTimer,
                              l10n.settingsTurnTimerSubtitle,
                              Icons.timer,
                              appSettings.timerEnabled,
                              (val) => appSettings.setTimerEnabled(val),
                              themeProvider,
                            ),
                            if (appSettings.timerEnabled)
                              _buildTimerDurationSelector(
                                themeProvider,
                                appSettings,
                              ),
                            _buildDifficultySelector(
                              themeProvider,
                              appSettings,
                            ),
                            _buildAiPersonalitySelector(
                              themeProvider,
                              appSettings,
                            ),
                            _buildSwitchTile(
                              l10n.settingsReactionsEnabled,
                              l10n.settingsReactionsSubtitle,
                              Icons.emoji_emotions_outlined,
                              appSettings.reactionsEnabled,
                              (val) => appSettings.setReactionsEnabled(val),
                              themeProvider,
                            ),
                            if (appSettings.reactionsEnabled)
                              _buildMascotSelector(themeProvider, appSettings),
                            _buildSwitchTile(
                              l10n.settingsReducedMotion,
                              l10n.settingsReducedMotionSubtitle,
                              Icons.motion_photos_paused_outlined,
                              appSettings.reducedMotion,
                              (val) => appSettings.setReducedMotion(val),
                              themeProvider,
                            ),
                            _buildSwitchTile(
                              l10n.settingsChatMute,
                              l10n.settingsChatMuteSubtitle,
                              Icons.speaker_notes_off_outlined,
                              appSettings.chatMuted,
                              (val) => appSettings.setChatMuted(val),
                              themeProvider,
                            ),
                          ],
                          themeProvider,
                        );

                        final dataSection = _buildSection(
                          l10n.settingsSectionData,
                          Icons.storage,
                          [
                            _buildResetStatsButton(themeProvider),
                          ],
                          themeProvider,
                        );

                        final aboutSection = _buildSection(
                          l10n.settingsSectionAbout,
                          Icons.info_outline,
                          [
                            _buildInfoTile(
                              l10n.settingsVersionLabel,
                              '1.0.0',
                              Icons.code,
                              themeProvider,
                            ),
                            _buildInfoTile(
                              l10n.settingsDeveloperLabel,
                              'Chkobba Team',
                              Icons.person,
                              themeProvider,
                            ),
                          ],
                          themeProvider,
                        );

                        final twoColumns = constraints.maxWidth >= 580;
                        if (twoColumns) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      audioSection,
                                      const SizedBox(height: 18),
                                      appearanceSection,
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      accountSection,
                                      const SizedBox(height: 18),
                                      gameSection,
                                      const SizedBox(height: 18),
                                      dataSection,
                                      const SizedBox(height: 18),
                                      aboutSection,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              audioSection,
                              const SizedBox(height: 20),
                              appearanceSection,
                              const SizedBox(height: 20),
                              accountSection,
                              const SizedBox(height: 20),
                              gameSection,
                              const SizedBox(height: 20),
                              dataSection,
                              const SizedBox(height: 20),
                              aboutSection,
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ┌─────────────────────────────────────────────────────────────────┐
  //  HEADER
  // └─────────────────────────────────────────────────────────────────┘

  Widget _buildHeader(ThemeProvider themeProvider) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.arrow_back_ios, color: themeProvider.textColor),
          ),
          const SizedBox(width: 8),
          Text(
            l10n.settingsTitle,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: themeProvider.textColor,
            ),
          ),
        ],
      ),
    );
  }

  // ┌─────────────────────────────────────────────────────────────────┐
  //  SECTION
  // └─────────────────────────────────────────────────────────────────┘

  Widget _buildSection(
    String title,
    IconData icon,
    List<Widget> children,
    ThemeProvider themeProvider,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: themeProvider.isRedTheme
                  ? AppColors.gold
                  : AppColors.primaryRed,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: themeProvider.textColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: themeProvider.isRedTheme
                ? AppColors.whiteOpacity(0.08)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: themeProvider.isRedTheme
                  ? AppColors.whiteOpacity(0.1)
                  : AppColors.grey200,
            ),
            boxShadow: themeProvider.isRedTheme
                ? null
                : [
                    BoxShadow(
                      color: AppColors.blackOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  // ┌─────────────────────────────────────────────────────────────────┐
  //  THEME TOGGLE
  // └─────────────────────────────────────────────────────────────────┘

  Widget _buildThemeToggle(ThemeProvider themeProvider) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            Icons.brightness_6,
            color:
                themeProvider.isRedTheme ? AppColors.gold : AppColors.grey600,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.settingsThemeTitle,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: themeProvider.textColor,
                  ),
                ),
                Text(
                  themeProvider.isRedTheme
                      ? l10n.settingsThemeRed
                      : l10n.settingsThemeWhite,
                  style: TextStyle(
                    fontSize: 12,
                    color: themeProvider.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
          _buildThemeSwitcher(themeProvider),
        ],
      ),
    );
  }

  Widget _buildLanguageSelector(ThemeProvider themeProvider, Color accent) {
    final l10n = context.l10n;
    final localeProvider = context.watch<LocaleProvider>();
    final currentCode = localeProvider.languageCode;
    final isRed = themeProvider.isRedTheme;
    final options = <(String code, String label)>[
      ('en', l10n.languageNameEn),
      ('fr', l10n.languageNameFr),
      ('aeb', l10n.languageNameAeb),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.language, color: accent, size: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.settingsLanguageTitle,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: themeProvider.textColor,
                      ),
                    ),
                    Text(
                      l10n.settingsLanguageSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: themeProvider.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _voiceChip(
                    key: ValueKey('locale_chip_${options[i].$1}'),
                    label: options[i].$2,
                    selected: currentCode == options[i].$1,
                    isRed: isRed,
                    accent: accent,
                    txt: themeProvider.textColor,
                    onTap: () {
                      _audioService.playButtonTap();
                      localeProvider.setLocaleByCode(options[i].$1);
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildThemeSwitcher(ThemeProvider themeProvider) {
    return GestureDetector(
      onTap: () => themeProvider.toggleTheme(),
      child: Container(
        width: 70,
        height: 36,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: themeProvider.isRedTheme
              ? AppColors.goldGradient
              : LinearGradient(colors: [AppColors.grey200, AppColors.grey300]),
        ),
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 200),
              left: themeProvider.isRedTheme ? 36 : 4,
              top: 4,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.blackOpacity(0.2),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Icon(
                  themeProvider.isRedTheme ? Icons.dark_mode : Icons.light_mode,
                  size: 16,
                  color: themeProvider.isRedTheme
                      ? AppColors.primaryRed
                      : AppColors.gold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ┌─────────────────────────────────────────────────────────────────┐
  //  SWITCH TILE
  // └─────────────────────────────────────────────────────────────────┘

  Widget _buildSwitchTile(
    String title,
    String subtitle,
    IconData icon,
    bool value,
    ValueChanged<bool> onChanged,
    ThemeProvider themeProvider,
  ) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            icon,
            color: themeProvider.isRedTheme
                ? (value ? AppColors.gold : Colors.white54)
                : (value ? AppColors.primaryRed : AppColors.grey400),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: themeProvider.textColor,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: themeProvider.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.gold,
          ),
        ],
      ),
    );
  }

  // ┌─────────────────────────────────────────────────────────────────┐
  //  VOLUME SLIDER
  // └─────────────────────────────────────────────────────────────────┘

  Widget _buildVolumeSlider(
    String label,
    IconData icon,
    double value,
    ValueChanged<double> onChanged,
    ThemeProvider themeProvider,
    Color accent, {
    Key? sliderKey,
  }) {
    final isRed = themeProvider.isRedTheme;
    final percent = (value * 100).round();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: isRed ? Colors.white60 : AppColors.grey600,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: themeProvider.secondaryTextColor,
                  ),
                ),
              ),
              Text(
                '$percent%',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: accent,
              inactiveTrackColor: isRed ? Colors.white12 : AppColors.grey200,
              thumbColor: accent,
              overlayColor: accent.withAlpha(40),
            ),
            child: Slider(
              key: sliderKey ?? ValueKey('slider_$label'),
              value: value,
              min: 0.0,
              max: 1.0,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceGenderSelector(ThemeProvider themeProvider, Color accent) {
    final l10n = context.l10n;
    final isRed = themeProvider.isRedTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.record_voice_over, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.settingsVoiceChkobbaHaya,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: themeProvider.textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _voiceChip(
                  key: const ValueKey('voice_male_chip'),
                  label: l10n.settingsVoiceMale,
                  selected: _voiceGender == 'male',
                  isRed: isRed,
                  accent: accent,
                  txt: themeProvider.textColor,
                  onTap: () => _selectVoiceGender('male'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _voiceChip(
                  key: const ValueKey('voice_female_chip'),
                  label: l10n.settingsVoiceFemale,
                  selected: _voiceGender == 'female',
                  isRed: isRed,
                  accent: accent,
                  txt: themeProvider.textColor,
                  onTap: () => _selectVoiceGender('female'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _voiceChip({
    required Key key,
    required String label,
    required bool selected,
    required bool isRed,
    required Color accent,
    required Color txt,
    required VoidCallback onTap,
  }) {
    final onAcc = isRed ? AppColors.darkRed : Colors.white;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? accent
                : (isRed ? Colors.white.withAlpha(18) : AppColors.grey100),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? accent
                  : (isRed ? Colors.white.withAlpha(42) : AppColors.grey300),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: selected ? onAcc : txt,
            ),
          ),
        ),
      ),
    );
  }

  // ┌─────────────────────────────────────────────────────────────────┐
  //  TIMER DURATION CHIPS (30 / 45 / 60s)
  // └─────────────────────────────────────────────────────────────────┘

  Widget _buildTimerDurationSelector(
    ThemeProvider themeProvider,
    AppSettingsProvider appSettings,
  ) {
    final l10n = context.l10n;
    const options = [30, 45, 60];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.settingsTimerDuration,
            style: TextStyle(
              fontSize: 13,
              color: themeProvider.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((sec) {
              final selected = appSettings.timerDurationSeconds == sec;
              return ChoiceChip(
                label: Text(l10n.settingsTimerSeconds(sec)),
                selected: selected,
                selectedColor: AppColors.gold,
                backgroundColor: themeProvider.isRedTheme
                    ? Colors.white.withAlpha(24)
                    : AppColors.grey100,
                labelStyle: TextStyle(
                  color: selected ? AppColors.darkRed : themeProvider.textColor,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) {
                  _audioService.playButtonTap();
                  appSettings.setTimerDurationSeconds(sec);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ┌─────────────────────────────────────────────────────────────────┐
  //  DIFFICULTY SELECTOR
  // └─────────────────────────────────────────────────────────────────┘

  Widget _buildDifficultySelector(
    ThemeProvider themeProvider,
    AppSettingsProvider appSettings,
  ) {
    final l10n = context.l10n;
    final difficulties = [
      (GameConstants.aiEasy, l10n.settingsDifficultyEasy, '🌱'),
      (GameConstants.aiMedium, l10n.settingsDifficultyMedium, '🎯'),
      (GameConstants.aiHard, l10n.settingsDifficultyHard, '🔥'),
      (GameConstants.aiExpert, l10n.settingsDifficultyExpert, '👑'),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.psychology,
                color: themeProvider.isRedTheme
                    ? AppColors.gold
                    : AppColors.grey600,
              ),
              const SizedBox(width: 16),
              Text(
                l10n.settingsDefaultAiDifficulty,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: themeProvider.textColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: difficulties.map((diff) {
              final isSelected = appSettings.defaultAiDifficulty == diff.$1;
              return GestureDetector(
                onTap: () {
                  _audioService.playButtonTap();
                  appSettings.setDefaultAiDifficulty(diff.$1);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.gold
                        : themeProvider.isRedTheme
                            ? Colors.white.withAlpha(26)
                            : AppColors.grey100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.gold
                          : themeProvider.isRedTheme
                              ? Colors.white.withAlpha(51)
                              : AppColors.grey300,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(diff.$3, style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 6),
                      Text(
                        diff.$2,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: isSelected
                              ? AppColors.darkRed
                              : themeProvider.textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAiPersonalitySelector(
    ThemeProvider themeProvider,
    AppSettingsProvider appSettings,
  ) {
    final l10n = context.l10n;
    final items = [
      ('calm', l10n.personalityCalm),
      ('competitive', l10n.personalityCompetitive),
      ('confident', l10n.personalityConfident),
      ('playful', l10n.personalityPlayful),
      ('respectful', l10n.personalityRespectful),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.settingsAiPersonality,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: themeProvider.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: items.map((entry) {
              final selected = appSettings.aiPersonality == entry.$1;
              return ChoiceChip(
                label: Text(entry.$2),
                selected: selected,
                selectedColor: AppColors.gold,
                backgroundColor: themeProvider.isRedTheme
                    ? Colors.white.withAlpha(24)
                    : AppColors.grey100,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.darkRed : themeProvider.textColor,
                ),
                onSelected: (_) {
                  _audioService.playButtonTap();
                  appSettings.setAiPersonality(entry.$1);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMascotSelector(
    ThemeProvider themeProvider,
    AppSettingsProvider appSettings,
  ) {
    final l10n = context.l10n;
    final choices = [
      ('king', l10n.settingsMascotKing),
      ('queen', l10n.settingsMascotQueen),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.settingsMascotChoice,
            style: TextStyle(
              fontSize: 13,
              color: themeProvider.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: choices.map((c) {
              final selected = appSettings.preferredMascot == c.$1;
              return ChoiceChip(
                label: Text(c.$2),
                selected: selected,
                selectedColor: AppColors.gold,
                backgroundColor: themeProvider.isRedTheme
                    ? Colors.white.withAlpha(24)
                    : AppColors.grey100,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.darkRed : themeProvider.textColor,
                ),
                onSelected: (_) {
                  _audioService.playButtonTap();
                  appSettings.setPreferredMascot(c.$1);
                  final mappedGender = c.$1 == 'queen' ? 'female' : 'male';
                  setState(() => _voiceGender = mappedGender);
                  _audioService.setVoiceGender(mappedGender);
                  try {
                    final auth = context.read<AuthService>();
                    final profile = context.read<ProfileService>();
                    if (auth.userId != null) {
                      profile.updateGender(auth.userId!, mappedGender);
                    }
                  } catch (_) {}
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ┌─────────────────────────────────────────────────────────────────┐
  //  INFO TILE
  // └─────────────────────────────────────────────────────────────────┘

  Widget _buildInfoTile(
    String title,
    String value,
    IconData icon,
    ThemeProvider themeProvider,
  ) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            icon,
            color:
                themeProvider.isRedTheme ? Colors.white54 : AppColors.grey500,
          ),
          const SizedBox(width: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              color: themeProvider.textColor,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              color: themeProvider.secondaryTextColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResetStatsButton(ThemeProvider themeProvider) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: InkWell(
        onTap: () => _confirmResetStats(themeProvider),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.red.withAlpha(20),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.red.withAlpha(40)),
          ),
          child: Row(
            children: [
              const Icon(Icons.delete_outline,
                  color: Colors.redAccent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.settingsResetStats,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: themeProvider.textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.settingsResetStatsSubtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: themeProvider.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right,
                  color: Colors.redAccent, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmResetStats(ThemeProvider themeProvider) {
    final l10n = context.l10n;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            themeProvider.isRedTheme ? const Color(0xFF1A0A12) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          l10n.settingsResetDialogTitle,
          style: TextStyle(color: themeProvider.textColor),
        ),
        content: Text(
          l10n.settingsResetDialogBody,
          style:
              TextStyle(color: themeProvider.secondaryTextColor, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.commonCancel,
              style: TextStyle(color: themeProvider.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await GameHistoryService.clearHistory();
              await GameHistoryService.resetStats();
              if (mounted) {
                await context.read<StatisticsService>().clearCurrentBucket();
              }
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(l10n.settingsStatsResetDone),
                  backgroundColor: themeProvider.isRedTheme
                      ? AppColors.primaryRed
                      : AppColors.grey900,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              );
            },
            child: Text(
              l10n.commonDelete,
              style: const TextStyle(
                  color: Colors.redAccent, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // Account section
  Widget _buildAccountSection(ThemeProvider themeProvider) {
    final auth = context.watch<AuthService>();
    if (!auth.isAuthenticated) return const SizedBox.shrink();

    final l10n = context.l10n;
    final profile = context.watch<ProfileService>();
    final isRed = themeProvider.isRedTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.account_circle_outlined,
              size: 20,
              color: isRed ? AppColors.gold : AppColors.primaryRed,
            ),
            const SizedBox(width: 8),
            Text(
              l10n.settingsSectionAccount,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: themeProvider.textColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: isRed ? AppColors.whiteOpacity(0.08) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isRed ? AppColors.whiteOpacity(0.1) : AppColors.grey200,
            ),
          ),
          child: Column(
            children: [
              ListTile(
                leading: CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.gold,
                  backgroundImage: profile.avatarUrl != null
                      ? NetworkImage(profile.avatarUrl!)
                      : null,
                  child: profile.avatarUrl == null
                      ? Text(
                          profile.initials,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkRed,
                          ),
                        )
                      : null,
                ),
                title: Text(
                  profile.displayName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: themeProvider.textColor,
                  ),
                ),
                subtitle: Text(
                  auth.email.isNotEmpty
                      ? auth.email
                      : l10n.settingsAnonymousAccount,
                  style: TextStyle(
                    color: themeProvider.secondaryTextColor,
                    fontSize: 12,
                  ),
                ),
                trailing: Icon(Icons.chevron_right,
                    color: themeProvider.secondaryTextColor),
                onTap: () => Navigator.pushNamed(context, '/profile'),
              ),
              if (auth.isAnonymous)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: InkWell(
                    onTap: () => Navigator.pushNamed(context, '/login'),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.goldOpacity(0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.goldOpacity(0.4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.upgrade_rounded,
                              color: AppColors.gold, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.loginUpgradeGuestBanner,
                              style: TextStyle(
                                color: themeProvider.textColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Divider(
                height: 1,
                color: isRed ? AppColors.whiteOpacity(0.1) : AppColors.grey200,
                indent: 16,
                endIndent: 16,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () => _confirmLogout(themeProvider),
                    icon: const Icon(Icons.logout_rounded,
                        color: Colors.white, size: 20),
                    label: Text(
                      l10n.settingsLogoutButton,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryRed,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      elevation: 3,
                      shadowColor: AppColors.primaryRed.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmLogout(ThemeProvider themeProvider) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            themeProvider.isRedTheme ? AppColors.darkRed : AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(l10n.settingsLogoutDialogTitle,
            style: TextStyle(
                color: themeProvider.textColor, fontWeight: FontWeight.bold)),
        content: Text(
          l10n.settingsLogoutDialogBody,
          style: TextStyle(color: themeProvider.secondaryTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(l10n.settingsLogoutConfirm),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final profileService = context.read<ProfileService>();
    final authService = context.read<AuthService>();

    try {
      await profileService.clear();
      await authService.signOut();
      if (mounted) Navigator.pushReplacementNamed(context, '/login');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(l10n
                  .commonErrorMessage(e.toString().split(']').last.trim()))),
        );
      }
    }
  }
}
