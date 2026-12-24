import 'dart:math' as math;
import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';
import '../../../reactions/domain/reaction_models.dart';
import '../celebrations/special_event_controllers.dart';

/// Unique, playful snake-inspired celebration animation for **HAYYA** ("الحيّة!", 7♦).
///
/// Completely distinct in palette, motion, and geometry from Chkobba:
/// - Driven 1:1 by normalized [progress] (`0.0 → 1.0`) matching the exact
///   duration of `Haya_man.mp3` (King) or `Haya_women.mp3` (Queen).
/// - `0.00–0.22`: Illuminated `7♦` Dinari card pulse at the captured card's
///   table origin.
/// - `0.06–0.84`: Stylized emerald-and-gold serpent emerges smoothly from the
///   `7♦` card, slithers along an organic S-curve with body naturally following
///   head tangents, coils elegantly around center, delivers two quick playful
///   forked-tongue flicks + eye wink, and trails sparkling diamond dust.
/// - `0.26–0.82`: Dynamic entrance of "الحيّة!" calligraphy + `7♦ +1` badge.
/// - `0.78–1.00`: Serpent curls smoothly inward along its spiral tail and
///   dissolves as the spoken recording finishes.
class HayyaSnakeAnimation extends StatelessWidget {
  const HayyaSnakeAnimation({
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
            return _buildFullSerpentChoreography(t);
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

    return Opacity(
      opacity: opacity,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 15),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xEE083B2E), Color(0xEE0F5B44)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFFFE082), width: 2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF10B981).withAlpha(110),
                blurRadius: 18,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _SevenDiamondsMiniCard(scale: 0.92),
              const SizedBox(width: 14),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'الحيّة!',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFFFE082),
                    ),
                  ),
                  Text(
                    '${payload.actorName}  •  7♦  +1',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFullSerpentChoreography(double t) {
    final exitT = Curves.easeInOutCubic.transform(_interval(t, 0.80, 1.0));
    final masterOpacity = (1.0 - exitT).clamp(0.0, 1.0);
    if (masterOpacity <= 0.001) return const SizedBox.shrink();

    // Subtle jade-emerald atmospheric spotlight (leaves table visible)
    final auraOpacity =
        (Curves.easeOut.transform(_interval(t, 0.0, 0.20)) * masterOpacity * 0.34)
            .clamp(0.0, 0.34);

    // 7♦ origin card emergence pulse (0.00 -> 0.42)
    final cardPulseIn = Curves.easeOutBack.transform(_interval(t, 0.0, 0.16));
    final cardFadeOut =
        1.0 - Curves.easeInCubic.transform(_interval(t, 0.28, 0.46));
    final originCardOpacity = (cardPulseIn * cardFadeOut).clamp(0.0, 1.0);

    // Dynamic "الحيّة!" typography entrance (0.24 -> 0.84)
    final titleIn = _interval(t, 0.24, 0.52);
    final titleOpacity =
        (Curves.easeOutCubic.transform(_interval(t, 0.24, 0.35)) *
                masterOpacity)
            .clamp(0.0, 1.0);
    final titleScale = _sinuousBounce(titleIn) * (1.0 - 0.06 * exitT);
    final titleWaveY = math.sin(t * math.pi * 3.0) * 3.2 * (1.0 - exitT);

    return LayoutBuilder(
      builder: (context, constraints) {
        final ultraCompact = constraints.maxHeight <= 345;
        final compact =
            constraints.maxHeight < 420 || constraints.maxWidth < 700;
        final titleSize = ultraCompact ? 33.0 : (compact ? 42.0 : 52.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            // Layer 1: Subtle emerald-jade radial aura
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 0.78,
                  colors: [
                    Color.fromRGBO(6, 52, 40, auraOpacity),
                    Color.fromRGBO(4, 28, 22, auraOpacity * 0.45),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),

            // Layer 2: Stylized 7♦ card pulse at capture origin
            if (originCardOpacity > 0.01)
              Align(
                alignment: payload.originAlignment,
                child: Opacity(
                  opacity: originCardOpacity,
                  child: Transform.rotate(
                    angle: math.sin(t * 24) * 0.07 * (1.0 - _interval(t, 0.0, 0.3)),
                    child: Transform.scale(
                      scale: 0.72 + 0.38 * cardPulseIn,
                      child: _SevenDiamondsMiniCard(scale: compact ? 0.9 : 1.05),
                    ),
                  ),
                ),
              ),

            // Layer 3: Slithering emerald-gold serpent, coil, sparkles & tongue flick
            CustomPaint(
              painter: _HayyaSerpentPainter(
                progress: t,
                masterOpacity: masterOpacity,
                originAlignment: payload.originAlignment,
                character: payload.character,
              ),
              size: Size.infinite,
            ),

            // Layer 4: "الحيّة!" dynamic title + 7♦ jewel pill framed by the coil
            if (titleOpacity > 0.002)
              Center(
                child: Opacity(
                  opacity: titleOpacity,
                  child: Transform.translate(
                    offset: Offset(0, titleWaveY - 8.0 * exitT),
                    child: Transform.scale(
                      scale: titleScale.clamp(0.01, 1.35),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              // Deep emerald stroke outline
                              Text(
                                'الحيّة!',
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  fontSize: titleSize,
                                  fontWeight: FontWeight.w900,
                                  height: 1.08,
                                  foreground: Paint()
                                    ..style = PaintingStyle.stroke
                                    ..strokeWidth = compact ? 7 : 9
                                    ..strokeJoin = StrokeJoin.round
                                    ..color = const Color(0xFF042D22),
                                  shadows: [
                                    Shadow(
                                      color: const Color(0xFF34D399)
                                          .withAlpha(185),
                                      blurRadius: 20,
                                    ),
                                    const Shadow(
                                      color: Colors.black87,
                                      blurRadius: 12,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                              ),
                              // Emerald-gold lustrous fill
                              ShaderMask(
                                shaderCallback: (bounds) {
                                  final sweep = _interval(t, 0.28, 0.82) * 2.2 - 0.6;
                                  return LinearGradient(
                                    begin: Alignment(-1.0 + sweep, -0.3),
                                    end: Alignment(sweep, 0.5),
                                    colors: const [
                                      Color(0xFF6EE7B7),
                                      Color(0xFFFFF8DC),
                                      Color(0xFFFFD54F),
                                      Color(0xFF34D399),
                                    ],
                                    stops: const [0.0, 0.42, 0.66, 1.0],
                                  ).createShader(bounds);
                                },
                                child: Text(
                                  'الحيّة!',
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 4.5,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xE607382C),
                                  Color(0xE60F5944),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFFFFD54F).withAlpha(215),
                                width: 1.35,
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
                                const Text(
                                  '7♦',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFFF5252),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${payload.actorName}  •  EL HAYYA  +1',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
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
          ],
        );
      },
    );
  }

  static double _interval(double t, double begin, double end) {
    if (end <= begin) return t >= end ? 1.0 : 0.0;
    return ((t - begin) / (end - begin)).clamp(0.0, 1.0);
  }

  static double _sinuousBounce(double x) {
    if (x <= 0.0) return 0.0;
    if (x >= 1.0) return 1.0;
    return 1.0 - math.exp(-5.0 * x) * math.cos(x * math.pi * 2.25);
  }
}

class _SevenDiamondsMiniCard extends StatelessWidget {
  const _SevenDiamondsMiniCard({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final w = 48.0 * scale;
    final h = 68.0 * scale;
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF2),
        borderRadius: BorderRadius.circular(8 * scale),
        border: Border.all(color: const Color(0xFFFFC107), width: 2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE53935).withAlpha(155),
            blurRadius: 18,
            spreadRadius: 3,
          ),
          BoxShadow(
            color: const Color(0xFF10B981).withAlpha(120),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 5 * scale,
            top: 3 * scale,
            child: Text(
              '7',
              style: TextStyle(
                fontSize: 13 * scale,
                fontWeight: FontWeight.w900,
                color: const Color(0xFFD32F2F),
                height: 1.0,
              ),
            ),
          ),
          Center(
            child: Text(
              '♦',
              style: TextStyle(
                fontSize: 28 * scale,
                color: const Color(0xFFD32F2F),
                height: 1.0,
              ),
            ),
          ),
          Positioned(
            right: 5 * scale,
            bottom: 3 * scale,
            child: Text(
              '7',
              style: TextStyle(
                fontSize: 13 * scale,
                fontWeight: FontWeight.w900,
                color: const Color(0xFFD32F2F),
                height: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom vector painter rendering a playful, stylized emerald-and-gold
/// Tunisian Chkobba serpent following a smooth S-curve into an elegant coil
/// with natural tangent-following segments, diamond scales, sparkles, and
/// quick playful forked-tongue flicks.
class _HayyaSerpentPainter extends CustomPainter {
  _HayyaSerpentPainter({
    required this.progress,
    required this.masterOpacity,
    required this.originAlignment,
    required this.character,
  });

  final double progress;
  final double masterOpacity;
  final Alignment originAlignment;
  final MascotCharacter character;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rx = math.min(size.width * 0.25, 168.0);
    final ry = math.min(size.height * 0.28, 108.0);

    // Resolve origin from normalized Alignment [-1..1]
    final origin = Offset(
      center.dx + originAlignment.x * (size.width * 0.36),
      center.dy + originAlignment.y * (size.height * 0.34),
    );

    // Expanding emerald-and-gold double ripple halo as the serpent emerges from 7♦
    if (progress <= 0.36) {
      final rippleT = Curves.easeOutCubic.transform((progress / 0.36).clamp(0.0, 1.0));
      final rippleAlpha = ((1.0 - rippleT) * 0.8 * masterOpacity).clamp(0.0, 1.0);
      if (rippleAlpha > 0.01) {
        final baseR = math.min(size.shortestSide * 0.22, 72.0);
        canvas.drawCircle(
          origin,
          12.0 + baseR * rippleT,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (3.6 * (1.0 - rippleT)).clamp(0.8, 3.6)
            ..color = const Color(0xFF34D399).withAlpha((rippleAlpha * 255).round()),
        );
        canvas.drawCircle(
          origin,
          8.0 + baseR * 0.72 * rippleT,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (2.2 * (1.0 - rippleT)).clamp(0.6, 2.2)
            ..color = const Color(0xFFFFD54F).withAlpha((rippleAlpha * 215).round()),
        );
      }
    }

    // Master continuous spline: emerge from 7♦ -> sinuous S-curve -> graceful
    // royal loop framing center -> inward curl-away tip.
    final spline = Path()..moveTo(origin.dx, origin.dy);

    // S-curve approach toward lower-left then sweeping above center
    spline.cubicTo(
      origin.dx - rx * 0.65,
      origin.dy + ry * 0.35,
      center.dx - rx * 1.18,
      center.dy + ry * 0.15,
      center.dx - rx * 0.88,
      center.dy - ry * 0.56,
    );
    // Upper graceful arch across center
    spline.cubicTo(
      center.dx - rx * 0.48,
      center.dy - ry * 1.24,
      center.dx + rx * 0.58,
      center.dy - ry * 1.16,
      center.dx + rx * 0.96,
      center.dy - ry * 0.42,
    );
    // Right sweep wrapping below center into an elegant coil
    spline.cubicTo(
      center.dx + rx * 1.26,
      center.dy + ry * 0.24,
      center.dx + rx * 0.72,
      center.dy + ry * 1.06,
      center.dx - rx * 0.08,
      center.dy + ry * 0.94,
    );
    // Final playful inward curl to the upper-left flourish
    spline.cubicTo(
      center.dx - rx * 0.72,
      center.dy + ry * 0.82,
      center.dx - rx * 0.86,
      center.dy - ry * 0.08,
      center.dx - rx * 0.30,
      center.dy - ry * 0.46,
    );

    final metrics = spline.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final totalLen = metric.length;
    if (totalLen <= 1.0) return;

    // Head moves smoothly along the curve (`0.04 -> 0.99`), while the tail
    // trails by a graceful body length (`~0.38`) and catches up cleanly on exit.
    final slitherT = ((progress - 0.04) / 0.86).clamp(0.0, 1.0);
    final headRatio = Curves.easeInOutSine.transform(slitherT).clamp(0.02, 0.99);

    final exitCurlT =
        Curves.easeInCubic.transform(((progress - 0.72) / 0.26).clamp(0.0, 1.0));
    final bodySpan = 0.40 * (1.0 - exitCurlT * 0.95);
    final tailRatio = (headRatio - bodySpan).clamp(0.0, headRatio);

    final headDist = totalLen * headRatio;
    final tailDist = totalLen * tailRatio;
    final activeLen = headDist - tailDist;
    if (activeLen <= 4.0) return;

    final snakeAlpha =
        (Curves.easeOut.transform((progress / 0.14).clamp(0.0, 1.0)) *
                masterOpacity)
            .clamp(0.0, 1.0);
    if (snakeAlpha <= 0.01) return;

    // 1. Subtle shimmering motion wake trail behind the tail
    final wakeStart = (tailDist - totalLen * 0.18).clamp(0.0, tailDist);
    if (tailDist - wakeStart > 4.0) {
      final wakePath = metric.extractPath(wakeStart, tailDist);
      canvas.drawPath(
        wakePath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.0
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF34D399)
              .withAlpha((snakeAlpha * 65).round()),
      );
    }

    // 2. Sample natural undulating body points from tail -> head
    const stations = 36;
    final points = <Offset>[];
    final angles = <double>[];
    final maxBodyRadius = math.min(size.shortestSide * 0.032, 12.5);

    for (var i = 0; i <= stations; i++) {
      final frac = i / stations; // 0 = tail, 1 = head
      final dist = tailDist + activeLen * frac;
      final tangent = metric.getTangentForOffset(dist);
      if (tangent == null) continue;

      final angle = math.atan2(tangent.vector.dy, tangent.vector.dx);
      final normal = Offset(-math.sin(angle), math.cos(angle));

      // Gentle travelling lateral slither wave tapering to 0 at tail & head
      final envelope = math.sin(frac * math.pi);
      final wave = math.sin(frac * 10.5 - progress * 24.0) *
          maxBodyRadius *
          0.52 *
          envelope;

      points.add(tangent.position + normal * wave);
      angles.add(angle);
    }

    if (points.length < 3) return;

    // 3. Soft emerald-gold ambient glow beneath the body
    final spinePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      spinePath.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(
      spinePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = maxBodyRadius * 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
        ..color =
            const Color(0xFF10B981).withAlpha((snakeAlpha * 115).round()),
    );

    // 4. Tapered stylized body segments (tail -> neck) + golden diamond scales
    final bodyPaintDark = Paint()..style = PaintingStyle.fill;
    final bodyPaintCore = Paint()..style = PaintingStyle.fill;
    final scalePaint = Paint()
      ..color = const Color(0xFFFFD54F).withAlpha((snakeAlpha * 225).round());

    for (var i = 0; i < points.length - 1; i++) {
      final frac = i / (points.length - 1);
      // Taper: pointed tail -> plump mid-body -> slightly narrower neck
      final profile = frac < 0.75
          ? math.pow(frac / 0.75, 0.58).toDouble()
          : (1.0 - (frac - 0.75) * 0.55);
      final r = (maxBodyRadius * profile).clamp(2.2, maxBodyRadius);

      final p = points[i];
      bodyPaintDark.color = Color.lerp(
        const Color(0xFF047857),
        const Color(0xFF059669),
        frac,
      )!
          .withAlpha((snakeAlpha * 250).round());
      bodyPaintCore.color = Color.lerp(
        const Color(0xFF34D399),
        const Color(0xFF6EE7B7),
        frac,
      )!
          .withAlpha((snakeAlpha * 235).round());

      canvas.drawCircle(p, r, bodyPaintDark);
      canvas.drawCircle(
        Offset(p.dx, p.dy - r * 0.16),
        r * 0.66,
        bodyPaintCore,
      );

      // Ornate golden Dinari diamond dorsal markings every 3 stations
      if (i > 3 && i % 3 == 0 && i < points.length - 3) {
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(angles[i]);
        final dr = r * 0.46;
        final diamond = Path()
          ..moveTo(dr * 1.25, 0)
          ..lineTo(0, dr * 0.65)
          ..lineTo(-dr * 1.25, 0)
          ..lineTo(0, -dr * 0.65)
          ..close();
        canvas.drawPath(diamond, scalePaint);
        canvas.restore();
      }
    }

    // 5. Playful sculpted head, golden eyes, royal jewel & quick forked-tongue flick
    final headPos = points.last;
    final headAngle = angles.last;
    _paintPlayfulHead(
      canvas,
      headPos,
      headAngle,
      maxBodyRadius * 1.28,
      snakeAlpha,
    );

    // 6. Subtle drifting emerald & gold diamond sparkles along the slither wake
    _paintDiamondSparkles(canvas, metric, tailDist, headDist, snakeAlpha);
  }

  void _paintPlayfulHead(
    Canvas canvas,
    Offset pos,
    double angle,
    double headR,
    double alpha,
  ) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(angle);

    // Quick playful forked-tongue flicks at two moments while voice speaks
    final flick1 = _pulseWindow(progress, 0.30, 0.44);
    final flick2 = _pulseWindow(progress, 0.56, 0.70);
    final tongueExt = math.max(flick1, flick2);

    if (tongueExt > 0.02) {
      final len = headR * (1.25 * tongueExt);
      final wobble = math.sin(progress * 60.0) * headR * 0.18 * tongueExt;
      final tipX = headR * 0.95 + len;
      final tonguePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFF3D57).withAlpha((alpha * 255).round());

      final tongue = Path()
        ..moveTo(headR * 0.85, 0)
        ..quadraticBezierTo(
          headR * 0.85 + len * 0.55,
          wobble,
          tipX,
          wobble * 0.5,
        );
      canvas.drawPath(tongue, tonguePaint);

      // Delicate playful Y-fork at tip
      final forkLen = headR * 0.42 * tongueExt;
      canvas.drawLine(
        Offset(tipX, wobble * 0.5),
        Offset(tipX + forkLen, wobble * 0.5 - forkLen * 0.65),
        tonguePaint,
      );
      canvas.drawLine(
        Offset(tipX, wobble * 0.5),
        Offset(tipX + forkLen, wobble * 0.5 + forkLen * 0.65),
        tonguePaint,
      );
    }

    // Friendly rounded-diamond head contour
    final headPath = Path()
      ..moveTo(headR * 1.18, 0)
      ..cubicTo(headR * 0.8, headR * 0.92, -headR * 0.5, headR * 0.95, -headR * 0.95, headR * 0.45)
      ..quadraticBezierTo(-headR * 1.15, 0, -headR * 0.95, -headR * 0.45)
      ..cubicTo(-headR * 0.5, -headR * 0.95, headR * 0.8, -headR * 0.92, headR * 1.18, 0)
      ..close();

    canvas.drawPath(
      headPath,
      Paint()..color = const Color(0xFF047857).withAlpha((alpha * 255).round()),
    );
    canvas.drawPath(
      headPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFFFFD54F).withAlpha((alpha * 225).round()),
    );

    // Forehead royal diamond jewel (ruby for Queen, gold for King)
    final jewelColor = character == MascotCharacter.queen
        ? const Color(0xFFFF5252)
        : const Color(0xFFFFD54F);
    final jewel = Path()
      ..moveTo(headR * 0.12, 0)
      ..lineTo(-headR * 0.24, headR * 0.24)
      ..lineTo(-headR * 0.56, 0)
      ..lineTo(-headR * 0.24, -headR * 0.24)
      ..close();
    canvas.drawPath(
      jewel,
      Paint()..color = jewelColor.withAlpha((alpha * 245).round()),
    );

    // Expressive playful eyes with a cheeky wink around t = 0.48..0.55
    final wink = _pulseWindow(progress, 0.46, 0.55);
    final eyePaint = Paint()
      ..color = const Color(0xFFFFF59D).withAlpha((alpha * 255).round());
    final pupilPaint = Paint()
      ..color = const Color(0xFF06231B).withAlpha((alpha * 255).round());

    // Left eye (always bright and wide)
    final leftEye = Offset(headR * 0.34, -headR * 0.42);
    canvas.drawCircle(leftEye, headR * 0.24, eyePaint);
    canvas.drawCircle(
      leftEye + Offset(headR * 0.06, 0),
      headR * 0.12,
      pupilPaint,
    );

    // Right eye (winks playfully mid-animation!)
    final rightEye = Offset(headR * 0.34, headR * 0.42);
    if (wink > 0.45) {
      canvas.drawArc(
        Rect.fromCircle(center: rightEye, radius: headR * 0.22),
        0.2,
        math.pi - 0.4,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFF59D).withAlpha((alpha * 255).round()),
      );
    } else {
      canvas.drawCircle(rightEye, headR * 0.24, eyePaint);
      canvas.drawCircle(
        rightEye + Offset(headR * 0.06, 0),
        headR * 0.12,
        pupilPaint,
      );
    }

    canvas.restore();
  }

  void _paintDiamondSparkles(
    Canvas canvas,
    PathMetric metric,
    double tailDist,
    double headDist,
    double alpha,
  ) {
    const count = 14;
    for (var i = 0; i < count; i++) {
      final frac = i / count;
      final dist = tailDist + (headDist - tailDist) * frac;
      final tangent = metric.getTangentForOffset(dist);
      if (tangent == null) continue;

      final driftAngle = i * 2.1 + progress * 4.5;
      final driftRadius = 12.0 + (1.0 - frac) * 18.0;
      final pos = tangent.position +
          Offset(
            math.cos(driftAngle) * driftRadius,
            math.sin(driftAngle) * driftRadius,
          );
      final twinkle = (0.45 + 0.55 * math.sin(progress * 18.0 + i * 1.7));
      final sparkAlpha = (alpha * twinkle * 0.85).clamp(0.0, 1.0);
      final r = (2.6 + (i % 3) * 1.3) * twinkle;

      final color = i % 3 == 0
          ? const Color(0xFFFF5252) // ruby 7♦ glint
          : i % 2 == 0
              ? const Color(0xFFFFD54F) // gold sparkle
              : const Color(0xFF6EE7B7); // jade dust

      final diamond = Path()
        ..moveTo(pos.dx, pos.dy - r)
        ..lineTo(pos.dx + r * 0.72, pos.dy)
        ..lineTo(pos.dx, pos.dy + r)
        ..lineTo(pos.dx - r * 0.72, pos.dy)
        ..close();

      canvas.drawPath(
        diamond,
        Paint()..color = color.withAlpha((sparkAlpha * 255).round()),
      );
    }
  }

  static double _pulseWindow(double t, double start, double end) {
    if (t <= start || t >= end) return 0.0;
    final u = (t - start) / (end - start);
    return math.sin(u * math.pi).clamp(0.0, 1.0);
  }

  @override
  bool shouldRepaint(covariant _HayyaSerpentPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.masterOpacity != masterOpacity ||
      oldDelegate.originAlignment != originAlignment ||
      oldDelegate.character != character;
}
