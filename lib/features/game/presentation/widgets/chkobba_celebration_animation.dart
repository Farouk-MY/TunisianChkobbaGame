import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../reactions/domain/reaction_models.dart';
import '../../domain/entities/card.dart' as game_card;
import '../celebrations/special_event_controllers.dart';

/// Premium, multi-stage royal celebration animation for **CHKOBBA** ("شكوبة!").
///
/// Driven exclusively by a normalized [progress] (`0.0 → 1.0`) whose duration
/// equals the exact playback duration of the active speaker's ElevenLabs
/// recording (`chkoba_man.mp3` for King, `chkoba_women.mp3` for Queen).
///
/// Visual choreography:
/// - `0.00–0.28`: Anticipation spotlight + captured cards sweeping along curved
///   Bézier arcs toward the table center with golden ribbon trails.
/// - `0.16–0.48`: Brief golden-ivory light flash + dual concentric royal
///   shockwave rings + 12-ray sunburst + rotating royal halo.
/// - `0.20–0.84`: Dynamic entrance of "شكوبة!" with slight rotation, damped
///   elastic bounce, diagonal gold-leaf shimmer sweep, King crown / Queen
///   diadem crest, and 28 twinkling star/suit particles radiating outward.
/// - `0.82–1.00`: Smooth upward settle and fade-out finishing with the voice.
class ChkobbaCelebrationAnimation extends StatelessWidget {
  const ChkobbaCelebrationAnimation({
    super.key,
    required this.progress,
    required this.payload,
    this.reducedMotion = false,
    this.isRedTheme = true,
  });

  final Animation<double> progress;
  final SpecialEventPayload payload;
  final bool reducedMotion;
  final bool isRedTheme;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: progress,
          builder: (context, _) {
            final t = progress.value.clamp(0.0, 1.0);
            if (reducedMotion) {
              return _buildReducedMotion(t);
            }
            return _buildFullChoreography(t);
          },
        ),
      ),
    );
  }

  Widget _buildReducedMotion(double t) {
    final fadeIn = _interval(t, 0.0, 0.16);
    final fadeOut = 1.0 - Curves.easeInOut.transform(_interval(t, 0.80, 1.0));
    final opacity = (fadeIn * fadeOut).clamp(0.0, 1.0);
    if (opacity <= 0.001) return const SizedBox.shrink();

    final primary = payload.isPositiveForLocal
        ? const Color(0xFFD4A017)
        : const Color(0xFF7C4DFF);
    return Opacity(
      opacity: opacity,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF2B0B1B).withAlpha(235),
                const Color(0xFF4A1228).withAlpha(235),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: primary, width: 2),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(110),
                blurRadius: 18,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'شكوبة!',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFFFFE082),
                  shadows: [
                    Shadow(
                      color: Colors.black.withAlpha(140),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${payload.actorName}  •  +1',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFullChoreography(double t) {
    // Master exit fade across 0.82 -> 1.00
    final exitT = Curves.easeInOutCubic.transform(_interval(t, 0.82, 1.0));
    final masterOpacity = (1.0 - exitT).clamp(0.0, 1.0);
    if (masterOpacity <= 0.001) return const SizedBox.shrink();

    // Wordmark entrance: anticipation -> elastic pop -> damped settle
    final wordIn = _interval(t, 0.19, 0.50);
    final wordScale = _elasticBounceScale(wordIn) * (1.0 - 0.05 * exitT);
    final wordRotation = _dampedWordRotation(wordIn);
    final wordOpacity =
        (Curves.easeOutCubic.transform(_interval(t, 0.18, 0.30)) *
                masterOpacity)
            .clamp(0.0, 1.0);
    final shimmerShift = _interval(t, 0.28, 0.82);

    // Subtle non-obstructive spotlight vignette around center
    final vignetteIn = Curves.easeOut.transform(_interval(t, 0.0, 0.18));
    final vignetteOpacity = (vignetteIn * masterOpacity * 0.42).clamp(0.0, 0.42);

    // Brief golden flash peaking at impact (t = 0.22)
    final flashRise = _interval(t, 0.16, 0.22);
    final flashDecay = 1.0 - Curves.easeOutCubic.transform(_interval(t, 0.22, 0.38));
    final flashOpacity = (flashRise * flashDecay * 0.34).clamp(0.0, 0.34);

    final sweepCards = <game_card.Card>[
      if (payload.playedCard != null) payload.playedCard!,
      ...payload.capturedCards,
    ].take(5).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final ultraCompact = constraints.maxHeight <= 345;
        final compact =
            constraints.maxHeight < 420 || constraints.maxWidth < 700;
        final titleSize = ultraCompact ? 34.0 : (compact ? 44.0 : 56.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            // Layer 1: Soft radial royal vignette (keeps board visible)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 0.82,
                  colors: [
                    Color.fromRGBO(32, 7, 18, vignetteOpacity),
                    Color.fromRGBO(18, 4, 10, vignetteOpacity * 0.45),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),

            // Layer 2: Curved card sweep, sunburst, golden rings & star particles
            CustomPaint(
              painter: _ChkobbaCelebrationPainter(
                progress: t,
                masterOpacity: masterOpacity,
                isPositiveForLocal: payload.isPositiveForLocal,
                character: payload.character,
                cards: sweepCards,
              ),
              size: Size.infinite,
            ),

            // Layer 3: Brief golden radial impact flash
            if (flashOpacity > 0.002)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.65,
                    colors: [
                      const Color(0xFFFFF6D1)
                          .withAlpha((flashOpacity * 255).round()),
                      const Color(0xFFFFCA28)
                          .withAlpha((flashOpacity * 170).round()),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),

            // Layer 4: Royal crest + dynamic "شكوبة!" calligraphy + score pill
            if (wordOpacity > 0.002)
              Center(
                child: Opacity(
                  opacity: wordOpacity,
                  child: Transform.translate(
                    offset: Offset(0, -10.0 * exitT),
                    child: Transform.rotate(
                      angle: wordRotation,
                      child: Transform.scale(
                        scale: wordScale.clamp(0.01, 1.4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Royal King crown or Queen diadem crest
                            SizedBox(
                              width: compact ? 52 : 64,
                              height: compact ? 28 : 34,
                              child: CustomPaint(
                                painter: _RoyalCrestPainter(
                                  character: payload.character,
                                  shimmer: shimmerShift,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),

                            // Embossed "شكوبة!" with animated gold-leaf shimmer
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                // Deep ruby-gold shadow outline
                                Text(
                                  'شكوبة!',
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    fontSize: titleSize,
                                    fontWeight: FontWeight.w900,
                                    height: 1.08,
                                    foreground: Paint()
                                      ..style = PaintingStyle.stroke
                                      ..strokeWidth = compact ? 7 : 9
                                      ..strokeJoin = StrokeJoin.round
                                      ..color = payload.isPositiveForLocal
                                          ? const Color(0xFF4E0A1D)
                                          : const Color(0xFF21124A),
                                    shadows: [
                                      Shadow(
                                        color: const Color(0xFFFFD54F)
                                            .withAlpha(180),
                                        blurRadius: 22,
                                      ),
                                      const Shadow(
                                        color: Colors.black87,
                                        blurRadius: 12,
                                        offset: Offset(0, 5),
                                      ),
                                    ],
                                  ),
                                ),
                                // Shimmering gold-leaf fill
                                ShaderMask(
                                  shaderCallback: (bounds) {
                                    final shift = shimmerShift * 2.4 - 0.7;
                                    return LinearGradient(
                                      begin: Alignment(-1.0 + shift, -0.4),
                                      end: Alignment(shift, 0.4),
                                      colors: payload.isPositiveForLocal
                                          ? const [
                                              Color(0xFFFFB300),
                                              Color(0xFFFFF8DC),
                                              Color(0xFFFFD54F),
                                              Color(0xFFE69500),
                                            ]
                                          : const [
                                              Color(0xFFB388FF),
                                              Color(0xFFFFFFFF),
                                              Color(0xFFFFD54F),
                                              Color(0xFF9575CD),
                                            ],
                                      stops: const [0.0, 0.42, 0.65, 1.0],
                                    ).createShader(bounds);
                                  },
                                  child: Text(
                                    'شكوبة!',
                                    textDirection: TextDirection.rtl,
                                    style: TextStyle(
                                      fontSize: titleSize,
                                      fontWeight: FontWeight.w900,
                                      height: 1.08,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 6),

                            // Compact royal badge (actor name + "+1")
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: payload.isPositiveForLocal
                                      ? const [
                                          Color(0xE63D0919),
                                          Color(0xE66D122C),
                                        ]
                                      : const [
                                          Color(0xE6251847),
                                          Color(0xE6422A7A),
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: const Color(0xFFFFE082).withAlpha(210),
                                  width: 1.4,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withAlpha(110),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    payload.character == MascotCharacter.king
                                        ? Icons.workspace_premium_rounded
                                        : Icons.auto_awesome_rounded,
                                    size: 15,
                                    color: const Color(0xFFFFE082),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${payload.actorName}  •  CHKOBBA  +1',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.7,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  static double _interval(double t, double begin, double end) {
    if (end <= begin) return t >= end ? 1.0 : 0.0;
    return ((t - begin) / (end - begin)).clamp(0.0, 1.0);
  }

  static double _elasticBounceScale(double x) {
    if (x <= 0.0) return 0.0;
    if (x >= 1.0) return 1.0;
    // Snappy damped overshoot: 0 -> 1.22 -> 0.94 -> 1.03 -> 1.0
    final decay = math.exp(-5.4 * x);
    return 1.0 - decay * math.cos(x * math.pi * 2.55);
  }

  static double _dampedWordRotation(double x) {
    if (x <= 0.0 || x >= 1.0) return 0.0;
    return -0.14 * math.exp(-5.0 * x) * math.cos(x * math.pi * 2.2);
  }
}

class _ChkobbaCelebrationPainter extends CustomPainter {
  _ChkobbaCelebrationPainter({
    required this.progress,
    required this.masterOpacity,
    required this.isPositiveForLocal,
    required this.character,
    required this.cards,
  });

  final double progress;
  final double masterOpacity;
  final bool isPositiveForLocal;
  final MascotCharacter character;
  final List<game_card.Card> cards;

  static const int _sparkleCount = 28;
  static final List<_RoyalSparkle> _sparkles = List.generate(_sparkleCount, (i) {
    final rng = math.Random(107 + i * 31);
    final baseAngle = (i / _sparkleCount) * math.pi * 2 + rng.nextDouble() * 0.2;
    return _RoyalSparkle(
      angle: baseAngle,
      spiralTwist: (rng.nextBool() ? 1 : -1) * (0.28 + rng.nextDouble() * 0.35),
      distanceFactor: 0.55 + rng.nextDouble() * 0.72,
      radius: 2.5 + rng.nextDouble() * 4.5,
      phaseOffset: rng.nextDouble() * math.pi * 2,
      delay: rng.nextDouble() * 0.14,
      isDiamondGlint: i % 3 == 0,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * 0.46;

    // 1. Curved card sweep toward center (t: 0.00 -> 0.28)
    _paintCurvedCardSweep(canvas, center, size);

    // 2. 12-ray royal sunburst & golden circular shockwaves (t: 0.16 -> 0.85)
    _paintGoldenBurstAndRays(canvas, center, maxR);

    // 3. Radiating sparkling particles & tiny golden suit glints (t: 0.20 -> 0.96)
    _paintSparkles(canvas, center, maxR);
  }

  void _paintCurvedCardSweep(Canvas canvas, Offset center, Size size) {
    final sweepT = (progress / 0.28).clamp(0.0, 1.0);
    if (sweepT <= 0.0 || progress > 0.33) return;

    final cardCount = cards.isEmpty ? 4 : cards.length;
    final fadeOut = progress <= 0.22
        ? 1.0
        : (1.0 - ((progress - 0.22) / 0.11).clamp(0.0, 1.0));
    final eased = Curves.easeInOutCubic.transform(sweepT);

    final startRadiusX = size.width * 0.34;
    final startRadiusY = size.height * 0.30;

    for (var i = 0; i < cardCount; i++) {
      final startAngle = -math.pi * 0.82 +
          (cardCount == 1 ? 0.5 : i / (cardCount - 1)) * math.pi * 1.64;
      final p0 = Offset(
        center.dx + math.cos(startAngle) * startRadiusX,
        center.dy + math.sin(startAngle) * startRadiusY,
      );
      // Curved quadratic Bézier control point creates an elegant inward swirl
      final ctrlAngle = startAngle + (i.isEven ? 0.65 : -0.65);
      final p1 = Offset(
        center.dx + math.cos(ctrlAngle) * startRadiusX * 0.56,
        center.dy + math.sin(ctrlAngle) * startRadiusY * 0.56,
      );
      final p2 = center;

      // Golden ribbon trail behind each sweeping card
      final trailPath = Path();
      const steps = 12;
      final trailStart = (eased - 0.36).clamp(0.0, 1.0);
      for (var s = 0; s <= steps; s++) {
        final u = trailStart + (eased - trailStart) * (s / steps);
        final pt = _quadBezier(p0, p1, p2, u);
        if (s == 0) {
          trailPath.moveTo(pt.dx, pt.dy);
        } else {
          trailPath.lineTo(pt.dx, pt.dy);
        }
      }
      final trailPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * (1.0 - eased * 0.5)
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFD54F)
            .withAlpha((fadeOut * 165).round().clamp(0, 255));
      canvas.drawPath(trailPath, trailPaint);

      // Draw curved mini card silhouette converging to center
      final pos = _quadBezier(p0, p1, p2, eased);
      final cardScale = (1.0 - 0.45 * eased) * fadeOut;
      if (cardScale <= 0.05) continue;

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate((1.0 - eased) * (i.isEven ? -0.45 : 0.45));
      canvas.scale(cardScale);

      final rect = Rect.fromCenter(center: Offset.zero, width: 34, height: 48);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
      canvas.drawRRect(
        rrect,
        Paint()..color = const Color(0xFFFFFBF2).withAlpha((fadeOut * 240).round()),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFFFC107).withAlpha((fadeOut * 230).round()),
      );

      // Draw actual rank & suit glyph when card data is available, else classic seal
      final isRedSuit = i < cards.length
          ? (cards[i].suit == 'hearts' || cards[i].suit == 'diamonds')
          : i.isEven;
      final suitColor = (isRedSuit
              ? const Color(0xFFD32F2F)
              : const Color(0xFF1A1A2E))
          .withAlpha((fadeOut * 235).round());

      if (i < cards.length) {
        final rankGlyph = _rankGlyph(cards[i].rank);
        final suitGlyph = cards[i].getSuitSymbol();
        final tp = TextPainter(
          text: TextSpan(
            children: [
              TextSpan(
                text: '$rankGlyph\n',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: suitColor,
                  height: 0.95,
                ),
              ),
              TextSpan(
                text: suitGlyph,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: suitColor,
                  height: 1.0,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      } else {
        final sealPaint = Paint()..color = suitColor;
        final sealPath = Path()
          ..moveTo(0, -8)
          ..lineTo(6.5, 0)
          ..lineTo(0, 8)
          ..lineTo(-6.5, 0)
          ..close();
        canvas.drawPath(sealPath, sealPaint);
      }

      canvas.restore();
    }
  }

  static String _rankGlyph(int rank) {
    switch (rank) {
      case 1:
        return 'A';
      case 11:
        return 'J';
      case 12:
        return 'Q';
      case 13:
        return 'K';
      default:
        return rank.toString();
    }
  }

  void _paintGoldenBurstAndRays(Canvas canvas, Offset center, double maxR) {
    final burstT = ((progress - 0.16) / 0.48).clamp(0.0, 1.0);
    if (burstT <= 0.0) return;

    final primaryGold = isPositiveForLocal
        ? const Color(0xFFFFD54F)
        : const Color(0xFFB388FF);
    final warmAmber = isPositiveForLocal
        ? const Color(0xFFFF8F00)
        : const Color(0xFF7C4DFF);

    // Subtle rotating 12-ray royal sunburst
    final rayFade = Curves.easeOut.transform(((progress - 0.17) / 0.14).clamp(0.0, 1.0)) *
        masterOpacity *
        0.24;
    if (rayFade > 0.005) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(progress * 0.55);
      final rayPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            primaryGold.withAlpha((rayFade * 255).round()),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: maxR * 1.15));

      const rayCount = 12;
      for (var i = 0; i < rayCount; i++) {
        final a0 = (i / rayCount) * math.pi * 2;
        final a1 = a0 + (math.pi / rayCount) * 0.55;
        final r = maxR * (0.95 + 0.2 * math.sin(progress * 6 + i));
        final path = Path()
          ..moveTo(0, 0)
          ..lineTo(math.cos(a0) * r, math.sin(a0) * r)
          ..lineTo(math.cos(a1) * r, math.sin(a1) * r)
          ..close();
        canvas.drawPath(path, rayPaint);
      }
      canvas.restore();
    }

    // Dual concentric golden circular shockwave rings
    final ring1T = Curves.easeOutCubic.transform(burstT);
    final ring1Alpha = ((1.0 - ring1T) * 0.85 * masterOpacity).clamp(0.0, 1.0);
    if (ring1Alpha > 0.01) {
      // Expanding 8-point Tunisian geometric golden star crest (Rub el Hizb)
      final starSide = maxR * (0.24 + 0.68 * ring1T);
      final starPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (2.6 * (1.0 - ring1T * 0.6)).clamp(0.9, 2.6)
        ..color = primaryGold.withAlpha((ring1Alpha * 165).round());
      for (final rot in [0.0, math.pi / 4]) {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(rot + progress * 0.35);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: starSide, height: starSide),
          starPaint,
        );
        canvas.restore();
      }

      canvas.drawCircle(
        center,
        maxR * (0.18 + 0.96 * ring1T),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (6.5 * (1.0 - ring1T)).clamp(1.0, 6.5)
          ..color = primaryGold.withAlpha((ring1Alpha * 255).round()),
      );
    }

    final ring2Raw = ((progress - 0.22) / 0.46).clamp(0.0, 1.0);
    if (ring2Raw > 0.0) {
      final ring2T = Curves.easeOutQuart.transform(ring2Raw);
      final ring2Alpha =
          ((1.0 - ring2T) * 0.65 * masterOpacity).clamp(0.0, 1.0);
      if (ring2Alpha > 0.01) {
        canvas.drawCircle(
          center,
          maxR * (0.14 + 0.78 * ring2T),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (4.0 * (1.0 - ring2T)).clamp(0.8, 4.0)
            ..color = warmAmber.withAlpha((ring2Alpha * 255).round()),
        );
      }
    }
  }

  void _paintSparkles(Canvas canvas, Offset center, double maxR) {
    final baseT = ((progress - 0.19) / 0.76).clamp(0.0, 1.0);
    if (baseT <= 0.0) return;

    final colors = isPositiveForLocal
        ? const [
            Color(0xFFFFF8DC),
            Color(0xFFFFD54F),
            Color(0xFFFFAB00),
            Color(0xFFFF6E40),
          ]
        : const [
            Color(0xFFFFFFFF),
            Color(0xFFFFD54F),
            Color(0xFFB388FF),
            Color(0xFFEA80FC),
          ];

    for (var i = 0; i < _sparkleCount; i++) {
      final sp = _sparkles[i];
      final localT = ((baseT - sp.delay) / (1.0 - sp.delay)).clamp(0.0, 1.0);
      if (localT <= 0.0 || localT >= 1.0) continue;

      final eased = Curves.easeOutQuart.transform(localT);
      final angle = sp.angle + sp.spiralTwist * eased;
      final dist = maxR * (0.20 + sp.distanceFactor * eased);
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );

      final twinkle = 0.55 + 0.45 * math.sin(localT * 14.0 + sp.phaseOffset);
      final alpha = (math.sin(localT * math.pi) * twinkle * masterOpacity)
          .clamp(0.0, 1.0);
      if (alpha <= 0.01) continue;

      final paint = Paint()
        ..color = colors[i % colors.length].withAlpha((alpha * 255).round());

      if (sp.isDiamondGlint) {
        _drawFourPointStar(canvas, pos, sp.radius * 1.45, paint);
      } else {
        canvas.drawCircle(pos, sp.radius * (0.7 + 0.4 * twinkle), paint);
      }
    }
  }

  static void _drawFourPointStar(
    Canvas canvas,
    Offset c,
    double r,
    Paint paint,
  ) {
    final inner = r * 0.28;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + inner, c.dy - inner)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx + inner, c.dy + inner)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - inner, c.dy + inner)
      ..lineTo(c.dx - r, c.dy)
      ..lineTo(c.dx - inner, c.dy - inner)
      ..close();
    canvas.drawPath(path, paint);
  }

  static Offset _quadBezier(Offset p0, Offset p1, Offset p2, double t) {
    final inv = 1.0 - t;
    return Offset(
      inv * inv * p0.dx + 2 * inv * t * p1.dx + t * t * p2.dx,
      inv * inv * p0.dy + 2 * inv * t * p1.dy + t * t * p2.dy,
    );
  }

  @override
  bool shouldRepaint(covariant _ChkobbaCelebrationPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.masterOpacity != masterOpacity ||
      oldDelegate.character != character;
}

class _RoyalCrestPainter extends CustomPainter {
  _RoyalCrestPainter({
    required this.character,
    required this.shimmer,
  });

  final MascotCharacter character;
  final double shimmer;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final goldPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(-1.0 + shimmer * 2, 0),
        end: Alignment(shimmer * 2, 1),
        colors: const [
          Color(0xFFFFB300),
          Color(0xFFFFF8DC),
          Color(0xFFFFD54F),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFF5D1F00);

    final path = Path();
    if (character == MascotCharacter.king) {
      // Classic 5-point royal Tunisian King crown
      path
        ..moveTo(w * 0.12, h * 0.88)
        ..lineTo(w * 0.06, h * 0.28)
        ..lineTo(w * 0.30, h * 0.56)
        ..lineTo(w * 0.50, h * 0.12)
        ..lineTo(w * 0.70, h * 0.56)
        ..lineTo(w * 0.94, h * 0.28)
        ..lineTo(w * 0.88, h * 0.88)
        ..close();
    } else {
      // Ornate curved Queen tiara / diadem
      path
        ..moveTo(w * 0.10, h * 0.88)
        ..quadraticBezierTo(w * 0.18, h * 0.42, w * 0.32, h * 0.54)
        ..quadraticBezierTo(w * 0.42, h * 0.16, w * 0.50, h * 0.08)
        ..quadraticBezierTo(w * 0.58, h * 0.16, w * 0.68, h * 0.54)
        ..quadraticBezierTo(w * 0.82, h * 0.42, w * 0.90, h * 0.88)
        ..close();
    }

    canvas.drawPath(path, goldPaint);
    canvas.drawPath(path, strokePaint);

    // Center ruby jewel
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.64),
      h * 0.12,
      Paint()..color = const Color(0xFFE53935),
    );
  }

  @override
  bool shouldRepaint(covariant _RoyalCrestPainter oldDelegate) =>
      oldDelegate.shimmer != shimmer || oldDelegate.character != character;
}

class _RoyalSparkle {
  final double angle;
  final double spiralTwist;
  final double distanceFactor;
  final double radius;
  final double phaseOffset;
  final double delay;
  final bool isDiamondGlint;

  const _RoyalSparkle({
    required this.angle,
    required this.spiralTwist,
    required this.distanceFactor,
    required this.radius,
    required this.phaseOffset,
    required this.delay,
    required this.isDiamondGlint,
  });
}
