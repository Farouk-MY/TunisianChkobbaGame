// lib/features/game/presentation/pages/rules_page.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/theme/theme_provider.dart';

/// Game rules and help page
class RulesPage extends StatelessWidget {
  const RulesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: themeProvider.isRedTheme
                  ? AppColors.primaryGradient
                  : AppColors.whiteGradient,
            ),
            child: SafeArea(
              child: Column(
                children: [
                  _buildHeader(context, themeProvider),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSection(
                            '🎯 ${l10n.rulesGoalTitle}',
                            l10n.rulesGoalBody,
                            themeProvider,
                          ),
                          _buildSection(
                            '🃏 ${l10n.rulesDeckTitle}',
                            l10n.rulesDeckBody,
                            themeProvider,
                          ),
                          _buildSection(
                            '👆 ${l10n.rulesPlayTitle}',
                            l10n.rulesPlayBody,
                            themeProvider,
                          ),
                          _buildSection(
                            '⭐ ${l10n.rulesChkobbaTitle}',
                            l10n.rulesChkobbaBody,
                            themeProvider,
                            isHighlight: true,
                          ),
                          _buildSection(
                            '📊 ${l10n.rulesScoringTitle}',
                            l10n.rulesScoringBody,
                            themeProvider,
                          ),
                          _buildSection(
                            '🏆 ${l10n.rulesVictoryTitle}',
                            l10n.rulesVictoryBody,
                            themeProvider,
                            isHighlight: true,
                          ),
                          const SizedBox(height: 40),
                        ],
                      ),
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

  Widget _buildHeader(BuildContext context, ThemeProvider themeProvider) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(
              Icons.arrow_back_ios,
              color: themeProvider.textColor,
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.menu_book,
            color: AppColors.gold,
            size: 28,
          ),
          const SizedBox(width: 12),
          Text(
            context.l10n.homeRulesTitle,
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

  Widget _buildSection(
    String title,
    String content,
    ThemeProvider themeProvider, {
    bool isHighlight = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: isHighlight
            ? LinearGradient(
                colors: themeProvider.isRedTheme
                    ? [AppColors.goldOpacity(0.2), AppColors.goldOpacity(0.1)]
                    : [
                        AppColors.goldOpacity(0.15),
                        AppColors.goldOpacity(0.05)
                      ],
              )
            : null,
        color: isHighlight
            ? null
            : themeProvider.isRedTheme
                ? AppColors.whiteOpacity(0.08)
                : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHighlight
              ? AppColors.gold
              : themeProvider.isRedTheme
                  ? AppColors.whiteOpacity(0.1)
                  : AppColors.grey200,
          width: isHighlight ? 2 : 1,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isHighlight ? AppColors.gold : themeProvider.textColor,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            content,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: themeProvider.isRedTheme
                  ? Colors.white.withAlpha(204)
                  : AppColors.grey700,
            ),
          ),
        ],
      ),
    );
  }
}
