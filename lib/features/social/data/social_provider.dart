import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/supabase_service.dart';

class SocialPlayerSummary {
  final String id;
  final String displayName;
  final String? avatarUrl;
  final String friendCode;
  final int eloRating;
  final int gamesPlayed;
  final int gamesWon;

  const SocialPlayerSummary({
    required this.id,
    required this.displayName,
    this.avatarUrl,
    required this.friendCode,
    this.eloRating = 1000,
    this.gamesPlayed = 0,
    this.gamesWon = 0,
  });

  factory SocialPlayerSummary.fromMap(Map<String, dynamic> map) {
    return SocialPlayerSummary(
      id: map['id'] as String,
      displayName: map['display_name'] as String? ?? 'Joueur',
      avatarUrl: map['avatar_url'] as String?,
      friendCode: map['friend_code'] as String? ?? 'CHK-?????',
      eloRating: map['elo_rating'] as int? ?? 1000,
      gamesPlayed: map['games_played'] as int? ?? 0,
      gamesWon: map['games_won'] as int? ?? 0,
    );
  }
}

class FriendshipEntry {
  final String id;
  final String requesterId;
  final String addresseeId;
  final String status;
  final SocialPlayerSummary peer;

  const FriendshipEntry({
    required this.id,
    required this.requesterId,
    required this.addresseeId,
    required this.status,
    required this.peer,
  });
}

class MatchInvitationEntry {
  final String id;
  final String senderId;
  final String senderName;
  final String receiverId;
  final String matchId;
  final String mode;
  final int targetScore;
  final int stakeCoins;
  final String status;
  final DateTime expiresAt;

  const MatchInvitationEntry({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.receiverId,
    required this.matchId,
    required this.mode,
    required this.targetScore,
    required this.stakeCoins,
    required this.status,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class AppNotificationEntry {
  final String id;
  final String type;
  final String titleKey;
  final String bodyKey;
  final Map<String, dynamic> payload;
  final bool isRead;
  final DateTime createdAt;

  const AppNotificationEntry({
    required this.id,
    required this.type,
    required this.titleKey,
    required this.bodyKey,
    required this.payload,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotificationEntry.fromMap(Map<String, dynamic> map) {
    return AppNotificationEntry(
      id: map['id'] as String,
      type: map['type'] as String? ?? 'system',
      titleKey: map['title_key'] as String? ?? '',
      bodyKey: map['body_key'] as String? ?? '',
      payload: map['payload'] is Map
          ? Map<String, dynamic>.from(map['payload'] as Map)
          : const {},
      isRead: map['is_read'] as bool? ?? false,
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

abstract class SocialGateway {
  Future<String> fetchMyFriendCode(String userId);
  Future<List<SocialPlayerSummary>> searchPlayers(String query);
  Future<List<FriendshipEntry>> fetchFriendships(String userId);
  Future<List<SocialPlayerSummary>> fetchBlockedUsers(String userId);
  Future<List<MatchInvitationEntry>> fetchPendingInvitations(String userId);
  Future<List<AppNotificationEntry>> fetchNotifications(String userId);
  Future<void> sendFriendRequest(String targetId);
  Future<void> respondFriendRequest(String friendshipId, bool accept);
  Future<void> cancelFriendRequest(String friendshipId);
  Future<void> removeFriend(String friendId);
  Future<void> blockUser(String targetId);
  Future<void> unblockUser(String targetId);
  Future<void> sendMatchInvitation(String receiverId, String matchId);
  Future<Map<String, dynamic>> respondMatchInvitation(
      String invitationId, bool accept);
  Future<void> markAllNotificationsRead(String userId);
}

class _SupabaseSocialGateway implements SocialGateway {
  @override
  Future<String> fetchMyFriendCode(String userId) async {
    final row = await SupabaseService.client
        .from('profiles')
        .select('friend_code')
        .eq('id', userId)
        .maybeSingle();
    return row?['friend_code'] as String? ?? 'CHK-?????';
  }

  @override
  Future<List<SocialPlayerSummary>> searchPlayers(String query) async {
    final rows = await SupabaseService.client
        .rpc('rpc_search_players', params: {'p_query': query});
    return [
      for (final r in (rows as List))
        SocialPlayerSummary.fromMap(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<List<FriendshipEntry>> fetchFriendships(String userId) async {
    final rows = await SupabaseService.client
        .from('friendships')
        .select()
        .or('requester_id.eq.$userId,addressee_id.eq.$userId')
        .inFilter('status', ['pending', 'accepted']);

    final rawList = List<Map<String, dynamic>>.from(rows as List);
    if (rawList.isEmpty) return const [];

    final peerIds = <String>{
      for (final r in rawList)
        (r['requester_id'] == userId ? r['addressee_id'] : r['requester_id'])
            as String,
    }.toList();

    final profRows = await SupabaseService.client
        .from('profiles')
        .select(
            'id, display_name, avatar_url, friend_code, elo_rating, games_played, games_won')
        .inFilter('id', peerIds);
    final profById = {
      for (final p in (profRows as List))
        (p as Map)['id'] as String:
            SocialPlayerSummary.fromMap(Map<String, dynamic>.from(p)),
    };

    return [
      for (final r in rawList)
        () {
          final peerId = (r['requester_id'] == userId
              ? r['addressee_id']
              : r['requester_id']) as String;
          return FriendshipEntry(
            id: r['id'] as String,
            requesterId: r['requester_id'] as String,
            addresseeId: r['addressee_id'] as String,
            status: r['status'] as String,
            peer: profById[peerId] ??
                SocialPlayerSummary(
                  id: peerId,
                  displayName: 'Joueur',
                  friendCode: 'CHK-?????',
                ),
          );
        }(),
    ];
  }

  @override
  Future<List<SocialPlayerSummary>> fetchBlockedUsers(String userId) async {
    final rows = await SupabaseService.client
        .from('user_blocks')
        .select('blocked_id')
        .eq('blocker_id', userId);
    final ids = [
      for (final r in (rows as List)) (r as Map)['blocked_id'] as String,
    ];
    if (ids.isEmpty) return const [];
    final profRows = await SupabaseService.client
        .from('profiles')
        .select(
            'id, display_name, avatar_url, friend_code, elo_rating, games_played, games_won')
        .inFilter('id', ids);
    return [
      for (final p in (profRows as List))
        SocialPlayerSummary.fromMap(Map<String, dynamic>.from(p as Map)),
    ];
  }

  @override
  Future<List<MatchInvitationEntry>> fetchPendingInvitations(
      String userId) async {
    final rows = await SupabaseService.client
        .from('match_invitations')
        .select()
        .eq('receiver_id', userId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);

    final raw = List<Map<String, dynamic>>.from(rows as List);
    if (raw.isEmpty) return const [];
    final senderIds = {for (final r in raw) r['sender_id'] as String}.toList();
    final profs = await SupabaseService.client
        .from('profiles')
        .select('id, display_name')
        .inFilter('id', senderIds);
    final nameById = {
      for (final p in (profs as List))
        (p as Map)['id'] as String: p['display_name'] as String? ?? 'Joueur',
    };

    return [
      for (final r in raw)
        MatchInvitationEntry(
          id: r['id'] as String,
          senderId: r['sender_id'] as String,
          senderName: nameById[r['sender_id']] ?? 'Joueur',
          receiverId: r['receiver_id'] as String,
          matchId: r['match_id'] as String,
          mode: r['mode'] as String? ?? '1v1',
          targetScore: r['target_score'] as int? ?? 21,
          stakeCoins: r['stake_coins'] as int? ?? 0,
          status: r['status'] as String? ?? 'pending',
          expiresAt: DateTime.tryParse(r['expires_at']?.toString() ?? '') ??
              DateTime.now(),
        ),
    ];
  }

  @override
  Future<List<AppNotificationEntry>> fetchNotifications(String userId) async {
    final rows = await SupabaseService.client
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(50);
    return [
      for (final r in (rows as List))
        AppNotificationEntry.fromMap(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<void> sendFriendRequest(String targetId) async {
    await SupabaseService.client
        .rpc('rpc_send_friend_request', params: {'p_target_id': targetId});
  }

  @override
  Future<void> respondFriendRequest(String friendshipId, bool accept) async {
    await SupabaseService.client.rpc('rpc_respond_friend_request', params: {
      'p_friendship_id': friendshipId,
      'p_accept': accept,
    });
  }

  @override
  Future<void> cancelFriendRequest(String friendshipId) async {
    await SupabaseService.client.rpc('rpc_cancel_friend_request', params: {
      'p_friendship_id': friendshipId,
    });
  }

  @override
  Future<void> removeFriend(String friendId) async {
    await SupabaseService.client
        .rpc('rpc_remove_friend', params: {'p_friend_id': friendId});
  }

  @override
  Future<void> blockUser(String targetId) async {
    await SupabaseService.client
        .rpc('rpc_block_user', params: {'p_target_id': targetId});
  }

  @override
  Future<void> unblockUser(String targetId) async {
    await SupabaseService.client
        .rpc('rpc_unblock_user', params: {'p_target_id': targetId});
  }

  @override
  Future<void> sendMatchInvitation(String receiverId, String matchId) async {
    await SupabaseService.client.rpc('rpc_send_match_invitation', params: {
      'p_receiver_id': receiverId,
      'p_match_id': matchId,
    });
  }

  @override
  Future<Map<String, dynamic>> respondMatchInvitation(
      String invitationId, bool accept) async {
    final res = await SupabaseService.client
        .rpc('rpc_respond_match_invitation', params: {
      'p_invitation_id': invitationId,
      'p_accept': accept,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  @override
  Future<void> markAllNotificationsRead(String userId) async {
    await SupabaseService.client
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }
}

/// Manages friends, blocks, match invitations, and in-app notifications.
class SocialProvider extends ChangeNotifier {
  SocialProvider({
    SocialGateway? gateway,
    bool enableRealtime = true,
  })  : _gateway = gateway ?? _SupabaseSocialGateway(),
        _enableRealtime = enableRealtime;

  final SocialGateway _gateway;
  final bool _enableRealtime;

  String? _userId;
  String _myFriendCode = 'CHK-?????';
  bool _isLoading = false;
  String? _error;

  List<FriendshipEntry> _friendships = const [];
  List<SocialPlayerSummary> _blocked = const [];
  List<MatchInvitationEntry> _invitations = const [];
  List<AppNotificationEntry> _notifications = const [];
  List<SocialPlayerSummary> _searchResults = const [];
  RealtimeChannel? _notifChannel;
  int _syncEpoch = 0;

  String? get userId => _userId;
  String get myFriendCode => _myFriendCode;
  bool get isLoading => _isLoading;
  String? get error => _error;

  List<FriendshipEntry> get friends =>
      _friendships.where((f) => f.status == 'accepted').toList();
  List<FriendshipEntry> get incomingRequests => _friendships
      .where((f) => f.status == 'pending' && f.addresseeId == _userId)
      .toList();
  List<FriendshipEntry> get outgoingRequests => _friendships
      .where((f) => f.status == 'pending' && f.requesterId == _userId)
      .toList();
  List<SocialPlayerSummary> get blockedUsers => List.unmodifiable(_blocked);
  Set<String> get blockedUserIds => {for (final b in _blocked) b.id};
  List<MatchInvitationEntry> get pendingInvitations =>
      _invitations.where((i) => !i.isExpired).toList();
  List<AppNotificationEntry> get notifications =>
      List.unmodifiable(_notifications);
  List<SocialPlayerSummary> get searchResults =>
      List.unmodifiable(_searchResults);
  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;

  Future<void> syncWithAccount({required String? userId}) async {
    if (userId == null) {
      _clear();
      return;
    }
    if (_userId == userId && _syncEpoch > 0) return;

    _userId = userId;
    final epoch = ++_syncEpoch;
    _subscribeRealtime(userId);
    await refreshAll(expectedEpoch: epoch);
  }

  void _subscribeRealtime(String userId) {
    if (!_enableRealtime) return;
    unawaited(_notifChannel?.unsubscribe());
    try {
      _notifChannel = SupabaseService.client
          .channel('social-$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (_) => unawaited(refreshAll()),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'match_invitations',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'receiver_id',
              value: userId,
            ),
            callback: (_) => unawaited(refreshAll()),
          )
          .subscribe();
    } catch (e) {
      debugPrint('[SocialProvider] Realtime skipped: $e');
    }
  }

  Future<void> refreshAll({int? expectedEpoch}) async {
    final uid = _userId;
    if (uid == null) return;
    final epoch = expectedEpoch ?? _syncEpoch;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _gateway.fetchMyFriendCode(uid),
        _gateway.fetchFriendships(uid),
        _gateway.fetchBlockedUsers(uid),
        _gateway.fetchPendingInvitations(uid),
        _gateway.fetchNotifications(uid),
      ]);
      if (epoch != _syncEpoch || _userId != uid) return;
      _myFriendCode = results[0] as String;
      _friendships = results[1] as List<FriendshipEntry>;
      _blocked = results[2] as List<SocialPlayerSummary>;
      _invitations = results[3] as List<MatchInvitationEntry>;
      _notifications = results[4] as List<AppNotificationEntry>;
      _error = null;
    } catch (e) {
      if (epoch != _syncEpoch) return;
      _error = e.toString();
    } finally {
      if (epoch == _syncEpoch) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> searchPlayers(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      _searchResults = const [];
      notifyListeners();
      return;
    }
    try {
      _searchResults = await _gateway.searchPlayers(trimmed);
      _error = null;
    } catch (e) {
      _error = e.toString();
    }
    notifyListeners();
  }

  Future<void> sendFriendRequest(String targetId) async {
    await _gateway.sendFriendRequest(targetId);
    await refreshAll();
  }

  Future<void> respondFriendRequest(String friendshipId, bool accept) async {
    await _gateway.respondFriendRequest(friendshipId, accept);
    await refreshAll();
  }

  Future<void> cancelFriendRequest(String friendshipId) async {
    await _gateway.cancelFriendRequest(friendshipId);
    await refreshAll();
  }

  Future<void> removeFriend(String friendId) async {
    await _gateway.removeFriend(friendId);
    await refreshAll();
  }

  Future<void> blockUser(String targetId) async {
    await _gateway.blockUser(targetId);
    await refreshAll();
  }

  Future<void> unblockUser(String targetId) async {
    await _gateway.unblockUser(targetId);
    await refreshAll();
  }

  Future<void> sendMatchInvitation(String receiverId, String matchId) async {
    await _gateway.sendMatchInvitation(receiverId, matchId);
  }

  Future<Map<String, dynamic>> respondMatchInvitation(
      String invitationId, bool accept) async {
    final res = await _gateway.respondMatchInvitation(invitationId, accept);
    await refreshAll();
    return res;
  }

  Future<void> markAllNotificationsRead() async {
    final uid = _userId;
    if (uid == null) return;
    await _gateway.markAllNotificationsRead(uid);
    _notifications = [
      for (final n in _notifications)
        AppNotificationEntry(
          id: n.id,
          type: n.type,
          titleKey: n.titleKey,
          bodyKey: n.bodyKey,
          payload: n.payload,
          isRead: true,
          createdAt: n.createdAt,
        ),
    ];
    notifyListeners();
  }

  void _clear() {
    ++_syncEpoch;
    _userId = null;
    _myFriendCode = 'CHK-?????';
    _friendships = const [];
    _blocked = const [];
    _invitations = const [];
    _notifications = const [];
    _searchResults = const [];
    _error = null;
    unawaited(_notifChannel?.unsubscribe());
    _notifChannel = null;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_notifChannel?.unsubscribe());
    super.dispose();
  }
}
