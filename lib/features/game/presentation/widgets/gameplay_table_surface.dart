import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

/// Compact miniature face-down card stack matching the game's burgundy-and-gold
/// Chkobba card backs. Used for opponent/teammate remaining cards and the draw deck.
class MiniCardBackStack extends StatelessWidget {
  const MiniCardBackStack({
    super.key,
    required this.count,
    this.cardWidth = 14,
    this.cardHeight = 20,
    this.maxVisibleCards = 3,
    this.showCountBadge = true,
    this.isRedTheme = true,
  });

  final int count;
  final double cardWidth;
  final double cardHeight;
  final int maxVisibleCards;
  final bool showCountBadge;
  final bool isRedTheme;

  @override
  Widget build(BuildContext context) {
    final visible = count.clamp(0, maxVisibleCards);
    if (visible == 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: isRedTheme
              ? Colors.white.withAlpha(14)
              : Colors.black.withAlpha(12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '0',
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: isRedTheme ? Colors.white54 : AppColors.grey600,
          ),
        ),
      );
    }

    final overlap = cardWidth * 0.48;
    final stackWidth = cardWidth + (visible - 1) * overlap;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: stackWidth,
          height: cardHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < visible; i++)
                Positioned(
                  left: i * overlap,
                  top: 0,
                  child: Transform.rotate(
                    angle: (i - (visible - 1) / 2) * 0.08,
                    child: Container(
                      width: cardWidth,
                      height: cardHeight,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF6B1230), Color(0xFF3E081B)],
                        ),
                        borderRadius: BorderRadius.circular(3.5),
                        border: Border.all(
                          color: AppColors.gold.withAlpha(210),
                          width: 0.9,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(90),
                            blurRadius: 2.5,
                            offset: const Offset(0.5, 1),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Container(
                          width: cardWidth * 0.42,
                          height: cardWidth * 0.42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.gold.withAlpha(220),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (showCountBadge) ...[
          const SizedBox(width: 4),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: isRedTheme ? Colors.white : AppColors.grey900,
            ),
          ),
        ],
      ],
    );
  }
}

/// Polished central Tunisian Chkobba green felt tabletop preserving the classic
/// radial green surface (`#1E6A26 -> #0E3E12`), concentric center rings, and
/// warm wood rail (`#8B4513` Red / `#6B3E26` White), upgraded with depth,
/// subtle inner brass pinstripe, and an integrated corner draw-deck indicator.
class PolishedChkobbaTableSurface extends StatelessWidget {
  const PolishedChkobbaTableSurface({
    super.key,
    required this.tableKey,
    required this.isRedTheme,
    required this.borderColor,
    required this.isDragHighlighted,
    required this.marginH,
    required this.marginV,
    required this.deckCount,
    required this.isCompact,
    required this.child,
    this.topBanner,
    this.bottomBanner,
  });

  final GlobalKey tableKey;
  final bool isRedTheme;
  final Color borderColor;
  final bool isDragHighlighted;
  final double marginH;
  final double marginV;
  final int deckCount;
  final bool isCompact;
  final Widget child;
  final Widget? topBanner;
  final Widget? bottomBanner;

  @override
  Widget build(BuildContext context) {
    final radius = isCompact ? 16.0 : 20.0;

    return Container(
      key: tableKey,
      margin: EdgeInsets.symmetric(horizontal: marginH, vertical: marginV),
      decoration: BoxDecoration(
        gradient: const RadialGradient(
          center: Alignment.center,
          radius: 0.92,
          colors: [
            Color(0xFF21752A),
            Color(0xFF15531B),
            Color(0xFF0C3610),
          ],
          stops: [0.0, 0.58, 1.0],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor,
          width: isDragHighlighted ? 3.4 : (isCompact ? 3.0 : 3.8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isRedTheme ? 125 : 55),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
          if (isDragHighlighted)
            BoxShadow(
              color: borderColor.withAlpha(115),
              blurRadius: 14,
              spreadRadius: 1,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 3.2),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Preserved concentric target rings + subtle inner gold felt trim
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _PolishedFeltPatternPainter(
                    compact: isCompact,
                  ),
                ),
              ),
            ),

            // Soft edge vignette for tactile tabletop depth
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius - 3.2),
                    border: Border.all(
                      color: AppColors.gold.withAlpha(42),
                      width: 1.0,
                    ),
                    gradient: RadialGradient(
                      center: Alignment.center,
                      radius: 1.08,
                      colors: [
                        Colors.transparent,
                        Colors.black.withAlpha(48),
                      ],
                      stops: const [0.72, 1.0],
                    ),
                  ),
                ),
              ),
            ),

            // Compact Draw Deck Stack tucked cleanly inside inner top-right corner
            if (deckCount > 0)
              PositionedDirectional(
                top: isCompact ? 5 : 7,
                end: isCompact ? 6 : 9,
                child: IgnorePointer(
                  child: Container(
                    key: const ValueKey('table_deck_indicator'),
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 6 : 8,
                      vertical: isCompact ? 3 : 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withAlpha(95),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.gold.withAlpha(90),
                        width: 1,
                      ),
                    ),
                    child: MiniCardBackStack(
                      count: deckCount,
                      cardWidth: isCompact ? 11 : 13,
                      cardHeight: isCompact ? 16 : 19,
                      maxVisibleCards: 2,
                      showCountBadge: true,
                      isRedTheme: true,
                    ),
                  ),
                ),
              ),

            // Main table card area
            child,

            if (topBanner != null) topBanner!,
            if (bottomBanner != null) bottomBanner!,
          ],
        ),
      ),
    );
  }
}

class _PolishedFeltPatternPainter extends CustomPainter {
  const _PolishedFeltPatternPainter({required this.compact});

  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.36;

    // Preserved subtle concentric Chkobba table rings
    final ringPaint = Paint()
      ..color = Colors.white.withAlpha(11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(center, radius * i * 0.42, ringPaint);
    }

    // Subtle inset brass hairline oval/rectangle framing the felt
    final inset = compact ? 7.0 : 10.0;
    final frameRect = Rect.fromLTWH(
      inset,
      inset,
      (size.width - inset * 2).clamp(1.0, size.width),
      (size.height - inset * 2).clamp(1.0, size.height),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect, Radius.circular(compact ? 10 : 14)),
      Paint()
        ..color = AppColors.gold.withAlpha(22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Subtle Tunisian corner diamond inlays
    final diamondPaint = Paint()
      ..color = AppColors.gold.withAlpha(32)
      ..style = PaintingStyle.fill;
    final dSize = compact ? 3.5 : 4.5;
    final cornerOff = inset + (compact ? 7.0 : 9.0);
    for (final pt in [
      Offset(cornerOff, cornerOff),
      Offset(size.width - cornerOff, cornerOff),
      Offset(cornerOff, size.height - cornerOff),
      Offset(size.width - cornerOff, size.height - cornerOff),
    ]) {
      final path = Path()
        ..moveTo(pt.dx, pt.dy - dSize)
        ..lineTo(pt.dx + dSize, pt.dy)
        ..lineTo(pt.dx, pt.dy + dSize)
        ..lineTo(pt.dx - dSize, pt.dy)
        ..close();
      canvas.drawPath(path, diamondPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PolishedFeltPatternPainter oldDelegate) =>
      oldDelegate.compact != compact;
}
