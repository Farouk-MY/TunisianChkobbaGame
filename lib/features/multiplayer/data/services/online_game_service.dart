// lib/features/multiplayer/data/services/online_game_service.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../reactions/domain/quick_message_models.dart';
import '../../../reactions/domain/reaction_models.dart';

/// Ephemeral event types broadcast over Supabase Realtime (authoritative state
/// flows strictly through Postgres `match_player_views` + Edge Functions).
class GameEvent {
  static const reaction = 'reaction';
  static const quickMessage = 'quick_message';
  static const rematchRequest = 'rematch_request';
  static const rematchChildReady = 'rematch_child_ready';
  static const presence = 'presence';
}

/// Service managing Supabase Realtime subscriptions for an online match:
/// - Listens to caller's masked `match_player_views` Postgres rows
/// - Broadcasts & receives allowlisted ephemeral `reaction` IDs and `presence`
class OnlineGameService {
  RealtimeChannel? _channel;
  String? _currentMatchId;
  Timer? _heartbeatTimer;

  final _projectedStateController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _eventController = StreamController<Map<String, dynamic>>.broadcast();
  final _presenceController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _reactionController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _quickMessageController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get onProjectedState =>
      _projectedStateController.stream;
  Stream<Map<String, dynamic>> get onEvent => _eventController.stream;
  Stream<Map<String, dynamic>> get onPresence => _presenceController.stream;
  Stream<Map<String, dynamic>> get onReaction => _reactionController.stream;
  Stream<Map<String, dynamic>> get onQuickMessage =>
      _quickMessageController.stream;

  bool get isConnected => _channel != null;
  String? get matchId => _currentMatchId;

  Future<void> joinChannel(String matchId) async {
    await leaveChannel();

    _currentMatchId = matchId;
    final myId = SupabaseService.currentUserId;
    debugPrint('[OnlineGame] Joining channel game:$matchId (self: false)');

    _channel = SupabaseService.client.channel(
      'game:$matchId',
      opts: const RealtimeChannelConfig(self: false),
    );

    _channel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'match_player_views',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'match_id',
            value: matchId,
          ),
          callback: (payload) {
            final rec = payload.newRecord;
            if (rec.isEmpty) return;
            if (myId != null && rec['player_id'] != myId) return;
            final projected = rec['projected_state'];
            if (projected is Map) {
              _projectedStateController.add(
                Map<String, dynamic>.from(projected),
              );
            }
          },
        )
        .onBroadcast(
          event: GameEvent.reaction,
          callback: (payload) {
            final rxId = payload['reactionId'] as String?;
            if (!ReactionCatalog.isAllowedReactionId(rxId)) return;
            _reactionController.add(payload);
          },
        )
        .onBroadcast(
          event: GameEvent.quickMessage,
          callback: (payload) {
            final phraseId = payload['phraseId'] as String?;
            if (!QuickPhraseCatalog.isAllowedPhraseId(phraseId)) return;
            _quickMessageController.add(payload);
          },
        )
        .onBroadcast(
          event: GameEvent.rematchRequest,
          callback: (payload) {
            _eventController
                .add({'type': GameEvent.rematchRequest, ...payload});
          },
        )
        .onBroadcast(
          event: GameEvent.rematchChildReady,
          callback: (payload) {
            _eventController
                .add({'type': GameEvent.rematchChildReady, ...payload});
          },
        )
        .onBroadcast(
          event: GameEvent.presence,
          callback: (payload) {
            _presenceController.add(payload);
          },
        )
        .subscribe((status, [error]) {
      debugPrint('[OnlineGame] Channel status: $status error: $error');
    });

    _startHeartbeat(matchId);
  }

  Future<void> leaveChannel() async {
    _stopHeartbeat();
    if (_channel != null) {
      await _channel!.unsubscribe();
      _channel = null;
      _currentMatchId = null;
      debugPrint('[OnlineGame] Left channel');
    }
  }

  Future<void> broadcastReaction(Map<String, dynamic> reactionPayload) async {
    if (_channel == null) return;
    final rxId = reactionPayload['reactionId'] as String?;
    if (!ReactionCatalog.isAllowedReactionId(rxId)) return;
    await _channel!.sendBroadcastMessage(
      event: GameEvent.reaction,
      payload: reactionPayload,
    );
  }

  Future<void> broadcastQuickMessage(Map<String, dynamic> payload) async {
    if (_channel == null) return;
    final phraseId = payload['phraseId'] as String?;
    if (!QuickPhraseCatalog.isAllowedPhraseId(phraseId)) return;
    await _channel!.sendBroadcastMessage(
      event: GameEvent.quickMessage,
      payload: payload,
    );
  }

  Future<void> broadcastEvent(
      String eventType, Map<String, dynamic> data) async {
    if (_channel == null) return;
    await _channel!.sendBroadcastMessage(event: eventType, payload: data);
  }

  void _startHeartbeat(String matchId) {
    _stopHeartbeat();
    final userId = SupabaseService.currentUserId ?? 'unknown';
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _channel?.sendBroadcastMessage(
        event: GameEvent.presence,
        payload: {
          'userId': userId,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
      );
      if (SupabaseService.isAuthenticated) {
        unawaited(
          SupabaseService.client.rpc('rpc_heartbeat_match',
              params: {'p_match_id': matchId}).then((_) {}, onError: (_) {}),
        );
      }
    });
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  void dispose() {
    _stopHeartbeat();
    _channel?.unsubscribe();
    _projectedStateController.close();
    _eventController.close();
    _presenceController.close();
    _reactionController.close();
    _quickMessageController.close();
  }
}
