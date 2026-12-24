import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/services/audio_service.dart';
import '../../data/reaction_service.dart';
import '../../domain/reaction_models.dart';
import 'reaction_video_player.dart';

String localizedReactionLabel(BuildContext context, ReactionId id) {
  final l = context.l10n;
  return switch (id) {
    ReactionId.laughing => l.reactionLaughing,
    ReactionId.crying => l.reactionCrying,
    ReactionId.angry => l.reactionAngry,
    ReactionId.celebration => l.reactionCelebration,
    ReactionId.surprise => l.reactionSurprise,
    ReactionId.thinking => l.reactionThinking,
    ReactionId.respect => l.reactionRespect,
    ReactionId.applause => l.reactionApplause,
    ReactionId.disappointed => l.reactionDisappointed,
  };
}

/// Renders either the King `.mp4` reaction video (or preview frame in picker),
/// Queen's animated 3D WebP mascot, or a clean static badge when
/// `reducedMotion` is enabled.
class MascotReactionVisual extends StatelessWidget {
  const MascotReactionVisual({
    super.key,
    required this.asset,
    this.size = 64,
    this.reducedMotion = false,
    this.previewOnly = false,
    this.eventKey = '',
    this.onCompleted,
  });

  final ReactionAsset asset;
  final double size;
  final bool reducedMotion;
  final bool previewOnly;
  final String eventKey;
  final VoidCallback? onCompleted;

  @override
  Widget build(BuildContext context) {
    if (reducedMotion) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppColors.goldGradient,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(70),
              blurRadius: 8,
            ),
          ],
        ),
        child: Center(
          child: Text(
            asset.semanticFallbackEmoji,
            style: TextStyle(fontSize: size * 0.48),
          ),
        ),
      );
    }

    if (asset.isVideo) {
      if (previewOnly) {
        return ReactionVideoThumbnail(
          asset: asset,
          width: size,
        );
      }
      final audio = AudioService();
      return ReactionVideoPlayer(
        asset: asset,
        eventKey: eventKey,
        width: size,
        muted: !audio.isSoundEnabled,
        volume: audio.sfxVolume,
        onCompleted: onCompleted,
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        asset.assetPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => Center(
          child: Text(
            asset.semanticFallbackEmoji,
            style: TextStyle(fontSize: size * 0.5),
          ),
        ),
      ),
    );
  }
}

/// Floating animated speech/mascot reaction overlay attached near a player seat.
class ReactionOverlayBubble extends StatelessWidget {
  const ReactionOverlayBubble({
    super.key,
    required this.event,
    required this.isRedTheme,
    this.reducedMotion = false,
  });

  final ActiveReactionEvent event;
  final bool isRedTheme;
  final bool reducedMotion;

  void _handleVideoComplete(BuildContext context) {
    try {
      context.read<ReactionService>().completeReaction(
            senderId: event.senderId,
            eventKey: event.eventKey,
          );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final label = localizedReactionLabel(context, event.reactionId);
    final bg = isRedTheme
        ? const Color(0xFF21101C).withAlpha(240)
        : Colors.white.withAlpha(245);
    final textColor = isRedTheme ? Colors.white : AppColors.grey900;
    final asset = event.asset;
    final isVideoOverlay = asset.isVideo && !reducedMotion;

    return Semantics(
      liveRegion: true,
      label: '${event.senderName}: $label',
      child: AnimatedScale(
        scale: 1.0,
        duration:
            reducedMotion ? Duration.zero : const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isVideoOverlay ? 7 : 10,
            vertical: isVideoOverlay ? 6 : 6,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.gold, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(115),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MascotReactionVisual(
                asset: asset,
                size: isVideoOverlay ? 164 : 68,
                reducedMotion: reducedMotion,
                previewOnly: false,
                eventKey: event.eventKey,
                onCompleted:
                    isVideoOverlay ? () => _handleVideoComplete(context) : null,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact non-blocking picker sheet allowing the player to choose one of
/// King's 3 video reactions or Queen's 6 animated WebP reactions.
class ReactionPickerSheet extends StatelessWidget {
  const ReactionPickerSheet({
    super.key,
    required this.character,
    required this.isRedTheme,
    required this.reducedMotion,
    required this.cooldownMs,
    required this.onSelect,
  });

  final MascotCharacter character;
  final bool isRedTheme;
  final bool reducedMotion;
  final int cooldownMs;
  final ValueChanged<ReactionId> onSelect;

  static Future<void> show({
    required BuildContext context,
    required MascotCharacter character,
    required bool isRedTheme,
    required bool reducedMotion,
    required int cooldownMs,
    required ValueChanged<ReactionId> onSelect,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => ReactionPickerSheet(
        character: character,
        isRedTheme: isRedTheme,
        reducedMotion: reducedMotion,
        cooldownMs: cooldownMs,
        onSelect: (id) {
          Navigator.of(context).pop();
          onSelect(id);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final bg = isRedTheme ? const Color(0xFF1D0D18) : Colors.white;
    final txt = isRedTheme ? Colors.white : AppColors.grey900;
    final sub = isRedTheme ? Colors.white70 : AppColors.grey700;
    final disabled = cooldownMs > 0;
    final defs = ReactionCatalog.definitionsFor(character);
    final isKingVideoPicker = character == MascotCharacter.king;

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.goldOpacity(0.55), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(140),
              blurRadius: 24,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.emoji_emotions_rounded, color: AppColors.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.reactionPickerTitle,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: txt,
                    ),
                  ),
                ),
                if (disabled)
                  Text(
                    l.reactionCooldownHint(
                        ((cooldownMs / 1000).ceil()).clamp(1, 9)),
                    style: const TextStyle(fontSize: 11, color: AppColors.gold),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final def in defs)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: InkWell(
                        onTap: disabled ? null : () => onSelect(def.id),
                        borderRadius: BorderRadius.circular(14),
                        child: Opacity(
                          opacity: disabled ? 0.45 : 1.0,
                          child: Container(
                            width: isKingVideoPicker ? 102 : 84,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isRedTheme
                                  ? Colors.white.withAlpha(14)
                                  : AppColors.grey50,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.goldOpacity(0.3),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MascotReactionVisual(
                                  asset: def.assetFor(character),
                                  size: isKingVideoPicker ? 86 : 56,
                                  reducedMotion: reducedMotion,
                                  previewOnly: true,
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  localizedReactionLabel(context, def.id),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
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
        ),
      ),
    );
  }
}
