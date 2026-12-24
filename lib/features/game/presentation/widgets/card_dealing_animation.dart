// lib/features/game/presentation/widgets/card_dealing_animation.dart

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/audio_service.dart';
import '../../domain/entities/card.dart' as game_card;

/// Board-aligned shuffle and card-dealing overlay.
///
/// Renders translucently over the real felt table so the board, HUD, and deck
/// origin remain visible throughout dealing:
///   - Center-left deck stack performs a brief shuffle riffle, then distributes
///     cards cleanly to the table, player hand, and AI badge slot.
///   - Uses `LayoutBuilder` coordinates for all phone/tablet viewports.
///   - Synchronizes single card-deal SFX directly to `AnimationController`
///     progress without uncancelled `Future.delayed` timers.
class CardDealingAnimation extends StatefulWidget {
  final List<game_card.Card> playerCards;
  final List<game_card.Card> aiCards;
  final List<game_card.Card> leftOpponentCards;
  final List<game_card.Card> rightOpponentCards;
  final List<game_card.Card> tableCards;
  final VoidCallback onComplete;
  final bool isRedTheme;
  final bool isRedeal;
  final AudioService? audioService;

  const CardDealingAnimation({
    super.key,
    required this.playerCards,
    required this.aiCards,
    this.leftOpponentCards = const [],
    this.rightOpponentCards = const [],
    required this.tableCards,
    required this.onComplete,
    required this.isRedTheme,
    this.isRedeal = false,
    this.audioService,
  });

  @override
  State<CardDealingAnimation> createState() => _CardDealingAnimationState();
}

class _CardDealingAnimationState extends State<CardDealingAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dealController;
  late final List<_DealingCard> _cards;
  late final List<double> _rotationSeeds;
  late final AudioService _audio;

  final Set<int> _playedGroups = <int>{};
  int? _dealSfxEpoch;
  Timer? _completionTimer;
  bool _completedNotified = false;

  @override
  void initState() {
    super.initState();
    _audio = widget.audioService ?? AudioService();
    _dealSfxEpoch = _audio.currentSfxEpoch;

    _cards = _buildDealSequence();
    final rng = math.Random(42);
    _rotationSeeds = List<double>.generate(
      _cards.length,
      (_) => (rng.nextDouble() - 0.5) * 0.28,
      growable: false,
    );

    final durationMs = widget.isRedeal ? 1350 : 1950;
    _dealController = AnimationController(
      duration: Duration(milliseconds: durationMs),
      vsync: this,
    );

    if (_cards.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_completedNotified) {
          _completedNotified = true;
          widget.onComplete();
        }
      });
      return;
    }

    _dealController.addListener(_onAnimationTick);
    _dealController.addStatusListener(_onAnimationStatusChanged);
    _dealController.forward();
  }

  List<_DealingCard> _buildDealSequence() {
    final result = <_DealingCard>[];
    var order = 0;

    for (var i = 0; i < widget.tableCards.length; i++) {
      result.add(_DealingCard(
        card: widget.tableCards[i],
        destination: _Dest.table,
        index: i,
        totalInGroup: widget.tableCards.length,
        order: order++,
      ));
    }
    for (var i = 0; i < widget.playerCards.length; i++) {
      result.add(_DealingCard(
        card: widget.playerCards[i],
        destination: _Dest.player,
        index: i,
        totalInGroup: widget.playerCards.length,
        order: order++,
      ));
    }
    for (var i = 0; i < widget.aiCards.length; i++) {
      result.add(_DealingCard(
        card: widget.aiCards[i],
        destination: _Dest.ai,
        index: i,
        totalInGroup: widget.aiCards.length,
        order: order++,
      ));
    }
    for (var i = 0; i < widget.leftOpponentCards.length; i++) {
      result.add(_DealingCard(
        card: widget.leftOpponentCards[i],
        destination: _Dest.leftOpponent,
        index: i,
        totalInGroup: widget.leftOpponentCards.length,
        order: order++,
      ));
    }
    for (var i = 0; i < widget.rightOpponentCards.length; i++) {
      result.add(_DealingCard(
        card: widget.rightOpponentCards[i],
        destination: _Dest.rightOpponent,
        index: i,
        totalInGroup: widget.rightOpponentCards.length,
        order: order++,
      ));
    }

    // Reserve 0.00..0.14 for quick shuffle riffle, distribute 0.14..0.72,
    // leaving 0.28 flight window per card so every card settles cleanly by 1.0.
    final count = result.length.clamp(1, 30);
    return [
      for (var i = 0; i < result.length; i++)
        result[i].withDelay(0.14 + (i / count) * 0.56),
    ];
  }

  void _onAnimationTick() {
    if (!mounted) return;
    final v = _dealController.value;
    for (var i = 0; i < _cards.length; i++) {
      final c = _cards[i];
      if (v >= c.delay && !_playedGroups.contains(c.soundBucket)) {
        _playedGroups.add(c.soundBucket);
        unawaited(_audio.playCardDeal(sfxEpoch: _dealSfxEpoch));
      }
    }
  }

  void _onAnimationStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted && !_completedNotified) {
      _completionTimer?.cancel();
      _completionTimer = Timer(const Duration(milliseconds: 180), () {
        if (mounted && !_completedNotified) {
          _completedNotified = true;
          widget.onComplete();
        }
      });
    }
  }

  @override
  void dispose() {
    _completionTimer?.cancel();
    _completionTimer = null;
    _dealController.removeListener(_onAnimationTick);
    _dealController.removeStatusListener(_onAnimationStatusChanged);
    _dealController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final isCompact = h < 420;
        final cardW = (w * 0.082).clamp(48.0, 68.0);
        final cardH = cardW * 1.42;
        final deckOrigin = Offset(
          (w * 0.12).clamp(18.0, 140.0),
          (h * 0.43) - (cardH / 2),
        );

        return IgnorePointer(
          child: Container(
            color: Colors.black.withAlpha(widget.isRedTheme ? 28 : 14),
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _dealController,
                builder: (context, _) {
                  return Stack(
                    children: [
                      _buildDeck(deckOrigin, cardW, cardH),
                      if (!widget.isRedeal) _buildStatusBadge(w, h, isCompact),
                      for (var i = 0; i < _cards.length; i++)
                        _buildFlyingCard(
                          _cards[i],
                          i,
                          deckOrigin,
                          w,
                          h,
                          cardW,
                          cardH,
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeck(Offset origin, double cardW, double cardH) {
    var remaining = 0;
    final progress = _dealController.value;
    for (final c in _cards) {
      final raw = ((progress - c.delay) / 0.28).clamp(0.0, 1.0);
      if (raw < 0.08) remaining++;
    }
    remaining = remaining.clamp(0, 6);
    if (remaining == 0) return const SizedBox.shrink();

    // Quick riffle wobble during the first 14% of progress
    final rifflePhase =
        progress < 0.14 ? math.sin((progress / 0.14) * math.pi * 4) : 0.0;

    return Positioned(
      left: origin.dx,
      top: origin.dy,
      child: Stack(
        clipBehavior: Clip.none,
        children: List.generate(remaining, (i) {
          final dx =
              i * 1.4 + (i.isEven ? rifflePhase * 5.0 : -rifflePhase * 5.0);
          final dy = -i * 1.4;
          return Transform.translate(
            offset: Offset(dx, dy),
            child: _cardBack(cardW, cardH),
          );
        }),
      ),
    );
  }

  Widget _buildStatusBadge(double w, double h, bool isCompact) {
    final fade = (1.0 - _dealController.value * 1.8).clamp(0.0, 1.0);
    if (fade <= 0.02) return const SizedBox.shrink();

    return Positioned(
      top: h * 0.14,
      left: 0,
      right: 0,
      child: Center(
        child: Opacity(
          opacity: fade,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 14 : 18,
              vertical: isCompact ? 5 : 7,
            ),
            decoration: BoxDecoration(
              color: widget.isRedTheme
                  ? Colors.black.withAlpha(140)
                  : Colors.white.withAlpha(225),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: widget.isRedTheme
                    ? AppColors.goldOpacity(0.55)
                    : AppColors.primaryRedOpacity(0.45),
              ),
            ),
            child: Text(
              _dealController.value < 0.14
                  ? 'Mélange des cartes...'
                  : 'Distribution...',
              style: TextStyle(
                fontSize: isCompact ? 12 : 13.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color:
                    widget.isRedTheme ? AppColors.gold : AppColors.primaryRed,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFlyingCard(
    _DealingCard card,
    int idx,
    Offset deckOrigin,
    double w,
    double h,
    double cardW,
    double cardH,
  ) {
    final raw = ((_dealController.value - card.delay) / 0.28).clamp(0.0, 1.0);
    if (raw <= 0) return const SizedBox.shrink();

    final t = Curves.easeOutCubic.transform(raw);
    final dest = _destination(card, w, h, cardW, cardH);

    // Subtle upward arc during flight
    final arcY = -math.sin(t * math.pi) * (h * 0.055);
    final pos = Offset.lerp(deckOrigin, dest, t)! + Offset(0, arcY);

    final angle = _rotationSeeds[idx] * (1.0 - t);
    final isOpponentSeat = card.destination == _Dest.ai ||
        card.destination == _Dest.leftOpponent ||
        card.destination == _Dest.rightOpponent;
    final targetScale = isOpponentSeat ? 0.54 : 1.0;
    final scale = 0.78 + t * (targetScale - 0.78);

    final revealsFace = !isOpponentSeat;
    final flipAngle =
        revealsFace ? (raw < 0.5 ? raw * math.pi : (1.0 - raw) * math.pi) : 0.0;
    final flipScaleX = math.cos(flipAngle).abs().clamp(0.08, 1.0);
    final showFace = revealsFace && raw >= 0.5;

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: Transform.rotate(
        angle: angle,
        child: Transform.scale(
          scaleX: scale * flipScaleX,
          scaleY: scale,
          child: showFace
              ? _cardFace(card.card, cardW, cardH)
              : _cardBack(cardW, cardH),
        ),
      ),
    );
  }

  Offset _destination(
    _DealingCard c,
    double w,
    double h,
    double cardW,
    double cardH,
  ) {
    switch (c.destination) {
      case _Dest.table:
        final step = cardW + (w * 0.012).clamp(6.0, 12.0);
        final groupWidth = (c.totalInGroup - 1) * step + cardW;
        final startX = (w - (w * 0.08) - groupWidth) / 2;
        return Offset(
          startX + c.index * step,
          (h * 0.43) - (cardH / 2),
        );
      case _Dest.player:
        final step = cardW + (w * 0.016).clamp(8.0, 16.0);
        final groupWidth = (c.totalInGroup - 1) * step + cardW;
        final startX = (w - groupWidth) / 2;
        return Offset(
          startX + c.index * step,
          (h * 0.75) - (cardH / 2),
        );
      case _Dest.ai:
        const step = 12.0;
        final targetX = (w * 0.28) + c.index * step;
        return Offset(targetX, (h * 0.04));
      case _Dest.leftOpponent:
        return Offset(w * 0.02, (h * 0.42) + (c.index - 1) * 8.0);
      case _Dest.rightOpponent:
        return Offset(w * 0.90, (h * 0.42) + (c.index - 1) * 8.0);
    }
  }

  Widget _cardFace(game_card.Card card, double w, double h) {
    final color = (card.suit == 'hearts' || card.suit == 'diamonds')
        ? AppColors.primaryRed
        : const Color(0xFF1A1A2E);

    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.grey300, width: 1.4),
        boxShadow: const [
          BoxShadow(
            color: Color(0x36000000),
            blurRadius: 6,
            offset: Offset(1.5, 2.5),
          ),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _rankDisplay(card.rank),
              style: TextStyle(
                fontSize: (w * 0.30).clamp(14.0, 20.0),
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              card.getSuitSymbol(),
              style: TextStyle(
                fontSize: (w * 0.32).clamp(15.0, 22.0),
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardBack(double w, double h) {
    final backColors = widget.isRedTheme
        ? const [Color(0xFF8B1538), Color(0xFF5D0F28)]
        : const [Color(0xFF9C1B3B), Color(0xFF6B1028)];
    const badgeBorder = AppColors.gold;

    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: backColors,
        ),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: badgeBorder, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x36000000),
            blurRadius: 6,
            offset: Offset(1.5, 2.5),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: (w * 0.38).clamp(18.0, 26.0),
          height: (w * 0.38).clamp(18.0, 26.0),
          decoration: const BoxDecoration(
            color: AppColors.gold,
            shape: BoxShape.circle,
          ),
          child: const Center(
            child: Icon(Icons.star_rounded, color: AppColors.darkRed, size: 13),
          ),
        ),
      ),
    );
  }

  static String _rankDisplay(int rank) {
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
}

enum _Dest { table, player, ai, leftOpponent, rightOpponent }

class _DealingCard {
  final game_card.Card card;
  final _Dest destination;
  final int index;
  final int totalInGroup;
  final int order;
  final double delay;

  const _DealingCard({
    required this.card,
    required this.destination,
    required this.index,
    required this.totalInGroup,
    required this.order,
    this.delay = 0.0,
  });

  int get soundBucket => (destination.index * 16) + (index ~/ 2);

  _DealingCard withDelay(double d) => _DealingCard(
        card: card,
        destination: destination,
        index: index,
        totalInGroup: totalInGroup,
        order: order,
        delay: d,
      );
}
