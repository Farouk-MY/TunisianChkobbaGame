# Final Product Implementation Audit — Baseline Inspection

**Date:** 2026-12-14  
**Repository:** `c:\Users\MSI\Desktop\DEV\TunisianChkobbaGame` (`https://github.com/Farouk-MY/TunisianChkobbaGame`)  
**Audited Baseline Commit:** `3518f5fc7757150f4a1b13306f4d8e37600e3edd` (`main`) + local uncommitted Phase A & Phase G0 changes  
**Toolchain Verified:** Flutter `3.50.1` • Dart `3.14.0` • Java `25.0.5.1` • Gradle `9.5.0` • AGP `9.3.1` • Kotlin `2.4.20`  
**Live Supabase Project:** `iomgniafrprrlggyqeec` (`Chkkoba`, `eu-west-1`, PostgreSQL `17.12.0.002`, `ACTIVE_HEALTHY`)

---

## 1. Existing Screens & Routes Inventory (`lib/main.dart`)

| Route / Class | File | Pre-Implementation Status | Key Verified Observations |
|---|---|---|---|
| `/` — `SplashPage` | `lib/features/splash/presentation/pages/splash_page.dart` | Partial / Web-unsafe | Uses `dart:io` `InternetAddress.lookup('google.com')` (breaks Web); partially localized in G0. |
| `/login` — `LoginPage` | `lib/features/auth/presentation/pages/login_page.dart` | Partial | Supports Google Sign-In & Guest entry cleanly; lacks Email/Password sign-in/sign-up sheet; error messages partially hardcoded French. |
| `/home` — `ChkobaHomePage` | `lib/features/home/presentation/pages/home_page.dart` | Partial | Localized in G0; lacks entry points to Wallet, Friends, Notifications, and dedicated Career Statistics. |
| Modal — `GameSetupDialog` | `lib/features/game/presentation/widgets/game_setup_dialog.dart` | Hardcoded French / 1v1 only | 2v2 disabled ("BIENTÔT"); hardcoded French UI labels; reads own ad-hoc `SharedPreferences` instead of scoped settings. |
| Pushed — `GameBoardPage` | `lib/features/game/presentation/pages/game_board_page.dart` | Partial | 1v1 offline + LiteRT AI + sound/voice works cleanly; hardcoded French labels; no expandable 5-category Live Score HUD; no animated mascot reaction overlay/picker; 2v2 table layout absent. |
| `/online-game` — `OnlineGamePage` | `lib/features/multiplayer/presentation/pages/online_game_page.dart` | Broken Security / Hardcoded French | Broadcasts unmasked deck; client host acts as authority; broken rematch; illegal timeout drop; no live 5-category sheet; no chat/reactions. |
| `/lobby` — `LobbyPage` | `lib/features/multiplayer/presentation/pages/lobby_page.dart` | Defective | Target score chips offer `[11, 16, 21]` (`16` crashes `InitializeGameUseCase`); no stake selector; no 2v2 mode; hardcoded French. |
| `/history` — `GameHistoryPage` | `lib/features/home/presentation/pages/game_history_page.dart` | Defective / Unscoped | Reads global unscoped `SharedPreferences` (`game_history`); empty state `"Jouer maintenant"` container has no `onTap`; hardcoded French. |
| `/leaderboard` — `LeaderboardPage` | `lib/features/leaderboard/presentation/pages/leaderboard_page.dart` | Crash Bug / Hardcoded French | Line 203 `index * 0.04` divides by zero / yields negative/NaN progress for `index >= 25`; no search/filter; hardcoded French. |
| `/profile` — `ProfilePage` | `lib/features/profile/presentation/pages/profile_page.dart` | Buggy / Incomplete | `initState` creates two `TextEditingController`s leaking the first; no `friend_code`; no career stats link; hardcoded French. |
| `/settings` — `SettingsPage` | `lib/features/settings/presentation/pages/settings_page.dart` | Partial | Language (`en`/`fr`/`aeb`), Theme, Volume/SFX/Haptics persist, while `_timerEnabled`, `_timerDuration`, `_defaultDifficulty` stay local widget state only. |
| `/rules` — `RulesPage` | `lib/features/game/presentation/pages/rules_page.dart` | Rule Errors / French-only | Wrongly states `Valet = 8, Dame = 9` (actual engine: `Q = 8, J = 9`), conflates `7♦` with `Bermila`, omits 2-pt lead rule. |
| `/tutorial` — `TutorialPage` | `lib/features/tutorial/presentation/pages/tutorial_page.dart` | Rule Errors / French-only | Wrongly states `Valet (8), Dame (9)`, Italian suits, `1 point d'avance` instead of 2-pt lead, French-only. |
| Missing Screens | — | Missing | `/statistics`, `/wallet`, `/friends`, `/notifications`, Live Score Expandable Sheet, Match Chat Drawer, Reaction Picker & 3D Animated Mascots. |

---

## 2. Core Architecture & Backend Audit

1. **Domain Rules Engine (`lib/features/game/domain/`):**
   - `Card` / `Deck`: 40-card French deck (`hearts`, `diamonds`, `clubs`, `spades`), values `A=1`, `2..7=face`, `Q(12)=8`, `J(11)=9`, `K(13)=10`.
   - `ValidateCaptureUseCase` / `CaptureValidator`: enforces mandatory capture, single-match priority, sum `>= 2` cards, no duplicates, hand/table ownership.
   - `CalculateScoreUseCase`: enforces `Carta`, `Dinari`, `7 de Dinari`, `Bermila` (7s with 6s tiebreak), `Chkobba`, and `2`-point lead requirement.
   - `Team` entity exists (`lib/features/game/domain/entities/team.dart`), **not** wired into `GameState`, `InitializeGameUseCase`, `PlayCardUseCase`, or `CalculateScoreUseCase`.
   - **Critical leak (`GameState.toMap` line 597):** `'deck': deck.map((c) => c.toMap()).toList()` broadcasts full deck card order even when `forPlayer != null`.
2. **AI Engine (`lib/features/ai/ai_engine/`):**
   - `assets/models/chkobba_ai_v1.tflite` (FP16 23,777-param MLP) + `LiteRtModelRunner` (`XNNPackDelegate`) + `ChkobbaFeatureEncoder` (`chkobba_feature_v1`, `160` floats) are implemented and tested.
   - `Easy`, `Medium`, `Hard`, `Expert` exist; `Hard`/`Expert` lack score-gap urgency, target-score clinch awareness, category saturation, public-only opponent modeling (`PublicMatchTracker`), and `AiPersonality` / `AIReactionPolicy` connections.
3. **Live Supabase State (`iomgniafrprrlggyqeec`):**
   - Existing live tables: `public.profiles` (currently 0 rows; has `gender`, lacks `preferred_locale` and `friend_code`), `public.matches` (0 rows).
   - Existing live policies allow clients to `UPDATE` their own `profiles` (`elo_rating`, `games_played`, `games_won`, etc.), `SELECT` any private waiting match room, and let any client directly mutate `matches` status/winner/scores without server validation.
   - Zero Edge Functions deployed; zero tables for wallets, coin ledger, escrows, friendships, blocks, match invitations, notifications, ephemeral chat, `match_player_views`, `match_private_state`, or `player_match_results` / `player_statistics`.
4. **Android Manifest & Assets:**
   - `android/app/src/main/AndroidManifest.xml` lacks `<uses-permission android:name="android.permission.INTERNET"/>`, uses `android:label="Chkkoba"`, and lacks `chkobba://` deep-link intent filter.
   - `assets/animations/reactions/` does not exist yet.
