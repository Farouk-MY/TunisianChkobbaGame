import 'dart:async';
import 'dart:collection';
import 'package:flutter/widgets.dart';
import '../domain/reaction_models.dart';
import '../presentation/widgets/reaction_video_player.dart';

/// Coordinates cooldowns, sliding-window rate limits, local asset precaching,
/// allowlist verification, and temporary display slots for animated reactions.
class ReactionService extends ChangeNotifier {
  ReactionService({
    this.displayDuration = const Duration(milliseconds: 2400),
    this.senderCooldown = const Duration(milliseconds: 3500),
    this.rateLimitWindow = const Duration(seconds: 20),
    this.maxEventsInWindow = 4,
    this.honorAssetDuration = true,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  final Duration displayDuration;
  final Duration senderCooldown;
  final Duration rateLimitWindow;
  final int maxEventsInWindow;
  final bool honorAssetDuration;
  final DateTime Function() _nowProvider;

  final Map<String, ActiveReactionEvent> _activeBySender = {};
  final Map<String, DateTime> _lastSentAtBySender = {};
  final Map<String, Queue<DateTime>> _windowTimestampsBySender = {};
  final Map<String, Timer> _expiryTimers = {};
  bool _precached = false;
  bool _disposed = false;

  Map<String, ActiveReactionEvent> get activeBySender =>
      Map.unmodifiable(_activeBySender);

  /// Warm up Flutter's image cache for Queen's WebP reactions and extract
  /// cached picker thumbnails for King's `.mp4` reaction videos once.
  Future<void> precacheAll(BuildContext context) async {
    if (_precached || _disposed) return;
    _precached = true;
    for (final path in ReactionCatalog.queenWebpAssetPaths) {
      if (!context.mounted) return;
      unawaited(
        precacheImage(AssetImage(path), context).catchError((_) {}),
      );
    }
    unawaited(
      ReactionVideoPlayer.preloadThumbnails(
        ReactionCatalog.kingVideoAssetPaths,
      ),
    );
  }

  /// Returns true if [senderId] can send a reaction now without violating cooldown/rate limit.
  bool canSend(String senderId) {
    final now = _nowProvider();
    final last = _lastSentAtBySender[senderId];
    if (last != null && now.difference(last) < senderCooldown) {
      return false;
    }
    final queue = _windowTimestampsBySender[senderId];
    if (queue != null) {
      while (
          queue.isNotEmpty && now.difference(queue.first) > rateLimitWindow) {
        queue.removeFirst();
      }
      if (queue.length >= maxEventsInWindow) {
        return false;
      }
    }
    return true;
  }

  /// Remaining cooldown in milliseconds for UI button feedback.
  int remainingCooldownMs(String senderId) {
    final last = _lastSentAtBySender[senderId];
    if (last == null) return 0;
    final elapsed = _nowProvider().difference(last);
    final remaining = senderCooldown - elapsed;
    return remaining.isNegative ? 0 : remaining.inMilliseconds;
  }

  Duration _effectiveDurationFor(ReactionAsset asset) {
    if (honorAssetDuration && asset.isVideo) {
      return Duration(milliseconds: asset.durationMs + 400);
    }
    return displayDuration;
  }

  /// Validates allowlist + rate limits, displays locally, and returns a compact
  /// broadcast payload `{reactionId, character, senderId, sentAt}` if accepted.
  Map<String, dynamic>? triggerLocalReaction({
    required String senderId,
    required String senderName,
    required ReactionId reactionId,
    required MascotCharacter character,
    bool reactionsEnabled = true,
    bool byAI = false,
  }) {
    if (_disposed || !reactionsEnabled) return null;
    if (!byAI && !canSend(senderId)) return null;

    final now = _nowProvider();
    _lastSentAtBySender[senderId] = now;
    final queue =
        _windowTimestampsBySender.putIfAbsent(senderId, Queue<DateTime>.new);
    while (queue.isNotEmpty && now.difference(queue.first) > rateLimitWindow) {
      queue.removeFirst();
    }
    queue.addLast(now);

    final asset = ReactionCatalog.assetFor(reactionId, character);
    final effectiveDuration = _effectiveDurationFor(asset);
    final event = ActiveReactionEvent(
      eventKey: '${senderId}_${reactionId.name}_${now.microsecondsSinceEpoch}',
      senderId: senderId,
      senderName: senderName,
      reactionId: reactionId,
      character: character,
      expiresAt: now.add(effectiveDuration),
      byAI: byAI,
    );
    _activateEvent(event, effectiveDuration);

    return {
      'reactionId': reactionId.name,
      'character': character.name,
      'senderId': senderId,
      'senderName': senderName,
      'sentAt': now.toIso8601String(),
    };
  }

  /// Processes an incoming Realtime broadcast payload strictly through allowlist & rate limits.
  bool handleRemotePayload(
    Map<String, dynamic> payload, {
    required bool reactionsEnabled,
    Set<String> blockedUserIds = const {},
  }) {
    if (_disposed || !reactionsEnabled) return false;
    final rawId = payload['reactionId'] as String?;
    final senderId = payload['senderId'] as String?;
    if (senderId == null ||
        senderId.isEmpty ||
        blockedUserIds.contains(senderId) ||
        !ReactionCatalog.isAllowedReactionId(rawId)) {
      return false;
    }
    if (!canSend(senderId)) return false;

    final reactionId = ReactionId.tryParse(rawId)!;
    final character = MascotCharacter.fromId(payload['character'] as String?);
    final senderName = payload['senderName'] as String? ?? 'Joueur';
    final now = _nowProvider();

    _lastSentAtBySender[senderId] = now;
    final queue =
        _windowTimestampsBySender.putIfAbsent(senderId, Queue<DateTime>.new);
    queue.addLast(now);

    final asset = ReactionCatalog.assetFor(reactionId, character);
    final effectiveDuration = _effectiveDurationFor(asset);
    _activateEvent(
      ActiveReactionEvent(
        eventKey:
            '${senderId}_${reactionId.name}_${now.microsecondsSinceEpoch}',
        senderId: senderId,
        senderName: senderName,
        reactionId: reactionId,
        character: character,
        expiresAt: now.add(effectiveDuration),
      ),
      effectiveDuration,
    );
    return true;
  }

  /// Called when a single-shot video reaction naturally finishes playback so
  /// the overlay dismisses promptly without waiting for the safety expiry timer.
  void completeReaction({
    required String senderId,
    required String eventKey,
  }) {
    if (_disposed) return;
    final current = _activeBySender[senderId];
    if (current != null && current.eventKey == eventKey) {
      _expiryTimers.remove(senderId)?.cancel();
      _activeBySender.remove(senderId);
      notifyListeners();
    }
  }

  void _activateEvent(ActiveReactionEvent event, Duration duration) {
    _expiryTimers[event.senderId]?.cancel();
    _activeBySender[event.senderId] = event;
    _expiryTimers[event.senderId] = Timer(duration, () {
      _expiryTimers.remove(event.senderId);
      final current = _activeBySender[event.senderId];
      if (current != null && current.eventKey == event.eventKey) {
        _activeBySender.remove(event.senderId);
        if (!_disposed) notifyListeners();
      }
    });
    if (!_disposed) notifyListeners();
  }

  void clearAll() {
    for (final t in _expiryTimers.values) {
      t.cancel();
    }
    _expiryTimers.clear();
    _activeBySender.clear();
    _lastSentAtBySender.clear();
    _windowTimestampsBySender.clear();
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final t in _expiryTimers.values) {
      t.cancel();
    }
    _expiryTimers.clear();
    super.dispose();
  }
}
