import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../multiplayer/presentation/providers/online_game_provider.dart';
import '../../data/social_provider.dart';

/// In-app Realtime notification center + direct match invitation responder.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  String _localizedTitle(BuildContext context, AppNotificationEntry n) {
    final l = context.l10n;
    switch (n.titleKey) {
      case 'notifFriendRequestTitle':
        return l.notifFriendRequestTitle;
      case 'notifFriendAcceptedTitle':
        return l.notifFriendAcceptedTitle;
      case 'notifMatchInviteTitle':
        return l.notifMatchInviteTitle;
      default:
        return n.titleKey;
    }
  }

  String _localizedBody(BuildContext context, AppNotificationEntry n) {
    final l = context.l10n;
    final name = n.payload['sender_name'] as String? ??
        n.payload['friend_name'] as String? ??
        'Joueur';
    switch (n.bodyKey) {
      case 'notifFriendRequestBody':
        return l.notifFriendRequestBody(name);
      case 'notifFriendAcceptedBody':
        return l.notifFriendAcceptedBody(name);
      case 'notifMatchInviteBody':
        final mode = n.payload['mode'] as String? ?? '1v1';
        final target = n.payload['target_score'] as int? ?? 21;
        return l.notifMatchInviteBody(name, mode, target);
      default:
        return n.bodyKey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final social = context.watch<SocialProvider>();
    final l = context.l10n;
    final isRed = theme.isRedTheme;
    final txt = theme.textColor;
    final sub = theme.secondaryTextColor;
    final cardBg = isRed ? AppColors.whiteOpacity(0.08) : Colors.white;
    final pushSvc = PushNotificationService();

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: isRed ? AppColors.primaryGradient : AppColors.whiteGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.arrow_back_ios, color: txt),
                    ),
                    const Icon(Icons.notifications_active_rounded,
                        color: AppColors.gold, size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.notificationsTitle,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: txt,
                        ),
                      ),
                    ),
                    if (social.unreadNotificationCount > 0)
                      TextButton(
                        onPressed: social.markAllNotificationsRead,
                        child: Text(l.notificationsMarkAllRead),
                      ),
                  ],
                ),
              ),
              if (!pushSvc.isBackgroundPushConfigured)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.goldOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.goldOpacity(0.3)),
                    ),
                    child: Text(
                      l.pushUnconfiguredNotice,
                      style: TextStyle(fontSize: 11, color: sub),
                    ),
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final inv in social.pendingInvitations)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.gold, width: 1.5),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.sports_esports,
                                color: AppColors.gold),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l.notifMatchInviteTitle,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: txt),
                                  ),
                                  Text(
                                    l.notifMatchInviteBody(
                                      inv.senderName,
                                      inv.mode,
                                      inv.targetScore,
                                    ),
                                    style: TextStyle(fontSize: 12, color: sub),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  social.respondMatchInvitation(inv.id, false),
                              child: Text(l.friendsDecline,
                                  style:
                                      const TextStyle(color: Colors.redAccent)),
                            ),
                            ElevatedButton(
                              onPressed: () async {
                                final res = await social.respondMatchInvitation(
                                    inv.id, true);
                                if (!context.mounted) return;
                                if (res['status'] == 'accepted') {
                                  final joined = await context
                                      .read<OnlineGameProvider>()
                                      .joinMatchById(inv.matchId);
                                  if (context.mounted && joined) {
                                    Navigator.pushReplacementNamed(
                                        context, '/online-game');
                                  }
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.gold,
                                foregroundColor: AppColors.darkRed,
                              ),
                              child: Text(l.friendsAccept),
                            ),
                          ],
                        ),
                      ),
                    if (social.notifications.isEmpty &&
                        social.pendingInvitations.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            l.notificationsEmpty,
                            style: TextStyle(color: sub),
                          ),
                        ),
                      ),
                    for (final n in social.notifications)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: n.isRead
                                ? theme.borderColor
                                : AppColors.goldOpacity(0.6),
                          ),
                        ),
                        child: ListTile(
                          leading: Icon(
                            n.isRead
                                ? Icons.notifications_none
                                : Icons.notifications_active,
                            color: n.isRead ? sub : AppColors.gold,
                          ),
                          title: Text(
                            _localizedTitle(context, n),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: txt,
                            ),
                          ),
                          subtitle: Text(
                            _localizedBody(context, n),
                            style: TextStyle(fontSize: 12, color: sub),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
