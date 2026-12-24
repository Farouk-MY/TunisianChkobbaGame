# Localization Coverage Matrix — Tunisian Chkobba

**Locales Supported:**
- English (`en`) — LTR
- French (`fr`) — LTR
- Tunisian Derja (`aeb`) — Arabic script, RTL (`AppDirectionalityPolicy.textDirectionFor`)

**ARB Key Count:** 296 keys across `lib/l10n/app_en.arb`, `lib/l10n/app_fr.arb`, and `lib/l10n/app_aeb.arb`, verified matching placeholders and zero missing keys via `C:\flutter\bin\flutter.bat gen-l10n` and Dart verification.

| Screen / Component | File | Status | Notes |
|---|---|---|---|
| `SplashPage` | `lib/features/splash/presentation/pages/splash_page.dart` | Localized | Uses `l10n.brandName`, `traditionalGameBadge`, `loading*`; web-safe Supabase ping replaces `dart:io` lookup |
| `LoginPage` | `lib/features/auth/presentation/pages/login_page.dart` | Localized | Google Sign-In, Email/Password modal sign-in/sign-up, Guest CTA, auth error mapping |
| `ChkobaHomePage` | `lib/features/home/presentation/pages/home_page.dart` | Localized | Game mode tiles, stats summary, Wallet pill, Friends/Notifications icons, quick actions |
| `SettingsPage` | `lib/features/settings/presentation/pages/settings_page.dart` | Localized | Instant `LocaleProvider` switching (`en`/`fr`/`aeb`), audio/voice, gameplay, personality, mascot, motion, chat mute, guest upgrade |
| `ProfilePage` | `lib/features/profile/presentation/pages/profile_page.dart` | Localized | Display name edit, voice gender, `friend_code` LTR copy card, link to `/statistics`, logout |
| `StatisticsPage` | `lib/features/profile/presentation/pages/statistics_page.dart` | Localized | Mode/AI filters, streaks, 5-category point totals, pagination |
| `GameHistoryPage` | `lib/features/home/presentation/pages/game_history_page.dart` | Localized | Account-scoped `StatisticsService` records, empty-state CTA, pagination |
| `LeaderboardPage` | `lib/features/leaderboard/presentation/pages/leaderboard_page.dart` | Localized | Search filter by nickname / `friend_code`, stats badges, `Me` tag |
| `RulesPage` | `lib/features/game/presentation/pages/rules_page.dart` | Localized | Corrected Chkobba rules (`Q=8, J=9, K=10`, French suits, `Bermila`, 2-pt lead) |
| `TutorialPage` | `lib/features/tutorial/presentation/pages/tutorial_page.dart` | Localized | Interactive 5-step guide built dynamically from `AppLocalizations` |
| `GameSetupDialog` | `lib/features/game/presentation/widgets/game_setup_dialog.dart` | Localized | `1v1` & `2v2` mode toggle, `[11, 21, 31]` targets, `[Off, 30s, 45s, 60s]`, 4 AI tiers |
| `GameBoardPage` | `lib/features/game/presentation/pages/game_board_page.dart` | Localized | Turn indicator, `LiveScoreHud`, reaction picker, exit dialog, quick audio controls |
| `LiveScoreHud` & `ExpandableScoreSheet` | `lib/features/game/presentation/widgets/live_score_hud.dart` | Localized | All 5 categories, confirmed vs provisional breakdown, round history |
| `RoundScoreBoard` & `GameEndDialog` | `lib/features/game/presentation/widgets/round_score_board.dart`, `game_end_dialog.dart` | Localized | 1v1 and 2v2 team totals, actions (`Continue`, `Play Again`, `Home`) |
| `LobbyPage` & `_WaitingRoomInline` | `lib/features/multiplayer/presentation/pages/lobby_page.dart` | Localized | `1v1`/`2v2`, targets `[11, 21, 31]`, stakes `[0, 10, 25, 50, 100]`, match code |
| `OnlineGamePage` | `lib/features/multiplayer/presentation/pages/online_game_page.dart` | Localized | Turn badge, `LiveScoreHud`, reactions, chat button, reconnect/forfeit dialogs |
| `WalletPage` | `lib/features/wallet/presentation/pages/wallet_page.dart` | Localized | Virtual-coin non-cashable notice, total/available/escrow, daily claim, ledger |
| `FriendsPage` | `lib/features/social/presentation/pages/friends_page.dart` | Localized | Friend code copy (`LtrProtectedText`), search, requests, blocks, match invite |
| `NotificationsPage` | `lib/features/social/presentation/pages/notifications_page.dart` | Localized | Realtime friend/invite alerts + honest FCM `google-services.json` status banner |
| `MatchChatSheet` | `lib/features/multiplayer/presentation/widgets/match_chat_sheet.dart` | Localized | 240-char input, mute state notice, ephemeral notice |
| `ReactionPickerSheet` & `ReactionOverlayBubble` | `lib/features/reactions/presentation/widgets/reaction_widgets.dart` | Localized | 6 mascot reaction labels (`celebration`, `surprise`, `thinking`, `respect`, `applause`, `disappointed`) + cooldown hint |
