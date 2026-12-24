// lib/features/game/presentation/widgets/playing_card_widget.dart

import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/card.dart' as game_card;

/// Premium playing card widget with face card designs
class PlayingCardWidget extends StatelessWidget {
  final game_card.Card card;
  final bool isSelectable;
  final bool isSelected;
  final double width;
  final double height;
  final VoidCallback? onTap;

  const PlayingCardWidget({
    super.key,
    required this.card,
    this.isSelectable = false,
    this.isSelected = false,
    this.width = 70,
    this.height = 100,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = _getCardColor();
    final isSpecialCard = card.isSevenOfDiamonds;
    final isFaceCard = card.rank >= 11 && card.rank <= 13;

    return GestureDetector(
      onTap: isSelectable ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: width,
        height: height,
        transform: Matrix4.translationValues(
          0.0,
          isSelected ? -10.0 : 0.0,
          0.0,
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isSpecialCard
                  ? [const Color(0xFFFFF8E1), const Color(0xFFFFE082)]
                  : [const Color(0xFFFFFBF0), const Color(0xFFF5F0E6)],
            ),
            borderRadius: BorderRadius.circular(width * 0.12),
            border: Border.all(
              color: isSelected
                  ? AppColors.gold
                  : isSpecialCard
                      ? AppColors.gold.withAlpha(127)
                      : AppColors.grey300,
              width: isSelected ? 3 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: isSelected
                    ? AppColors.goldOpacity(0.5)
                    : AppColors.blackOpacity(0.2),
                offset: Offset(0, isSelected ? 6 : 3),
                blurRadius: isSelected ? 12 : 6,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(width * 0.1),
            child: Stack(
              children: [
                // Background for special cards
                if (isSpecialCard)
                  Positioned.fill(
                    child: CustomPaint(painter: _DiamondPatternPainter()),
                  ),

                // Main content
                if (isFaceCard)
                  _buildFaceCard(cardColor)
                else
                  _buildNumberCard(cardColor, isSpecialCard),

                // Selection indicator
                if (isSelected)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(width * 0.1),
                        border: Border.all(color: AppColors.gold, width: 2),
                      ),
                    ),
                  ),

                // Special star for 7 of diamonds
                if (isSpecialCard)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Icon(Icons.star,
                          size: width * 0.1, color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNumberCard(Color cardColor, bool isSpecial) {
    return Padding(
      padding: EdgeInsets.all(width * 0.06),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top corner
          _buildCorner(cardColor),

          // Center symbols
          Expanded(
            child: Center(
              child: _buildCenterSymbols(cardColor),
            ),
          ),

          // Bottom corner
          Align(
            alignment: Alignment.bottomRight,
            child: Transform.rotate(
              angle: 3.14159,
              child: _buildCorner(cardColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFaceCard(Color cardColor) {
    return Padding(
      padding: EdgeInsets.all(width * 0.04),
      child: Column(
        children: [
          // Top corner
          Align(
            alignment: Alignment.topLeft,
            child: _buildCorner(cardColor),
          ),

          // Face card illustration
          Expanded(
            child: Center(
              child: _buildFaceCardIllustration(cardColor),
            ),
          ),

          // Bottom corner
          Align(
            alignment: Alignment.bottomRight,
            child: Transform.rotate(
              angle: 3.14159,
              child: _buildCorner(cardColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFaceCardIllustration(Color cardColor) {
    final assetPath = _getFaceCardAsset();
    final faceLabel = _getFaceCardName();

    return Container(
      width: width * 0.72,
      height: height * 0.56,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF0),
        borderRadius: BorderRadius.circular(width * 0.09),
        border: Border.all(color: cardColor.withAlpha(135), width: 1.1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((width * 0.09) - 1),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (assetPath != null)
              Image.asset(
                assetPath,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => _buildFallbackFaceEmblem(
                  cardColor,
                  faceLabel,
                ),
              )
            else
              _buildFallbackFaceEmblem(cardColor, faceLabel),

            // Subtle nameplate badge at bottom of royal portrait
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBF0).withAlpha(225),
                  border: Border(
                    top: BorderSide(
                      color: cardColor.withAlpha(110),
                      width: 0.7,
                    ),
                  ),
                ),
                child: Text(
                  faceLabel.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: (width * 0.11).clamp(6.5, 9.5),
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                    color: cardColor,
                    height: 1.05,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),

            // Corner suit indicator accent inside artwork frame
            Positioned(
              top: 2,
              left: 3,
              child: Text(
                card.getSuitSymbol(),
                style: TextStyle(
                  fontSize: (width * 0.11).clamp(7.0, 10.0),
                  color: cardColor,
                  height: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackFaceEmblem(Color cardColor, String faceLabel) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [cardColor.withAlpha(24), cardColor.withAlpha(56)],
        ),
      ),
      child: Center(
        child: Icon(
          card.rank == 13
              ? Icons.workspace_premium
              : card.rank == 12
                  ? Icons.auto_awesome
                  : Icons.shield,
          color: cardColor,
          size: width * 0.28,
        ),
      ),
    );
  }

  Widget _buildCenterSymbols(Color cardColor) {
    final symbol = card.getSuitSymbol();
    final rank = card.rank;

    if (rank == 1) {
      // Large Ace
      return Text(
        symbol,
        style: TextStyle(
          fontSize: width * 0.5,
          color: cardColor,
        ),
      );
    }

    // For 2-7, show pip pattern
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 4,
      runSpacing: 2,
      children: List.generate(
        rank > 7 ? 7 : rank,
        (i) => Text(
          symbol,
          style: TextStyle(fontSize: width * 0.18, color: cardColor),
        ),
      ),
    );
  }

  Widget _buildCorner(Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _getRankDisplay(),
          style: TextStyle(
            fontSize: width * 0.16,
            fontWeight: FontWeight.w900,
            color: color,
            height: 1,
          ),
        ),
        Text(
          card.getSuitSymbol(),
          style: TextStyle(
            fontSize: width * 0.12,
            color: color,
            height: 1,
          ),
        ),
      ],
    );
  }

  Color _getCardColor() {
    if (card.suit == 'hearts' || card.suit == 'diamonds') {
      return const Color(0xFFB71C1C);
    }
    return const Color(0xFF1A1A2E);
  }

  String _getRankDisplay() {
    switch (card.rank) {
      case 1:
        return 'A';
      case 11:
        return 'J';
      case 12:
        return 'Q';
      case 13:
        return 'K';
      default:
        return card.rank.toString();
    }
  }

  String? _getFaceCardAsset() {
    switch (card.rank) {
      case 11:
        return 'assets/images/cards/kawel.png';
      case 12:
        return 'assets/images/cards/moujira.png';
      case 13:
        return 'assets/images/cards/ray.png';
      default:
        return null;
    }
  }

  String _getFaceCardName() {
    switch (card.rank) {
      case 11:
        return 'Kawel';
      case 12:
        return 'Moujira';
      case 13:
        return 'Ray';
      default:
        return '';
    }
  }
}

/// Diamond pattern background painter
class _DiamondPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.goldOpacity(0.08)
      ..style = PaintingStyle.fill;

    final spacing = size.width / 5;

    for (var x = 0.0; x < size.width; x += spacing) {
      for (var y = 0.0; y < size.height; y += spacing) {
        final path = Path()
          ..moveTo(x + spacing / 2, y)
          ..lineTo(x + spacing, y + spacing / 2)
          ..lineTo(x + spacing / 2, y + spacing)
          ..lineTo(x, y + spacing / 2)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
