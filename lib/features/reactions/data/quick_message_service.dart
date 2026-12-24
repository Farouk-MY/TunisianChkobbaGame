// lib/features/reactions/data/quick_message_service.dart

import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import '../domain/quick_message_models.dart';

/// Coordinates allowlisted, rate-limited seat-originated quick speech bubbles
/// across offline AI matches and online Realtime multiplayer games.
class QuickMessageService extends ChangeNotifier {
  QuickMessageService({
    this.displayDuration = const Duration(milliseconds: 3000),
    this.senderCooldown = const Duration(milliseconds: 2200),
    this.rateLimitWindow = const Duration(seconds: 20),
    this.maxEventsInWindow = 5,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  final Duration displayDuration;
  final Duration senderCooldown;
  final Duration rateLimitWindow;
  final int maxEventsInWindow;
  final DateTime Function() _nowProvider;

  final Map<String, ActiveQuickMessageEvent> _activeBySender = {};
  final Map<String, DateTime> _lastSentAtBySender = {};
  final Map<String, Queue<DateTime>> _windowTimestampsBySender = {};
  final Map<String, Timer> _expiryTimers = {};
  bool _disposed = false;

  Map<String, ActiveQuickMessageEvent> get activeBySender =>
      Map.unmodifiable(_activeBySender);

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

  int remainingCooldownMs(String senderId) {
    final last = _lastSentAtBySender[senderId];
    if (last == null) return 0;
    final elapsed = _nowProvider().difference(last);
    final remaining = senderCooldown - elapsed;
    return remaining.isNegative ? 0 : remaining.inMilliseconds;
  }

  /// Displays a quick phrase bubble from [senderId] and returns an allowlisted
  /// ephemeral broadcast payload `{phraseId, languageCode, senderId, senderName, sentAt}`.
  Map<String, dynamic>? triggerLocalQuickMessage({
    required String senderId,
    required String senderName,
    required QuickPhraseId phraseId,
    required String languageCode,
    bool enabled = true,
    bool byAI = false,
  }) {
    if (_disposed || !enabled) return null;
    if (!byAI && !canSend(senderId)) return null;

    final now = _nowProvider();
    _lastSentAtBySender[senderId] = now;
    final queue =
        _windowTimestampsBySender.putIfAbsent(senderId, Queue<DateTime>.new);
    while (queue.isNotEmpty && now.difference(queue.first) > rateLimitWindow) {
      queue.removeFirst();
    }
    queue.addLast(now);

    final normLang = QuickPhraseCatalog.normalizeLanguage(languageCode);
    final text = QuickPhraseCatalog.textFor(phraseId, normLang);
    final event = ActiveQuickMessageEvent(
      eventKey: '${senderId}_${phraseId.name}_${now.microsecondsSinceEpoch}',
      senderId: senderId,
      senderName: senderName,
      phraseId: phraseId,
      languageCode: normLang,
      displayText: text,
      isRtl: QuickPhraseCatalog.isRtlText(text),
      expiresAt: now.add(displayDuration),
      byAI: byAI,
    );
    _activateEvent(event);

    return {
      'phraseId': phraseId.name,
      'languageCode': normLang,
      'senderId': senderId,
      'senderName': senderName,
      'sentAt': now.toIso8601String(),
    };
  }

  /// Processes an incoming Realtime broadcast payload strictly through
  /// allowlist, mute, blocklist, and rate-limit checks.
  bool handleRemotePayload(
    Map<String, dynamic> payload, {
    required String fallbackLanguageCode,
    bool chatMuted = false,
    Set<String> blockedUserIds = const {},
  }) {
    if (_disposed || chatMuted) return false;
    final rawPhrase = payload['phraseId'] as String?;
    final senderId = payload['senderId'] as String?;
    if (senderId == null ||
        senderId.isEmpty ||
        blockedUserIds.contains(senderId) ||
        !QuickPhraseCatalog.isAllowedPhraseId(rawPhrase)) {
      return false;
    }
    if (!canSend(senderId)) return false;

    final phraseId = QuickPhraseId.tryParse(rawPhrase)!;
    final normLang = QuickPhraseCatalog.normalizeLanguage(
      payload['languageCode'] as String? ?? fallbackLanguageCode,
    );
    final senderName = payload['senderName'] as String? ?? 'Joueur';
    final text = QuickPhraseCatalog.textFor(phraseId, normLang);
    final now = _nowProvider();

    _lastSentAtBySender[senderId] = now;
    final queue =
        _windowTimestampsBySender.putIfAbsent(senderId, Queue<DateTime>.new);
    queue.addLast(now);

    _activateEvent(
      ActiveQuickMessageEvent(
        eventKey: '${senderId}_${phraseId.name}_${now.microsecondsSinceEpoch}',
        senderId: senderId,
        senderName: senderName,
        phraseId: phraseId,
        languageCode: normLang,
        displayText: text,
        isRtl: QuickPhraseCatalog.isRtlText(text),
        expiresAt: now.add(displayDuration),
      ),
    );
    return true;
  }

  void _activateEvent(ActiveQuickMessageEvent event) {
    _expiryTimers[event.senderId]?.cancel();
    _activeBySender[event.senderId] = event;
    _expiryTimers[event.senderId] = Timer(displayDuration, () {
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
