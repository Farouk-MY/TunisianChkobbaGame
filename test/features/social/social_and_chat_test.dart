import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/services/push_notification_service.dart';
import 'package:chkobba_tn/features/multiplayer/presentation/widgets/match_chat_sheet.dart';
import 'package:chkobba_tn/features/social/data/social_provider.dart';

class _FakeSocialGateway implements SocialGateway {
  String myCode = 'CHK-48291A';
  List<FriendshipEntry> friendships = [
    const FriendshipEntry(
      id: 'f1',
      requesterId: 'me',
      addresseeId: 'friend_1',
      status: 'accepted',
      peer: SocialPlayerSummary(
        id: 'friend_1',
        displayName: 'Yasmine',
        friendCode: 'CHK-111222',
        eloRating: 1210,
      ),
    ),
    const FriendshipEntry(
      id: 'f2',
      requesterId: 'req_2',
      addresseeId: 'me',
      status: 'pending',
      peer: SocialPlayerSummary(
        id: 'req_2',
        displayName: 'Bilel',
        friendCode: 'CHK-333444',
      ),
    ),
  ];

  List<SocialPlayerSummary> blocked = [
    const SocialPlayerSummary(
      id: 'blocked_9',
      displayName: 'Spammer',
      friendCode: 'CHK-999999',
    ),
  ];

  List<AppNotificationEntry> notifs = [
    AppNotificationEntry(
      id: 'n1',
      type: 'friend_request',
      titleKey: 'notifFriendRequestTitle',
      bodyKey: 'notifFriendRequestBody',
      payload: const {'sender_name': 'Bilel'},
      isRead: false,
      createdAt: DateTime(2026, 12, 14),
    ),
  ];

  @override
  Future<String> fetchMyFriendCode(String userId) async => myCode;

  @override
  Future<List<SocialPlayerSummary>> searchPlayers(String query) async => const [
        SocialPlayerSummary(
          id: 'u_search',
          displayName: 'Amine',
          friendCode: 'CHK-555666',
        ),
      ];

  @override
  Future<List<FriendshipEntry>> fetchFriendships(String userId) async =>
      friendships;

  @override
  Future<List<SocialPlayerSummary>> fetchBlockedUsers(String userId) async =>
      blocked;

  @override
  Future<List<MatchInvitationEntry>> fetchPendingInvitations(
          String userId) async =>
      const [];

  @override
  Future<List<AppNotificationEntry>> fetchNotifications(String userId) async =>
      notifs;

  @override
  Future<void> sendFriendRequest(String targetId) async {}

  @override
  Future<void> respondFriendRequest(String friendshipId, bool accept) async {
    friendships = [
      for (final f in friendships)
        if (f.id == friendshipId && accept)
          FriendshipEntry(
            id: f.id,
            requesterId: f.requesterId,
            addresseeId: f.addresseeId,
            status: 'accepted',
            peer: f.peer,
          )
        else if (f.id != friendshipId)
          f,
    ];
  }

  @override
  Future<void> cancelFriendRequest(String friendshipId) async {}

  @override
  Future<void> removeFriend(String friendId) async {}

  @override
  Future<void> blockUser(String targetId) async {}

  @override
  Future<void> unblockUser(String targetId) async {
    blocked = blocked.where((b) => b.id != targetId).toList();
  }

  @override
  Future<void> sendMatchInvitation(String receiverId, String matchId) async {}

  @override
  Future<Map<String, dynamic>> respondMatchInvitation(
          String invitationId, bool accept) async =>
      {'accepted': accept, 'match_id': 'm_1'};

  @override
  Future<void> markAllNotificationsRead(String userId) async {
    notifs = [
      for (final n in notifs)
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
  }
}

void main() {
  group(
      'SocialProvider, Notifications, Push Blocker & Ephemeral Chat Filtering',
      () {
    test(
        'SocialProvider separates friends, incoming requests, blocked IDs, and unread count',
        () async {
      final gateway = _FakeSocialGateway();
      final social = SocialProvider(gateway: gateway, enableRealtime: false);

      await social.syncWithAccount(userId: 'me');
      expect(social.myFriendCode, 'CHK-48291A');
      expect(social.friends.length, 1);
      expect(social.incomingRequests.length, 1);
      expect(social.blockedUserIds, contains('blocked_9'));
      expect(social.unreadNotificationCount, 1);

      await social.respondFriendRequest('f2', true);
      expect(social.friends.length, 2);
      expect(social.incomingRequests, isEmpty);

      await social.markAllNotificationsRead();
      expect(social.unreadNotificationCount, 0);

      await social.syncWithAccount(userId: null);
      expect(social.friends, isEmpty);
      expect(social.blockedUserIds, isEmpty);
      social.dispose();
    });

    test('PushNotificationService reports missing Firebase config honestly',
        () {
      final push = PushNotificationService();
      expect(push.isBackgroundPushConfigured, isFalse);
      expect(push.configurationBlockerReason, contains('google-services.json'));
    });

    test(
        'EphemeralChatMessage parses payload cleanly for non-blocked participants',
        () {
      final msg = EphemeralChatMessage.fromMap({
        'id': 'c1',
        'sender_id': 'friend_1',
        'sender_name': 'Yasmine',
        'content': 'Chkobba sa7bi!',
        'created_at': '2026-12-14T12:00:00Z',
      });
      expect(msg.senderId, 'friend_1');
      expect(msg.content.length, lessThanOrEqualTo(240));
    });
  });
}
