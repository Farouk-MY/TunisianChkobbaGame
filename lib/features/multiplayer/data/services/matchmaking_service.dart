// lib/features/multiplayer/data/services/matchmaking_service.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';

class MatchStatus {
  static const waiting = 'waiting';
  static const playing = 'playing';
  static const finished = 'finished';
  static const cancelled = 'cancelled';
}

/// Represents a match record from Supabase `public.matches`.
class MatchData {
  final String id;
  final String matchCode;
  final String hostId;
  final String hostName;
  final String? hostAvatar;
  final String? guestId;
  final String? guestName;
  final String? guestAvatar;
  final String status;
  final int targetScore;
  final String mode; // '1v1' or '2v2'
  final int stakeCoins;
  final bool isPrivate;
  final int stateVersion;
  final DateTime? turnDeadlineAt;
  final String? winnerId;
  final int? winningTeam;
  final int hostScore;
  final int guestScore;
  final DateTime createdAt;

  const MatchData({
    required this.id,
    required this.matchCode,
    required this.hostId,
    required this.hostName,
    this.hostAvatar,
    this.guestId,
    this.guestName,
    this.guestAvatar,
    required this.status,
    required this.targetScore,
    this.mode = '1v1',
    this.stakeCoins = 0,
    this.isPrivate = false,
    this.stateVersion = 0,
    this.turnDeadlineAt,
    this.winnerId,
    this.winningTeam,
    required this.hostScore,
    required this.guestScore,
    required this.createdAt,
  });

  bool get isWaiting => status == MatchStatus.waiting;
  bool get isPlaying => status == MatchStatus.playing;
  bool get isFinished => status == MatchStatus.finished;
  bool get isCancelled => status == MatchStatus.cancelled;
  bool get hasGuest => guestId != null;
  bool get is2v2 => mode == '2v2';
  int get requiredPlayers => is2v2 ? 4 : 2;

  factory MatchData.fromMap(Map<String, dynamic> map) {
    return MatchData(
      id: map['id'] as String,
      matchCode: map['match_code'] as String,
      hostId: map['host_id'] as String,
      hostName: map['host_name'] as String? ?? 'Joueur',
      hostAvatar: map['host_avatar'] as String?,
      guestId: map['guest_id'] as String?,
      guestName: map['guest_name'] as String?,
      guestAvatar: map['guest_avatar'] as String?,
      status: map['status'] as String? ?? MatchStatus.waiting,
      targetScore: map['target_score'] as int? ?? 21,
      mode: map['mode'] as String? ?? '1v1',
      stakeCoins: map['stake_coins'] as int? ?? 0,
      isPrivate: map['is_private'] as bool? ?? false,
      stateVersion: map['state_version'] as int? ?? 0,
      turnDeadlineAt: map['turn_deadline_at'] != null
          ? DateTime.tryParse(map['turn_deadline_at'].toString())
          : null,
      winnerId: map['winner_id'] as String?,
      winningTeam: map['winning_team'] as int?,
      hostScore: map['host_score'] as int? ?? 0,
      guestScore: map['guest_score'] as int? ?? 0,
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Gateway delegating match mutations to the server-authoritative `chkobba-engine`
/// Edge Function rather than direct client table writes.
abstract class ChkobbaEngineGateway {
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> body);
}

class _SupabaseChkobbaEngineGateway implements ChkobbaEngineGateway {
  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> body) async {
    final res = await SupabaseService.client.functions
        .invoke('chkobba-engine', body: body);
    if (res.data is Map) {
      final map = Map<String, dynamic>.from(res.data as Map);
      if (res.status >= 400 && map['error'] != null) {
        throw Exception(map['error']);
      }
      return map;
    }
    throw Exception('Invalid response from chkobba-engine (${res.status})');
  }
}

/// Service handling online match creation, joining, quick matchmaking, cancellation,
/// and Realtime participant/status tracking via `chkobba-engine`.
class MatchmakingService {
  MatchmakingService._({ChkobbaEngineGateway? engineGateway})
      : _engine = engineGateway ?? _SupabaseChkobbaEngineGateway();

  static final MatchmakingService instance = MatchmakingService._();

  final ChkobbaEngineGateway _engine;
  RealtimeChannel? _matchChannel;
  StreamController<MatchData>? _matchStreamController;

  Future<Map<String, dynamic>> invokeEngine(Map<String, dynamic> body) =>
      _engine.invoke(body);

  Future<MatchData> createMatch({
    int targetScore = 21,
    String mode = '1v1',
    int stakeCoins = 0,
    bool isPrivate = false,
  }) async {
    if (!SupabaseService.isAuthenticated) {
      throw Exception('Not authenticated');
    }
    final res = await _engine.invoke({
      'action': 'create_match',
      'mode': mode,
      'targetScore': targetScore,
      'stakeCoins': stakeCoins,
      'isPrivate': isPrivate,
    });
    return MatchData.fromMap(Map<String, dynamic>.from(res['match'] as Map));
  }

  Future<MatchData> joinByCode(String code) async {
    if (!SupabaseService.isAuthenticated) {
      throw Exception('Not authenticated');
    }
    final res = await _engine.invoke({
      'action': 'join_match',
      'matchCode': code.toUpperCase().trim(),
    });
    return MatchData.fromMap(Map<String, dynamic>.from(res['match'] as Map));
  }

  Future<MatchData> joinById(String matchId) async {
    if (!SupabaseService.isAuthenticated) {
      throw Exception('Not authenticated');
    }
    final res = await _engine.invoke({
      'action': 'join_match',
      'matchId': matchId,
    });
    return MatchData.fromMap(Map<String, dynamic>.from(res['match'] as Map));
  }

  Future<MatchData> quickMatch({
    int targetScore = 21,
    String mode = '1v1',
    int stakeCoins = 0,
  }) async {
    if (!SupabaseService.isAuthenticated) {
      throw Exception('Not authenticated');
    }
    final res = await _engine.invoke({
      'action': 'quick_match',
      'mode': mode,
      'targetScore': targetScore,
      'stakeCoins': stakeCoins,
    });
    return MatchData.fromMap(Map<String, dynamic>.from(res['match'] as Map));
  }

  Future<void> cancelMatch(String matchId) async {
    if (!SupabaseService.isAuthenticated) return;
    await _engine.invoke({
      'action': 'cancel_match',
      'matchId': matchId,
    });
    debugPrint('[Matchmaking] Cancelled match: $matchId');
  }

  Future<MatchData?> getMatch(String matchId) async {
    final data = await SupabaseService.client
        .from('matches')
        .select()
        .eq('id', matchId)
        .maybeSingle();
    if (data == null) return null;
    return MatchData.fromMap(data);
  }

  Stream<MatchData> listenToMatch(String matchId) {
    _matchStreamController?.close();
    _matchStreamController = StreamController<MatchData>.broadcast();

    _matchChannel = SupabaseService.client
        .channel('match-$matchId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'matches',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: matchId,
          ),
          callback: (payload) {
            final newData = payload.newRecord;
            if (newData.isNotEmpty) {
              _matchStreamController?.add(MatchData.fromMap(newData));
            }
          },
        )
        .subscribe();

    return _matchStreamController!.stream;
  }

  void stopListening() {
    _matchChannel?.unsubscribe();
    _matchChannel = null;
    _matchStreamController?.close();
    _matchStreamController = null;
  }
}
