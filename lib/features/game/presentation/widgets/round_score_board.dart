// lib/features/game/presentation/widgets/round_score_board.dart

import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../domain/entities/player.dart';
import '../../domain/entities/team.dart';

/// Round / game-end scoreboard displaying all five official Tunisian Chkobba
/// scoring categories (Cartes, Dinari, 7 de Dinari, Bermila, Chkobba).
class RoundScoreBoard extends StatefulWidget {
  final Player humanPlayer;
  final Player aiPlayer;
  final Team? humanTeam;
  final Team? opponentTeam;
  final bool isGameEnd;
  final bool isHumanWinner;
  final bool isRedTheme;
  final VoidCallback? onContinue;
  final VoidCallback? onPlayAgain;
  final VoidCallback? onHome;

  const RoundScoreBoard({
    super.key,
    required this.humanPlayer,
    required this.aiPlayer,
    this.humanTeam,
    this.opponentTeam,
    this.isGameEnd = false,
    this.isHumanWinner = false,
    this.isRedTheme = true,
    this.onContinue,
    this.onPlayAgain,
    this.onHome,
  });

  @override
  State<RoundScoreBoard> createState() => _RoundScoreBoardState();
}

class _RoundScoreBoardState extends State<RoundScoreBoard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  Timer? _autoCloseTimer;
  int _countdown = 10;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 420),
      vsync: this,
    );
    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );
    _controller.forward();

    if (!widget.isGameEnd) {
      _autoCloseTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          _countdown--;
          if (_countdown <= 0) {
            timer.cancel();
            widget.onContinue?.call();
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _autoCloseTimer?.cancel();
    super.dispose();
  }

  List<_ScoreItem> _buildScoreItems(BuildContext context) {
    final l10n = context.l10n;
    final leftCards = widget.humanTeam?.totalCapturedCards ??
        widget.humanPlayer.capturedCardCount;
    final rightCards = widget.opponentTeam?.totalCapturedCards ??
        widget.aiPlayer.capturedCardCount;
    final leftDiamonds =
        widget.humanTeam?.diamondsCount ?? widget.humanPlayer.diamondsCount;
    final rightDiamonds =
        widget.opponentTeam?.diamondsCount ?? widget.aiPlayer.diamondsCount;
    final leftHaya = widget.humanTeam?.hasSevenOfDiamonds ??
        widget.humanPlayer.hasSevenOfDiamonds;
    final rightHaya = widget.opponentTeam?.hasSevenOfDiamonds ??
        widget.aiPlayer.hasSevenOfDiamonds;
    final humanSevens = widget.humanTeam?.sevenCount ??
        widget.humanPlayer.capturedSevens.length;
    final aiSevens = widget.opponentTeam?.sevenCount ??
        widget.aiPlayer.capturedSevens.length;
    final humanSixes =
        widget.humanTeam?.sixCount ?? widget.humanPlayer.capturedSixes.length;
    final aiSixes =
        widget.opponentTeam?.sixCount ?? widget.aiPlayer.capturedSixes.length;
    final leftChkobbas =
        widget.humanTeam?.chkobbas ?? widget.humanPlayer.chkobbas;
    final rightChkobbas =
        widget.opponentTeam?.chkobbas ?? widget.aiPlayer.chkobbas;

    final sevensTied = humanSevens == aiSevens;
    final humanWinsBermila =
        humanSevens > aiSevens || (sevensTied && humanSixes > aiSixes);
    final aiWinsBermila =
        aiSevens > humanSevens || (sevensTied && aiSixes > humanSixes);

    return [
      _ScoreItem(
        icon: '📚',
        label: l10n.categoryCarta,
        humanDisplay: '$leftCards',
        aiDisplay: '$rightCards',
        humanWins: leftCards > rightCards,
        aiWins: rightCards > leftCards,
      ),
      _ScoreItem(
        icon: '💎',
        label: l10n.categoryDinari,
        humanDisplay: '$leftDiamonds',
        aiDisplay: '$rightDiamonds',
        humanWins: leftDiamonds > rightDiamonds,
        aiWins: rightDiamonds > leftDiamonds,
      ),
      _ScoreItem(
        icon: '⭐',
        label: l10n.categorySevenDiamonds,
        humanDisplay: leftHaya ? '1' : '0',
        aiDisplay: rightHaya ? '1' : '0',
        humanWins: leftHaya && !rightHaya,
        aiWins: rightHaya && !leftHaya,
      ),
      _ScoreItem(
        icon: '7️⃣',
        label: l10n.categoryBermila,
        humanDisplay:
            sevensTied ? '$humanSevens ($humanSixes×6)' : '$humanSevens',
        aiDisplay: sevensTied ? '$aiSevens ($aiSixes×6)' : '$aiSevens',
        humanWins: humanWinsBermila,
        aiWins: aiWinsBermila,
      ),
      _ScoreItem(
        icon: '🏆',
        label: l10n.categoryChkobba,
        humanDisplay: '$leftChkobbas',
        aiDisplay: '$rightChkobbas',
        humanWins: leftChkobbas > rightChkobbas,
        aiWins: rightChkobbas > leftChkobbas,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final screenH = MediaQuery.of(context).size.height;
    final isSmall = screenH < 400;
    final dialogWidth = (screenW * 0.72).clamp(280.0, 500.0);

    final isRed = widget.isRedTheme;
    final cardColors = isRed
        ? const [Color(0xFF1F1222), Color(0xFF140914)]
        : const [Color(0xFFFFFFFF), Color(0xFFF6F2F4)];
    final accent = isRed ? AppColors.gold : AppColors.primaryRed;
    final txt = isRed ? Colors.white : const Color(0xFF1B0E14);
    final muted = isRed ? Colors.white60 : const Color(0xFF6B5861);
    final border = isRed
        ? AppColors.goldOpacity(0.28)
        : AppColors.primaryRed.withAlpha(45);

    return ScaleTransition(
      scale: _scaleAnimation,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: isSmall ? 8 : 16,
        ),
        child: Container(
          width: dialogWidth,
          constraints: BoxConstraints(
            maxHeight: screenH * (isSmall ? 0.92 : 0.85),
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: cardColors,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(isRed ? 140 : 45),
                blurRadius: 24,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16.5),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildResultHeader(
                    isSmall: isSmall,
                    accent: accent,
                    txt: txt,
                    border: border,
                  ),
                  _buildMainScores(
                    isSmall: isSmall,
                    accent: accent,
                    txt: txt,
                    muted: muted,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(
                      color: border,
                      height: 1,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isSmall ? 10 : 16,
                      vertical: isSmall ? 6 : 8,
                    ),
                    child: Column(
                      children: _buildScoreItems(context)
                          .map((item) => _buildScoreRow(
                                item: item,
                                isSmall: isSmall,
                                accent: accent,
                                txt: txt,
                                muted: muted,
                              ))
                          .toList(),
                    ),
                  ),
                  _buildActions(
                    isSmall: isSmall,
                    accent: accent,
                    txt: txt,
                    border: border,
                    isRed: isRed,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultHeader({
    required bool isSmall,
    required Color accent,
    required Color txt,
    required Color border,
  }) {
    final l10n = context.l10n;
    final resultText = widget.isGameEnd
        ? (widget.isHumanWinner
            ? '${l10n.termVictory.toUpperCase()} 🎉'
            : '${l10n.termDefeat.toUpperCase()} 😔')
        : l10n.termRound.toUpperCase();
    final resultColor = widget.isHumanWinner ? accent : const Color(0xFFE53935);

    return Container(
      padding: EdgeInsets.fromLTRB(
        isSmall ? 12 : 20,
        isSmall ? 8 : 12,
        isSmall ? 12 : 20,
        isSmall ? 4 : 6,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            (widget.isGameEnd ? resultColor : accent).withAlpha(24),
            Colors.transparent,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              resultText,
              style: TextStyle(
                fontSize: isSmall ? 13 : 15,
                fontWeight: FontWeight.w900,
                color: widget.isGameEnd ? resultColor : accent,
                letterSpacing: 1.3,
              ),
            ),
          ),
          if (!widget.isGameEnd) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: txt.withAlpha(18),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$_countdown',
                style: TextStyle(
                  color: txt.withAlpha(160),
                  fontSize: isSmall ? 11 : 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          GestureDetector(
            onTap: widget.onContinue ?? widget.onHome,
            child: Container(
              width: isSmall ? 26 : 30,
              height: isSmall ? 26 : 30,
              decoration: BoxDecoration(
                color: txt.withAlpha(16),
                shape: BoxShape.circle,
                border: Border.all(color: border),
              ),
              child: Icon(
                Icons.close,
                size: isSmall ? 14 : 16,
                color: txt.withAlpha(180),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainScores({
    required bool isSmall,
    required Color accent,
    required Color txt,
    required Color muted,
  }) {
    final leftName = widget.humanTeam?.name ?? widget.humanPlayer.name;
    final rightName = widget.opponentTeam?.name ?? widget.aiPlayer.name;
    final leftScore = widget.humanTeam?.score ?? widget.humanPlayer.score;
    final rightScore = widget.opponentTeam?.score ?? widget.aiPlayer.score;
    final humanLeads = leftScore >= rightScore;
    final aiLeads = rightScore >= leftScore;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? 12 : 20,
        vertical: isSmall ? 4 : 8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: _buildPlayerScore(
              name: leftName.toUpperCase(),
              score: leftScore,
              isHighlighted:
                  widget.isGameEnd ? widget.isHumanWinner : humanLeads,
              isSmall: isSmall,
              accent: accent,
              txt: txt,
              muted: muted,
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: isSmall ? 8 : 14),
            child: Text(
              'VS',
              style: TextStyle(
                fontSize: isSmall ? 10 : 11,
                fontWeight: FontWeight.w800,
                color: muted,
                letterSpacing: 2,
              ),
            ),
          ),
          Expanded(
            child: _buildPlayerScore(
              name: rightName.toUpperCase(),
              score: rightScore,
              isHighlighted: widget.isGameEnd ? !widget.isHumanWinner : aiLeads,
              isSmall: isSmall,
              accent: accent,
              txt: txt,
              muted: muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerScore({
    required String name,
    required int score,
    required bool isHighlighted,
    required bool isSmall,
    required Color accent,
    required Color txt,
    required Color muted,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isHighlighted)
              Icon(
                Icons.emoji_events_rounded,
                size: isSmall ? 13 : 15,
                color: accent,
              ),
            if (isHighlighted) const SizedBox(width: 4),
            Flexible(
              child: Text(
                name,
                style: TextStyle(
                  fontSize: isSmall ? 10.5 : 11.5,
                  fontWeight: FontWeight.w800,
                  color: isHighlighted ? accent : muted,
                  letterSpacing: 0.8,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        SizedBox(height: isSmall ? 2 : 4),
        Text(
          '$score',
          style: TextStyle(
            fontSize: isSmall ? 34 : 42,
            fontWeight: FontWeight.w900,
            color: isHighlighted ? accent : txt,
            height: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildScoreRow({
    required _ScoreItem item,
    required bool isSmall,
    required Color accent,
    required Color txt,
    required Color muted,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isSmall ? 2.5 : 3.5),
      child: Row(
        children: [
          SizedBox(
            width: isSmall ? 54 : 64,
            child: Text(
              item.humanDisplay,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: isSmall ? 12.5 : 14,
                fontWeight: FontWeight.w800,
                color: item.humanWins ? accent : muted,
              ),
            ),
          ),
          if (item.humanWins)
            Icon(
              Icons.arrow_left_rounded,
              size: isSmall ? 16 : 18,
              color: accent.withAlpha(180),
            )
          else
            SizedBox(width: isSmall ? 16 : 18),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  item.icon,
                  style: TextStyle(fontSize: isSmall ? 12 : 14),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: isSmall ? 10.5 : 12,
                      fontWeight: FontWeight.w600,
                      color: txt.withAlpha(185),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          if (item.aiWins)
            Icon(
              Icons.arrow_right_rounded,
              size: isSmall ? 16 : 18,
              color: accent.withAlpha(180),
            )
          else
            SizedBox(width: isSmall ? 16 : 18),
          SizedBox(
            width: isSmall ? 54 : 64,
            child: Text(
              item.aiDisplay,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: isSmall ? 12.5 : 14,
                fontWeight: FontWeight.w800,
                color: item.aiWins ? accent : muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions({
    required bool isSmall,
    required Color accent,
    required Color txt,
    required Color border,
    required bool isRed,
  }) {
    final onPrimary = isRed ? const Color(0xFF1A0A12) : Colors.white;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isSmall ? 12 : 20,
        2,
        isSmall ? 12 : 20,
        isSmall ? 8 : 14,
      ),
      child: widget.isGameEnd
          ? Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    label: context.l10n.gamePlayAgainButton,
                    icon: Icons.replay_rounded,
                    onTap: widget.onPlayAgain,
                    isPrimary: true,
                    isSmall: isSmall,
                    accent: accent,
                    onPrimary: onPrimary,
                    txt: txt,
                    border: border,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildActionButton(
                    label: context.l10n.gameBackHomeButton,
                    icon: Icons.home_rounded,
                    onTap: widget.onHome,
                    isPrimary: false,
                    isSmall: isSmall,
                    accent: accent,
                    onPrimary: onPrimary,
                    txt: txt,
                    border: border,
                  ),
                ),
              ],
            )
          : SizedBox(
              width: double.infinity,
              child: _buildActionButton(
                label: context.l10n.gameNextRoundButton,
                icon: Icons.arrow_forward_rounded,
                onTap: widget.onContinue,
                isPrimary: true,
                isSmall: isSmall,
                accent: accent,
                onPrimary: onPrimary,
                txt: txt,
                border: border,
              ),
            ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
    required bool isPrimary,
    required bool isSmall,
    required Color accent,
    required Color onPrimary,
    required Color txt,
    required Color border,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(vertical: isSmall ? 8 : 10),
          decoration: BoxDecoration(
            color: isPrimary ? accent : txt.withAlpha(14),
            borderRadius: BorderRadius.circular(12),
            border: isPrimary ? null : Border.all(color: border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: isSmall ? 15 : 17,
                color: isPrimary ? onPrimary : txt,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: isSmall ? 12 : 13,
                  fontWeight: FontWeight.w800,
                  color: isPrimary ? onPrimary : txt,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreItem {
  final String icon;
  final String label;
  final String humanDisplay;
  final String aiDisplay;
  final bool humanWins;
  final bool aiWins;

  const _ScoreItem({
    required this.icon,
    required this.label,
    required this.humanDisplay,
    required this.aiDisplay,
    required this.humanWins,
    required this.aiWins,
  });
}
