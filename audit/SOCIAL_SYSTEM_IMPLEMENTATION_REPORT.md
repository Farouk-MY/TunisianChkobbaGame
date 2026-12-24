# Friends, Notifications & Ephemeral Match Chat Report

## 1. Friends & Blocks (`supabase/migrations/005_friends_invites_notifications_chat.sql`)
- Every registered profile receives a unique `friend_code` (`CHK-XXXXXX`).
- Actions backed by Postgres RPCs (`SET search_path = public`): `rpc_search_players`, `rpc_send_friend_request`, `rpc_respond_friend_request`, `rpc_cancel_friend_request`, `rpc_remove_friend`, `rpc_block_user`, `rpc_unblock_user`, `rpc_send_match_invitation`, `rpc_respond_match_invitation`.
- Blocked users cannot send friend requests, invitations, chat messages, or visible reactions.

## 2. In-App Realtime Notifications & Push Gateway Abstraction
- `SocialProvider` (`lib/features/social/data/social_provider.dart`) subscribes to Realtime inserts on `notifications` and `match_invitations` and exposes `unreadNotificationCount` on `ChkobaHomePage`.
- `NotificationsPage` (`/notifications`) displays localized notification titles/bodies and direct invitation Accept/Decline actions.
- Background FCM push (`lib/core/services/push_notification_service.dart` + `public.user_push_tokens`): `PushMessagingGateway` abstraction is implemented and wired to `main.dart`, currently bound to `UnconfiguredFcmPushGateway` with an explicit blocker notice (`Missing Firebase project config (android/app/google-services.json)`). No fake FCM token generation is present.

## 3. Ephemeral Match Chat
- Participant-only `public.match_chat_messages` RLS enforces active match participation and sender `<= 240` chars, filtering blocked senders via `public.user_blocks`.
- Messages are deleted automatically server-side inside `chkobba-engine` when a match finishes, forfeits, or cancels.
- Client UI: `MatchChatSheet` (`lib/features/multiplayer/presentation/widgets/match_chat_sheet.dart`) mounted on `OnlineGamePage`, honoring `AppSettingsProvider.chatMuted` and `SocialProvider.blockedUserIds`.
