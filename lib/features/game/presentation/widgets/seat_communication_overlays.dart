// lib/features/game/presentation/widgets/seat_communication_overlays.dart

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../reactions/data/quick_message_service.dart';
import '../../../reactions/data/reaction_service.dart';
import '../../../reactions/domain/quick_message_models.dart';
import '../../../reactions/domain/reaction_models.dart';
import '../../../reactions/presentation/widgets/reaction_widgets.dart';
import '../../domain/entities/game_state.dart';
import 'gameplay_landscape_metrics.dart';

/// Active popover tab for the unified in-game communication launcher.
enum CommsPopoverTab {
  none,
  reactions,
  quickPhrases,
}

/// Tracks the live `GlobalKey` anchors of the board `Stack` and all four
/// compass seats (`bottom`, `top`, `left`, `right`) so reactions and quick
/// speech bubbles originate directly from each player's visual seat.
class SeatAnchorRegistry {
  final GlobalKey boardStackKey = GlobalKey();
  final Map<TableSeatPosition, GlobalKey> _seatKeys = {
    for (final pos in TableSeatPosition.values) pos: GlobalKey(),
  };

  GlobalKey keyFor(TableSeatPosition pos) => _seatKeys[pos]!;

  Rect? resolveSeatRect(TableSeatPosition pos) {
    final stackBox =
        boardStackKey.currentContext?.findRenderObject() as RenderBox?;
    final seatBox =
        _seatKeys[pos]?.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null ||
        seatBox == null ||
        !stackBox.hasSize ||
        !seatBox.hasSize) {
      return null;
    }
    final topLeft = stackBox.globalToLocal(seatBox.localToGlobal(Offset.zero));
    return topLeft & seatBox.size;
  }

  Rect resolveSeatRectOrFallback(TableSeatPosition pos, Size boardSize) {
    final live = resolveSeatRect(pos);
    if (live != null &&
        live.width > 0 &&
        live.height > 0 &&
        live.left.isFinite &&
        live.top.isFinite) {
      return live;
    }
    final w = boardSize.width;
    final h = boardSize.height;
    return switch (pos) {
      TableSeatPosition.bottom => Rect.fromLTWH(10, h - 58, 152, 48),
      TableSeatPosition.top => Rect.fromLTWH(w * 0.25, 4, 148, 34),
      TableSeatPosition.left => Rect.fromLTWH(4, h * 0.34, 62, 108),
      TableSeatPosition.right => Rect.fromLTWH(w - 66, h * 0.34, 62, 108),
    };
  }
}

/// Non-blocking layer animating every active mascot/emoji reaction along a
/// curved seat-originated trajectory (`bottom -> up/in`, `top -> down/in`,
/// `left -> right/in`, `right -> left/in`) with elastic entrance and sparkles.
class SeatOriginatedReactionLayer extends StatelessWidget {
  const SeatOriginatedReactionLayer({
    super.key,
    required this.gameState,
    required this.localPlayerId,
    required this.reactionService,
    required this.seatAnchors,
    required this.metrics,
    required this.isRedTheme,
    required this.reducedMotion,
  });

  final GameState gameState;
  final String localPlayerId;
  final ReactionService reactionService;
  final SeatAnchorRegistry seatAnchors;
  final GameplayLandscapeMetrics metrics;
  final bool isRedTheme;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final boardSize =
                Size(constraints.maxWidth, constraints.maxHeight);
            return ListenableBuilder(
              listenable: reactionService,
              builder: (context, _) {
                final events = reactionService.activeBySender.values.toList();
                if (events.isEmpty) return const SizedBox.shrink();

                return Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    for (final event in events)
                      _AnimatedSeatReactionFlight(
                        key: ValueKey('seat_reaction_${event.eventKey}'),
                        event: event,
                        seatPosition: SeatLayoutResolver.positionForPlayer(
                          gameState: gameState,
                          localPlayerId: localPlayerId,
                          targetPlayerId: event.senderId,
                        ),
                        seatRect: seatAnchors.resolveSeatRectOrFallback(
                          SeatLayoutResolver.positionForPlayer(
                            gameState: gameState,
                            localPlayerId: localPlayerId,
                            targetPlayerId: event.senderId,
                          ),
                          boardSize,
                        ),
                        boardSize: boardSize,
                        metrics: metrics,
                        isRedTheme: isRedTheme,
                        reducedMotion: reducedMotion,
                        reactionService: reactionService,
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _AnimatedSeatReactionFlight extends StatefulWidget {
  const _AnimatedSeatReactionFlight({
    super.key,
    required this.event,
    required this.seatPosition,
    required this.seatRect,
    required this.boardSize,
    required this.metrics,
    required this.isRedTheme,
    required this.reducedMotion,
    required this.reactionService,
  });

  final ActiveReactionEvent event;
  final TableSeatPosition seatPosition;
  final Rect seatRect;
  final Size boardSize;
  final GameplayLandscapeMetrics metrics;
  final bool isRedTheme;
  final bool reducedMotion;
  final ReactionService reactionService;

  @override
  State<_AnimatedSeatReactionFlight> createState() =>
      _AnimatedSeatReactionFlightState();
}

class _AnimatedSeatReactionFlightState
    extends State<_AnimatedSeatReactionFlight> with TickerProviderStateMixin {
  late final AnimationController _enterCtrl;
  late final AnimationController _exitCtrl;
  Timer? _exitTimer;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: widget.reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 420),
    );
    _exitCtrl = AnimationController(
      vsync: this,
      duration: widget.reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 260),
    );

    if (widget.reducedMotion) {
      _enterCtrl.value = 1.0;
    } else {
      _enterCtrl.forward();
    }
    _scheduleExitFade();
  }

  void _scheduleExitFade() {
    _exitTimer?.cancel();
    final remaining = widget.event.expiresAt.difference(DateTime.now());
    final fadeLead = widget.reducedMotion
        ? Duration.zero
        : const Duration(milliseconds: 260);
    final delay = remaining - fadeLead;
    if (delay > Duration.zero) {
      _exitTimer = Timer(delay, () {
        if (mounted) {
          _exitCtrl.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    _enterCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  static Offset _quadBezier(Offset p0, Offset p1, Offset p2, double t) {
    final inv = 1.0 - t;
    return Offset(
      inv * inv * p0.dx + 2 * inv * t * p1.dx + t * t * p2.dx,
      inv * inv * p0.dy + 2 * inv * t * p1.dy + t * t * p2.dy,
    );
  }

  @override
  Widget build(BuildContext context) {
    final asset = widget.event.asset;
    final isVideoOverlay = asset.isVideo && !widget.reducedMotion;
    final visualW = isVideoOverlay
        ? widget.metrics.reactionCardWidth
        : widget.metrics.reactionWebpSize;
    final visualH = isVideoOverlay
        ? (visualW / asset.aspectRatio)
        : widget.metrics.reactionWebpSize;
    final overlayW = math.max(visualW + 16.0, 92.0);
    final overlayH = visualH + 34.0;

    final boardW = widget.boardSize.width;
    final boardH = widget.boardSize.height;
    final seat = widget.seatRect;
    final minTop = widget.metrics.topBarHeight + 2.0;
    final maxTop = math.max(minTop, boardH - overlayH - 6.0);
    final maxLeft = math.max(6.0, boardW - overlayW - 6.0);

    late final Offset p0;
    late final Offset p1;
    late final Offset p2;

    switch (widget.seatPosition) {
      case TableSeatPosition.bottom:
        p0 = Offset(seat.center.dx, seat.top - 4);
        p2 = Offset(
          (seat.left + overlayW * 0.5 + 8).clamp(overlayW / 2 + 6, maxLeft + overlayW / 2),
          (seat.top - overlayH * 0.5 - 8).clamp(minTop + overlayH / 2, maxTop + overlayH / 2),
        );
        p1 = Offset(p0.dx - 16, (p0.dy + p2.dy) / 2 - 14);
        break;
      case TableSeatPosition.top:
        p0 = Offset(seat.center.dx, seat.bottom + 4);
        p2 = Offset(
          (seat.center.dx + 20).clamp(overlayW / 2 + 6, maxLeft + overlayW / 2),
          (seat.bottom + overlayH * 0.5 + 6).clamp(minTop + overlayH / 2, maxTop + overlayH / 2),
        );
        p1 = Offset(p0.dx + 22, (p0.dy + p2.dy) / 2 + 10);
        break;
      case TableSeatPosition.left:
        p0 = Offset(seat.right + 4, seat.center.dy);
        p2 = Offset(
          (seat.right + overlayW * 0.5 + 8).clamp(overlayW / 2 + 6, maxLeft + overlayW / 2),
          (seat.center.dy - 14).clamp(minTop + overlayH / 2, maxTop + overlayH / 2),
        );
        p1 = Offset((p0.dx + p2.dx) / 2, p0.dy - 24);
        break;
      case TableSeatPosition.right:
        p0 = Offset(seat.left - 4, seat.center.dy);
        p2 = Offset(
          (seat.left - overlayW * 0.5 - 8).clamp(overlayW / 2 + 6, maxLeft + overlayW / 2),
          (seat.center.dy - 14).clamp(minTop + overlayH / 2, maxTop + overlayH / 2),
        );
        p1 = Offset((p0.dx + p2.dx) / 2, p0.dy - 24);
        break;
    }

    final label = localizedReactionLabel(context, widget.event.reactionId);
    final bg = widget.isRedTheme
        ? const Color(0xFF21101C).withAlpha(242)
        : Colors.white.withAlpha(246);
    final txt = widget.isRedTheme ? Colors.white : AppColors.grey900;

    return AnimatedBuilder(
      animation: Listenable.merge([_enterCtrl, _exitCtrl]),
      builder: (context, child) {
        final rawIn = _enterCtrl.value;
        final flightT = Curves.easeOutCubic.transform(rawIn);
        final scaleT = widget.reducedMotion
            ? 1.0
            : Curves.easeOutBack.transform(rawIn).clamp(0.05, 1.25);
        final fadeOut = 1.0 - Curves.easeIn.transform(_exitCtrl.value);
        final opacity = (Curves.easeOut.transform(rawIn) * fadeOut).clamp(0.0, 1.0);
        final center = _quadBezier(p0, p1, p2, flightT);

        final left = (center.dx - overlayW / 2).clamp(6.0, maxLeft);
        final top = (center.dy - overlayH / 2).clamp(minTop, maxTop);
        final tilt = widget.reducedMotion
            ? 0.0
            : (1.0 - rawIn) *
                (widget.seatPosition == TableSeatPosition.right ? 0.12 : -0.12) *
                math.cos(rawIn * math.pi * 2.0);

        return Positioned(
          left: left,
          top: top,
          child: Opacity(
            opacity: opacity,
            child: Transform.rotate(
              angle: tilt,
              child: Transform.scale(
                scale: scaleT * (1.0 - 0.08 * _exitCtrl.value),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    if (!widget.reducedMotion && rawIn < 0.98)
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _ReactionSparklePainter(progress: rawIn),
                        ),
                      ),
                    child!,
                  ],
                ),
              ),
            ),
          ),
        );
      },
      child: Semantics(
        liveRegion: true,
        label: '${widget.event.senderName}: $label',
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isVideoOverlay ? 6 : 8,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.gold, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(115),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MascotReactionVisual(
                asset: asset,
                size: visualW,
                reducedMotion: widget.reducedMotion,
                previewOnly: false,
                eventKey: widget.event.eventKey,
                onCompleted: isVideoOverlay
                    ? () => widget.reactionService.completeReaction(
                          senderId: widget.event.senderId,
                          eventKey: widget.event.eventKey,
                        )
                    : null,
              ),
              const SizedBox(height: 3),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: visualW + 10),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: txt,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReactionSparklePainter extends CustomPainter {
  const _ReactionSparklePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseR = size.shortestSide * 0.45;
    final alpha = ((1.0 - progress) * 220).round().clamp(0, 255);
    if (alpha <= 2) return;

    const count = 8;
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 + progress * 0.4;
      final dist = baseR + progress * 24.0;
      final pt = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      final r = (3.4 * (1.0 - progress * 0.65)).clamp(1.0, 3.4);
      final color = i.isEven ? AppColors.gold : const Color(0xFFFFF8DC);
      canvas.drawCircle(pt, r, Paint()..color = color.withAlpha(alpha));
    }
  }

  @override
  bool shouldRepaint(covariant _ReactionSparklePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Non-blocking layer displaying player-originated quick speech bubbles with
/// directional pointer tails facing each sender's seat (`bottom`, `top`,
/// `left`, `right`) and automatic Arabic RTL / French-English LTR text flow.
class SeatQuickSpeechBubbleLayer extends StatelessWidget {
  const SeatQuickSpeechBubbleLayer({
    super.key,
    required this.gameState,
    required this.localPlayerId,
    required this.quickMessageService,
    required this.reactionService,
    required this.seatAnchors,
    required this.metrics,
    required this.isRedTheme,
    required this.reducedMotion,
  });

  final GameState gameState;
  final String localPlayerId;
  final QuickMessageService quickMessageService;
  final ReactionService reactionService;
  final SeatAnchorRegistry seatAnchors;
  final GameplayLandscapeMetrics metrics;
  final bool isRedTheme;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final boardSize =
                Size(constraints.maxWidth, constraints.maxHeight);
            final seats = SeatLayoutResolver.resolve(
              gameState: gameState,
              localPlayerId: localPlayerId,
            );
            return ListenableBuilder(
              listenable:
                  Listenable.merge([quickMessageService, reactionService]),
              builder: (context, _) {
                final events =
                    quickMessageService.activeBySender.values.toList();
                if (events.isEmpty) return const SizedBox.shrink();

                return Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    for (final event in events)
                      _buildBubbleItem(event, seats, boardSize),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildBubbleItem(
    ActiveQuickMessageEvent event,
    Map<TableSeatPosition, ResolvedTableSeat> seats,
    Size boardSize,
  ) {
    TableSeatPosition seatPos = TableSeatPosition.top;
    bool isAlly = false;
    for (final entry in seats.entries) {
      if (entry.value.player.id == event.senderId) {
        seatPos = entry.key;
        isAlly = entry.value.isAlly;
        break;
      }
    }
    final seatRect = seatAnchors.resolveSeatRectOrFallback(seatPos, boardSize);
    final hasSiblingReaction =
        reactionService.activeBySender.containsKey(event.senderId);

    return _AnimatedQuickSpeechBubble(
      key: ValueKey('quick_bubble_${event.eventKey}'),
      event: event,
      seatPosition: seatPos,
      seatRect: seatRect,
      boardSize: boardSize,
      isAlly: isAlly,
      hasSiblingReaction: hasSiblingReaction,
      metrics: metrics,
      isRedTheme: isRedTheme,
      reducedMotion: reducedMotion,
    );
  }
}

class _AnimatedQuickSpeechBubble extends StatefulWidget {
  const _AnimatedQuickSpeechBubble({
    super.key,
    required this.event,
    required this.seatPosition,
    required this.seatRect,
    required this.boardSize,
    required this.isAlly,
    required this.hasSiblingReaction,
    required this.metrics,
    required this.isRedTheme,
    required this.reducedMotion,
  });

  final ActiveQuickMessageEvent event;
  final TableSeatPosition seatPosition;
  final Rect seatRect;
  final Size boardSize;
  final bool isAlly;
  final bool hasSiblingReaction;
  final GameplayLandscapeMetrics metrics;
  final bool isRedTheme;
  final bool reducedMotion;

  @override
  State<_AnimatedQuickSpeechBubble> createState() =>
      _AnimatedQuickSpeechBubbleState();
}

class _AnimatedQuickSpeechBubbleState extends State<_AnimatedQuickSpeechBubble>
    with TickerProviderStateMixin {
  late final AnimationController _inCtrl;
  late final AnimationController _outCtrl;
  Timer? _outTimer;

  @override
  void initState() {
    super.initState();
    _inCtrl = AnimationController(
      vsync: this,
      duration: widget.reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 260),
    );
    _outCtrl = AnimationController(
      vsync: this,
      duration: widget.reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
    );
    if (widget.reducedMotion) {
      _inCtrl.value = 1.0;
    } else {
      _inCtrl.forward();
    }
    final remaining = widget.event.expiresAt.difference(DateTime.now());
    final delay = remaining - const Duration(milliseconds: 240);
    if (delay > Duration.zero) {
      _outTimer = Timer(delay, () {
        if (mounted) _outCtrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _outTimer?.cancel();
    _inCtrl.dispose();
    _outCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxW = widget.metrics.quickBubbleMaxWidth;
    const estH = 48.0;
    final seat = widget.seatRect;
    final boardW = widget.boardSize.width;
    final boardH = widget.boardSize.height;
    final minTop = widget.metrics.topBarHeight + 2.0;
    final maxTop = math.max(minTop, boardH - estH - 8.0);
    final maxLeft = math.max(6.0, boardW - maxW - 6.0);

    final siblingShiftX = widget.hasSiblingReaction ? 22.0 : 0.0;
    final siblingShiftY = widget.hasSiblingReaction ? 38.0 : 0.0;

    late double left;
    late double top;
    switch (widget.seatPosition) {
      case TableSeatPosition.bottom:
        left = (seat.left + 6 + siblingShiftX).clamp(6.0, maxLeft);
        top = (seat.top - estH - 6 - siblingShiftY * 0.4).clamp(minTop, maxTop);
        break;
      case TableSeatPosition.top:
        left = (seat.left + siblingShiftX).clamp(6.0, maxLeft);
        top = (seat.bottom + 4).clamp(minTop, maxTop);
        break;
      case TableSeatPosition.left:
        left = (seat.right + 6).clamp(6.0, maxLeft);
        top = (seat.top + 4 + siblingShiftY).clamp(minTop, maxTop);
        break;
      case TableSeatPosition.right:
        left = (seat.left - maxW - 6).clamp(6.0, maxLeft);
        top = (seat.top + 4 + siblingShiftY).clamp(minTop, maxTop);
        break;
    }

    final fill = widget.isRedTheme
        ? const Color(0xFF281020).withAlpha(245)
        : Colors.white.withAlpha(248);
    final borderColor = widget.isAlly
        ? AppColors.gold
        : (widget.isRedTheme
            ? const Color(0xFFFF6B81)
            : AppColors.primaryRed);
    final textColor = widget.isRedTheme ? Colors.white : const Color(0xFF1A0F15);
    final senderColor = widget.isAlly
        ? (widget.isRedTheme ? AppColors.gold : const Color(0xFF8B5A00))
        : (widget.isRedTheme
            ? const Color(0xFFFFB4C2)
            : AppColors.primaryRed);

    return AnimatedBuilder(
      animation: Listenable.merge([_inCtrl, _outCtrl]),
      builder: (context, child) {
        final scale = widget.reducedMotion
            ? 1.0
            : Curves.easeOutBack.transform(_inCtrl.value).clamp(0.05, 1.15);
        final opacity = (Curves.easeOut.transform(_inCtrl.value) *
                (1.0 - Curves.easeIn.transform(_outCtrl.value)))
            .clamp(0.0, 1.0);
        return Positioned(
          left: left,
          top: top,
          child: Opacity(
            opacity: opacity,
            child: Transform.scale(
              scale: scale,
              alignment: switch (widget.seatPosition) {
                TableSeatPosition.bottom => Alignment.bottomLeft,
                TableSeatPosition.top => Alignment.topCenter,
                TableSeatPosition.left => Alignment.centerLeft,
                TableSeatPosition.right => Alignment.centerRight,
              },
              child: child,
            ),
          ),
        );
      },
      child: Semantics(
        liveRegion: true,
        label: '${widget.event.senderName}: ${widget.event.displayText}',
        child: CustomPaint(
          painter: _DirectionalSpeechBubblePainter(
            seatPosition: widget.seatPosition,
            fillColor: fill,
            borderColor: borderColor,
          ),
          child: Container(
            constraints: BoxConstraints(maxWidth: maxW, minWidth: 68),
            padding: EdgeInsets.fromLTRB(
              widget.seatPosition == TableSeatPosition.left ? 16 : 10,
              widget.seatPosition == TableSeatPosition.top ? 12 : 6,
              widget.seatPosition == TableSeatPosition.right ? 16 : 10,
              widget.seatPosition == TableSeatPosition.bottom ? 12 : 6,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: widget.event.isRtl
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  widget.event.senderName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.0,
                    fontWeight: FontWeight.w800,
                    color: senderColor,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 2),
                Directionality(
                  textDirection:
                      widget.event.isRtl ? TextDirection.rtl : TextDirection.ltr,
                  child: Text(
                    widget.event.displayText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: widget.metrics.isUltraCompact ? 11.0 : 12.5,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectionalSpeechBubblePainter extends CustomPainter {
  const _DirectionalSpeechBubblePainter({
    required this.seatPosition,
    required this.fillColor,
    required this.borderColor,
  });

  final TableSeatPosition seatPosition;
  final Color fillColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    const tail = 7.0;
    const radius = 12.0;

    final bodyRect = switch (seatPosition) {
      TableSeatPosition.bottom =>
        Rect.fromLTWH(0, 0, size.width, math.max(10.0, size.height - tail)),
      TableSeatPosition.top =>
        Rect.fromLTWH(0, tail, size.width, math.max(10.0, size.height - tail)),
      TableSeatPosition.left =>
        Rect.fromLTWH(tail, 0, math.max(10.0, size.width - tail), size.height),
      TableSeatPosition.right =>
        Rect.fromLTWH(0, 0, math.max(10.0, size.width - tail), size.height),
    };

    final bodyPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(bodyRect, const Radius.circular(radius)),
      );

    final tailPath = Path();
    switch (seatPosition) {
      case TableSeatPosition.bottom:
        final tx = (bodyRect.left + 22.0).clamp(16.0, bodyRect.right - 16.0);
        tailPath
          ..moveTo(tx - 6, bodyRect.bottom - 1)
          ..lineTo(tx, size.height)
          ..lineTo(tx + 6, bodyRect.bottom - 1)
          ..close();
        break;
      case TableSeatPosition.top:
        final tx = bodyRect.center.dx;
        tailPath
          ..moveTo(tx - 6, bodyRect.top + 1)
          ..lineTo(tx, 0)
          ..lineTo(tx + 6, bodyRect.top + 1)
          ..close();
        break;
      case TableSeatPosition.left:
        final ty = bodyRect.center.dy;
        tailPath
          ..moveTo(bodyRect.left + 1, ty - 6)
          ..lineTo(0, ty)
          ..lineTo(bodyRect.left + 1, ty + 6)
          ..close();
        break;
      case TableSeatPosition.right:
        final ty = bodyRect.center.dy;
        tailPath
          ..moveTo(bodyRect.right - 1, ty - 6)
          ..lineTo(size.width, ty)
          ..lineTo(bodyRect.right - 1, ty + 6)
          ..close();
        break;
    }

    final combined = Path.combine(PathOperation.union, bodyPath, tailPath);

    canvas.drawShadow(combined, Colors.black.withAlpha(110), 6.0, false);
    canvas.drawPath(combined, Paint()..color = fillColor);
    canvas.drawPath(
      combined,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = borderColor,
    );
  }

  @override
  bool shouldRepaint(covariant _DirectionalSpeechBubblePainter oldDelegate) =>
      oldDelegate.seatPosition != seatPosition ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor;
}

/// Compact bottom-right 3-option communication launcher (`Reactions`,
/// `Quick Phrases`, `Match Chat`) with live unread indicator badge.
class GameplayCommsLauncher extends StatelessWidget {
  const GameplayCommsLauncher({
    super.key,
    required this.activeTab,
    required this.isRedTheme,
    required this.metrics,
    required this.reactionsEnabled,
    required this.unreadChatCount,
    required this.onToggleReactions,
    required this.onToggleQuickPhrases,
    required this.onOpenMatchChat,
  });

  final CommsPopoverTab activeTab;
  final bool isRedTheme;
  final GameplayLandscapeMetrics metrics;
  final bool reactionsEnabled;
  final int unreadChatCount;
  final VoidCallback onToggleReactions;
  final VoidCallback onToggleQuickPhrases;
  final VoidCallback onOpenMatchChat;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bg = isRedTheme
        ? Colors.black.withAlpha(115)
        : Colors.white.withAlpha(238);
    final border = isRedTheme
        ? AppColors.goldOpacity(0.42)
        : AppColors.primaryRed.withAlpha(65);
    final iconSize = metrics.isUltraCompact ? 17.0 : 19.0;
    final btnSize = metrics.isUltraCompact ? 30.0 : 34.0;

    return Container(
      key: const ValueKey('gameplay_comms_launcher'),
      padding: EdgeInsets.symmetric(
        horizontal: metrics.isUltraCompact ? 4 : 6,
        vertical: metrics.isUltraCompact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isRedTheme ? 85 : 24),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LauncherIconButton(
            key: const ValueKey('comms_btn_reactions'),
            icon: Icons.emoji_emotions_rounded,
            tooltip: l10n.termEmojiReactions,
            active: activeTab == CommsPopoverTab.reactions,
            enabled: reactionsEnabled,
            isRedTheme: isRedTheme,
            size: btnSize,
            iconSize: iconSize,
            onTap: reactionsEnabled ? onToggleReactions : null,
          ),
          SizedBox(width: metrics.isUltraCompact ? 2 : 4),
          _LauncherIconButton(
            key: const ValueKey('comms_btn_quick_phrases'),
            icon: Icons.quickreply_rounded,
            tooltip: l10n.termChat,
            active: activeTab == CommsPopoverTab.quickPhrases,
            enabled: true,
            isRedTheme: isRedTheme,
            size: btnSize,
            iconSize: iconSize,
            onTap: onToggleQuickPhrases,
          ),
          SizedBox(width: metrics.isUltraCompact ? 2 : 4),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _LauncherIconButton(
                key: const ValueKey('comms_btn_match_chat'),
                icon: Icons.chat_bubble_rounded,
                tooltip: l10n.chatTitle,
                active: false,
                enabled: true,
                isRedTheme: isRedTheme,
                size: btnSize,
                iconSize: iconSize,
                onTap: onOpenMatchChat,
              ),
              if (unreadChatCount > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    key: const ValueKey('comms_chat_unread_badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4.5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryRed,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                    child: Text(
                      unreadChatCount > 9 ? '9+' : '$unreadChatCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LauncherIconButton extends StatelessWidget {
  const _LauncherIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.enabled,
    required this.isRedTheme,
    required this.size,
    required this.iconSize,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final bool enabled;
  final bool isRedTheme;
  final double size;
  final double iconSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final activeBg = isRedTheme ? AppColors.gold : AppColors.primaryRed;
    final activeFg = isRedTheme ? const Color(0xFF280814) : Colors.white;
    final idleFg = isRedTheme ? AppColors.gold : AppColors.primaryRed;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(size / 2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? activeBg
                : (isRedTheme
                    ? Colors.white.withAlpha(14)
                    : AppColors.primaryRed.withAlpha(16)),
          ),
          child: Opacity(
            opacity: enabled ? 1.0 : 0.35,
            child: Icon(
              icon,
              size: iconSize,
              color: active ? activeFg : idleFg,
            ),
          ),
        ),
      ),
    );
  }
}

/// Non-blocking floating landscape popover above bottom-right for selecting
/// mascot reactions (King's 3 videos / Queen's 6 WebPs) or localized + Tunisian
/// Derja quick phrases without leaving or obscuring the game board.
class GameplayCommsPopover extends StatelessWidget {
  const GameplayCommsPopover({
    super.key,
    required this.activeTab,
    required this.character,
    required this.isRedTheme,
    required this.reducedMotion,
    required this.metrics,
    required this.activeLocaleCode,
    required this.reactionCooldownMs,
    required this.quickMessageCooldownMs,
    required this.onSelectReaction,
    required this.onSelectQuickPhrase,
    required this.onDismiss,
  });

  final CommsPopoverTab activeTab;
  final MascotCharacter character;
  final bool isRedTheme;
  final bool reducedMotion;
  final GameplayLandscapeMetrics metrics;
  final String activeLocaleCode;
  final int reactionCooldownMs;
  final int quickMessageCooldownMs;
  final ValueChanged<ReactionId> onSelectReaction;
  final void Function(QuickPhraseId phraseId, String languageCode)
      onSelectQuickPhrase;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    if (activeTab == CommsPopoverTab.none) return const SizedBox.shrink();

    final l10n = context.l10n;
    final bg = isRedTheme
        ? const Color(0xFF1F0C18).withAlpha(246)
        : Colors.white.withAlpha(250);
    final txt = isRedTheme ? Colors.white : AppColors.grey900;
    final sub = isRedTheme ? Colors.white70 : AppColors.grey700;
    final accent = isRedTheme ? AppColors.gold : AppColors.primaryRed;
    final maxW = (metrics.usableWidth * 0.62).clamp(240.0, 420.0);

    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              key: const ValueKey('comms_popover_dismiss_barrier'),
              behavior: HitTestBehavior.translucent,
              onTap: onDismiss,
              child: const SizedBox.expand(),
            ),
          ),
          PositionedDirectional(
            end: 8,
            bottom: metrics.bottomBarHeight + 6,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxW),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  key: const ValueKey('gameplay_comms_popover'),
                  padding: EdgeInsets.all(metrics.isUltraCompact ? 8 : 10),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: accent.withAlpha(135),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(140),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: activeTab == CommsPopoverTab.reactions
                      ? _buildReactionsContent(context, l10n, txt, sub, accent)
                      : _buildQuickPhrasesContent(
                          context, l10n, txt, sub, accent),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReactionsContent(
    BuildContext context,
    dynamic l10n,
    Color txt,
    Color sub,
    Color accent,
  ) {
    final disabled = reactionCooldownMs > 0;
    final defs = ReactionCatalog.definitionsFor(character);
    final isKing = character == MascotCharacter.king;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.emoji_emotions_rounded, color: accent, size: 16),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                l10n.reactionPickerTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: txt,
                ),
              ),
            ),
            if (disabled) ...[
              const SizedBox(width: 8),
              Text(
                l10n.reactionCooldownHint(
                  ((reactionCooldownMs / 1000).ceil()).clamp(1, 9),
                ),
                style: TextStyle(fontSize: 10.5, color: accent),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final def in defs)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    key: ValueKey('popover_reaction_${def.id.name}'),
                    onTap: disabled ? null : () => onSelectReaction(def.id),
                    borderRadius: BorderRadius.circular(12),
                    child: Opacity(
                      opacity: disabled ? 0.45 : 1.0,
                      child: Container(
                        width: isKing ? 88 : 70,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isRedTheme
                              ? Colors.white.withAlpha(14)
                              : AppColors.grey50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accent.withAlpha(75),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MascotReactionVisual(
                              asset: def.assetFor(character),
                              size: isKing ? 74 : 44,
                              reducedMotion: reducedMotion,
                              previewOnly: true,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              localizedReactionLabel(context, def.id),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: sub,
                              ),
                            ),
                          ],
                        ),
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

  Widget _buildQuickPhrasesContent(
    BuildContext context,
    dynamic l10n,
    Color txt,
    Color sub,
    Color accent,
  ) {
    final disabled = quickMessageCooldownMs > 0;
    final normLocale = QuickPhraseCatalog.normalizeLanguage(activeLocaleCode);
    final showDerjaRow = normLocale != 'aeb';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.quickreply_rounded, color: accent, size: 15),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                l10n.termChat,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: txt,
                ),
              ),
            ),
            if (disabled) ...[
              const SizedBox(width: 8),
              Text(
                l10n.reactionCooldownHint(
                  ((quickMessageCooldownMs / 1000).ceil()).clamp(1, 9),
                ),
                style: TextStyle(fontSize: 10.5, color: accent),
              ),
            ],
          ],
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final id in QuickPhraseCatalog.all)
              _buildPhraseChip(
                id: id,
                langCode: normLocale,
                disabled: disabled,
                txt: txt,
                accent: accent,
                keyPrefix: 'quick_phrase',
              ),
          ],
        ),
        if (showDerjaRow) ...[
          const SizedBox(height: 7),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final id in QuickPhraseCatalog.all)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _buildPhraseChip(
                      id: id,
                      langCode: 'aeb',
                      disabled: disabled,
                      txt: accent,
                      accent: accent,
                      keyPrefix: 'quick_phrase_aeb',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPhraseChip({
    required QuickPhraseId id,
    required String langCode,
    required bool disabled,
    required Color txt,
    required Color accent,
    required String keyPrefix,
  }) {
    final label = QuickPhraseCatalog.textFor(id, langCode);
    final isRtl = QuickPhraseCatalog.isRtlText(label);

    return InkWell(
      key: ValueKey('${keyPrefix}_${id.name}'),
      onTap: disabled ? null : () => onSelectQuickPhrase(id, langCode),
      borderRadius: BorderRadius.circular(14),
      child: Opacity(
        opacity: disabled ? 0.45 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isRedTheme
                ? Colors.white.withAlpha(15)
                : AppColors.primaryRed.withAlpha(14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withAlpha(90)),
          ),
          child: Directionality(
            textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: txt,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
