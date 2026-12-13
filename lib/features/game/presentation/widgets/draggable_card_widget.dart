// lib/features/game/presentation/widgets/draggable_card_widget.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/card.dart' as game_card;
import 'playing_card_widget.dart';

/// Hand card supporting both tap-to-play and continuous multi-card drag capture.
class DraggableCardWidget extends StatefulWidget {
  final game_card.Card card;
  final bool isEnabled;
  final double width;
  final double height;
  final VoidCallback? onTap;
  final void Function(game_card.Card card)? onDragStartCard;
  final void Function(game_card.Card card, Offset globalPosition)?
      onDragUpdateCard;
  final VoidCallback? onDragEndOrCanceled;
  final ValueListenable<Color?>? feedbackGlowColor;

  const DraggableCardWidget({
    super.key,
    required this.card,
    required this.isEnabled,
    required this.width,
    required this.height,
    this.onTap,
    this.onDragStartCard,
    this.onDragUpdateCard,
    this.onDragEndOrCanceled,
    this.feedbackGlowColor,
  });

  @override
  State<DraggableCardWidget> createState() => _DraggableCardWidgetState();
}

class _DraggableCardWidgetState extends State<DraggableCardWidget>
    with SingleTickerProviderStateMixin {
  bool _isDragging = false;
  late final AnimationController _hoverController;
  late final Animation<double> _hoverAnimation;

  @override
  void initState() {
    super.initState();
    _hoverController = AnimationController(
      duration: const Duration(milliseconds: 140),
      vsync: this,
    );
    _hoverAnimation = Tween<double>(begin: 0, end: -12).animate(
      CurvedAnimation(parent: _hoverController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _hoverController.dispose();
    super.dispose();
  }

  void _endDrag() {
    if (!mounted) {
      widget.onDragEndOrCanceled?.call();
      return;
    }
    setState(() => _isDragging = false);
    _hoverController.reverse();
    widget.onDragEndOrCanceled?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isEnabled) {
      return Opacity(
        opacity: 0.62,
        child: PlayingCardWidget(
          card: widget.card,
          isSelectable: false,
          isSelected: false,
          width: widget.width,
          height: widget.height,
        ),
      );
    }

    return MouseRegion(
      onEnter: (_) => _hoverController.forward(),
      onExit: (_) {
        if (!_isDragging) _hoverController.reverse();
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: Draggable<game_card.Card>(
          data: widget.card,
          maxSimultaneousDrags: 1,
          onDragStarted: () {
            setState(() => _isDragging = true);
            _hoverController.forward();
            widget.onDragStartCard?.call(widget.card);
          },
          onDragUpdate: (details) {
            widget.onDragUpdateCard?.call(widget.card, details.globalPosition);
          },
          onDragEnd: (_) => _endDrag(),
          onDraggableCanceled: (_, __) => _endDrag(),
          feedback: Material(
            color: Colors.transparent,
            child: _buildFeedbackCard(),
          ),
          childWhenDragging: Opacity(
            opacity: 0.25,
            child: PlayingCardWidget(
              card: widget.card,
              isSelectable: false,
              isSelected: false,
              width: widget.width,
              height: widget.height,
            ),
          ),
          child: AnimatedBuilder(
            animation: _hoverAnimation,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(0, _hoverAnimation.value),
                child: child,
              );
            },
            child: PlayingCardWidget(
              card: widget.card,
              isSelectable: true,
              isSelected: _isDragging,
              width: widget.width,
              height: widget.height,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackCard() {
    if (widget.feedbackGlowColor == null) {
      return _feedbackShell(AppColors.gold);
    }
    return ValueListenableBuilder<Color?>(
      valueListenable: widget.feedbackGlowColor!,
      builder: (context, glowColor, _) =>
          _feedbackShell(glowColor ?? AppColors.gold),
    );
  }

  Widget _feedbackShell(Color glowColor) {
    return Transform.scale(
      scale: 1.12,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: glowColor.withAlpha(140),
              blurRadius: 18,
              spreadRadius: 3,
            ),
          ],
        ),
        child: PlayingCardWidget(
          card: widget.card,
          isSelectable: true,
          isSelected: true,
          width: widget.width,
          height: widget.height,
        ),
      ),
    );
  }
}
