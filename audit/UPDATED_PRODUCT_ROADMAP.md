# Updated Product Roadmap — Tunisian Chkobba

| Area | Current Status | Notes |
|---|---|---|
| Core Chkobba Rules Engine (`1v1` & `2v2`) | Implemented & Verified (Pure-Dart VM + Analyzer + Python) | 40 cards, `Q=8/J=9/K=10`, single-match priority, sum captures, `Carta`/`Dinari`/`El Haya`/`Bermila`/`Chkobba`, 2-pt lead |
| On-Device AI (`Easy`, `Medium`, `Hard`, `Expert`) + `chkobba_ai_v1.tflite` | Implemented & Analyzed; TFLite golden tests pass in Python (`pytest`) | `PublicMatchTracker`, 2v2 feature pooling, `AiPersonality`, exact 1v1 endgame solver |
| 3-Language Localization (`en`, `fr`, `aeb` RTL) | Implemented & Verified (`gen-l10n`, 296 ARB keys) | All user-facing screens localized; instant `LocaleProvider` switching |
| Persistent Account-Scoped Career Stats & History | Implemented & Analyzed | `StatisticsService` + `StatisticsPage` + `player_match_results` / `player_statistics` |
| Live Score HUD & Expandable Score Sheet | Implemented & Analyzed | Mounted on offline `GameBoardPage` and online `OnlineGamePage` |
| 3D Animated Mascot Reactions (`King` / `Queen`) | Implemented & Asset-Verified (12 WebP files, 24 frames each) | `AIReactionPolicy`, cooldown/rate-limit, Realtime broadcast |
| Server-Authoritative Online Multiplayer (`1v1` & `2v2`) | Implemented & Deployed (`chkobba-engine` + Migrations `002..008`) | Hidden deck/hand masking, `state_version` locking, client rollback, ephemeral chat |
| Virtual Coin Economy (`100` starter, `+20` daily, stakes) | Implemented & Deployed (Migrations `004`, `007`, `WalletPage`) | Non-cashable server-authoritative wallet + ledger |
| Friends, Blocks, Invites & In-App Realtime Notifications | Implemented & Deployed (`SocialProvider`, `FriendsPage`, `NotificationsPage`) | Friend codes, search, requests, direct match invites |
| Background FCM Push Notifications | Blocked by External Config | `PushMessagingGateway` + `user_push_tokens` ready; requires `android/app/google-services.json` |
| Google Sign-In on Android | Code Complete; External Setup Required | Requires active Google Cloud Android OAuth client SHA-1 matching signing keystore |
| Flutter Widget Runner (`flutter test`) in Sandbox | Environment Blocked (`HTTP 403` loopback WebSocket proxy) | Pure-Dart VM checks + Python pytest + `flutter analyze` executed and verified |
| Physical Device Launch Verification | Pending Device Reconnect | `adb devices -l` showed no attached device at build check time |
