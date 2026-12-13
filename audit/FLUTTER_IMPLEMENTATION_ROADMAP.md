# Flutter Implementation Roadmap — Tunisian Chkobba Game

**Date:** 2026-12-04  
**Baseline Reference:** [PROJECT_DISCOVERY_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PROJECT_DISCOVERY_REPORT.md)  
**Target Stack:** Flutter `3.44.8` / Dart `3.12.2` / `provider` / Supabase (Flame optional only at Milestone 02E per [FLAME_TECHNICAL_ASSESSMENT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/FLAME_TECHNICAL_ASSESSMENT.md))

---

## 1. Confirmed Findings Coverage Matrix (`CHK-001` through `CHK-034`)

Every confirmed finding from the Phase 01 audit is assigned to a primary milestone:

| Milestone | Title | Assigned CHK IDs |
|---|---|---|
| **02A** | Core rules, state integrity, and automated domain tests | `CHK-004`, `CHK-005`, `CHK-006`, `CHK-023` *(policy isolation)*, `CHK-008` *(domain target-score validation)*, `CHK-033` *(domain tests)* |
| **02B** | AI legality, strategy, and difficulty balancing | `CHK-007`, `CHK-022`, `CHK-033` *(AI tests)* |
| **02C** | Offline gameplay UX, card interactions, and accurate scoreboard | `CHK-011`, `CHK-012` *(offline Chkobba)*, `CHK-013`, `CHK-017` *(offline auto-play)*, `CHK-021`, `CHK-029` *(offline theme & redeal)*, `CHK-034` *(setup target 31, scoreboard labels, AI timer display)* |
| **02D** | Complete 2v2 team gameplay | `CHK-018` |
| **02E** | Animation, visual polish, optional Flame integration, audio, and haptics | `CHK-012` *(celebration polish)*, `CHK-026`, `CHK-027` *(assets/icon art)*, `CHK-029` *(deal/play/capture animations)* |
| **02F** | Supabase security, schema compatibility, and authoritative online multiplayer | `CHK-001`, `CHK-002`, `CHK-003`, `CHK-008` *(Lobby 16 removal)*, `CHK-009`, `CHK-012` *(online Chkobba)*, `CHK-014`, `CHK-015`, `CHK-016`, `CHK-017` *(online auto-play)*, `CHK-020`, `CHK-024`, `CHK-034` *(online labels/guest dialog wait)* |
| **02G** | Profiles, history, settings, localization, and account lifecycle | `CHK-019`, `CHK-025`, `CHK-028`, `CHK-031`, `CHK-032` |
| **02H** | Platform configuration, performance, final testing, and release readiness | `CHK-010`, `CHK-027` *(platform store icons)*, `CHK-030`, `CHK-033` *(widget/integration tests & analyzer cleanup)* |

---

## 2. Detailed Milestone Specifications

### Milestone 02A — Core Rules, State Integrity, and Automated Domain Tests *(Completed & Verified Locally)*

- **Status:** **Complete** (`flutter test --no-pub test/features/game/domain/` — 29 tests passed locally per owner confirmation; `flutter analyze --no-pub lib/features/game/domain/ test/features/game/domain/` — `No issues found!`; documented in [PHASE_02A_IMPLEMENTATION_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PHASE_02A_IMPLEMENTATION_REPORT.md)).
- **Related CHK IDs:** `CHK-004`, `CHK-005`, `CHK-006`, `CHK-008` (domain validation), `CHK-023` (starter policy isolation), `CHK-033` (domain test suite)
- **Dependencies:** None (foundational milestone)
- **Expected Implementation:**
  - Establish an isolated pure-Dart unit test suite under `test/features/game/domain/` requiring zero Supabase initialization or UI pump.
  - Centralize capture discovery and legality validation in `CaptureValidator` / `ValidateCaptureUseCase` so `findPossibleCaptures()` and `isValidCapture()` share one single source of truth: enforce mandatory capture, enforce `singleMatchPriority` (suppress sum combinations whenever single matches exist), require `>= 2` cards for sum captures, reject duplicate selected cards, verify table membership, and verify active hand membership.
  - Fix `GameState.copyWith()` using a sentinel pattern (plus explicit clear flags) so `lastCapturerPlayerId` and `winnerPlayerId` can be cleared to `null`; fix `Player.resetForNewRound()` / `GameState.startNewRound()` stale `isCurrentTurn` state.
  - Fix `GameState.dealNextRound()` / `isFinalMove` so only the actual final move of a round (`deck.isEmpty` and only 1 total card remaining in players' hands) suppresses Chkobba points, centralized under a documented provisional policy.
  - Isolate the round-starter decision (`RoundStarterPolicy` / helper) keeping index `0` provisionally until owner confirmation.
  - Harden `GameState.playCard()` and `GameState.endRound()` against invalid/out-of-phase moves, phantom card duplication, and double end-of-round collection.
  - Verify `CalculateScoreUseCase` (Carta, Dinari, 7♦, Bermila 7s→6s tie-break, Chkobba, 2-pt lead victory) and `[11, 21, 31]` target score restriction.
- **Files / Subsystems Affected:**
  - `lib/features/game/domain/entities/capture.dart`
  - `lib/features/game/domain/entities/game_state.dart`
  - `lib/features/game/domain/entities/player.dart`
  - `lib/features/game/domain/usecases/validate_capture_usecase.dart`
  - `lib/features/game/domain/usecases/play_card_usecase.dart`
  - `test/features/game/domain/*_test.dart`
- **Acceptance Criteria:**
  - No illegal drop or sum-over-single-match capture passes `isValidCapture`, `createCapture`, `PlayCardUseCase.execute`, or `GameState.playCard`.
  - Rejected moves leave original `GameState` completely immutable/unchanged.
  - `startNewRound()` clears `lastCapturerPlayerId`, `winnerPlayerId`, `captureHistory`, and stale `isCurrentTurn`.
  - Only the actual last card played in the round is exempt from Chkobba; sweeps earlier in the final deal count.
  - All 5 scoring categories, ties, Bermila 7s/6s tie-breaks, and 2-pt lead rules are verified by deterministic tests.
  - `flutter analyze --no-pub` introduces 0 new warnings or errors.
- **Required Automated Tests:**
  - `card_and_deck_test.dart` (40 unique cards, values Q=8/J=9/K=10, serialization)
  - `capture_validation_test.dart` (single, sum, mandatory capture, single-match priority, duplicates, off-table, out-of-hand, agreement between `findPossibleCaptures` and `isValidCapture`)
  - `game_state_lifecycle_test.dart` (`copyWith` null-clearing, `dealInitialCards`, `dealNextRound`, `isFinalMove` only on last card, `endRound` single-collection, card conservation across full 40-card round, `startNewRound`, rejected-move immutability)
  - `calculate_score_test.dart` (Carta, Dinari, 7♦, Bermila, 6s tie-break, full tie, Chkobba, 2-pt lead victory, target score `[11, 21, 31]` & `16` rejection)
- **Known Risks:**
  - Local sandbox test runner WebSocket 403 (`127.0.0.1` routed through `http_proxy`) may block `flutter test` execution in this environment until run in an unrestricted local Flutter shell or CI runner.

---

### Milestone 02B — AI Legality, Strategy, and Custom On-Device LiteRT Model *(Code & `flutter_litert` Integration Complete; Pending Runtime & Device Verification Outside Sandbox)*

- **Status:** **Implementation Complete — Pending Runtime & Physical Verification Outside Sandbox** — See [PHASE_02B_RESEARCH_AND_ARCHITECTURE.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PHASE_02B_RESEARCH_AND_ARCHITECTURE.md) and [PHASE_02B_IMPLEMENTATION_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PHASE_02B_IMPLEMENTATION_REPORT.md).
  - **Completed & Verified Statically / in Python:**
    - Python training pipeline (`ai_training/`): `chkobba_feature_v1` (160 observable-only float32 dims), 2-ply observable Teacher + Stage-2 self-play refinement (`23,777` params Keras MLP), `7` passing `pytest` rules/TFLite/golden checks, FP32 (`97,580 B`) / FP16 (`51,256 B`, selected) / INT8 (`32,200 B`) export & XNNPACK evaluation (`0` illegal moves across `>150,000` benchmark turns; `LiteRT_Medium` 54.0% / `LiteRT_Hard` 63.0% vs HeuristicBaseline across 200 symmetric 21-pt matches).
    - Bundled `.tflite` asset at `assets/models/chkobba_ai_v1.tflite` (`pubspec.yaml` updated) + `golden_vectors_v1.json` + `flutter_litert: ^4.3.0` resolved locally via `flutter pub get --offline`.
    - Native Flutter LiteRT integration & AI refactor (`CHK-007`, `CHK-022`, `CHK-033`): `AiLegalMoveGenerator`, `ChkobbaFeatureEncoder`, `ChkobbaModelRunner` / `TfliteAssetVerifier`, concrete `LiteRtModelRunner` + platform sessions (`litert_session.dart`, `litert_session_native.dart`, `litert_session_web.dart` using `XNNPackDelegate` + `[1,160]->[1,1]` float32 schema validation), `AiTacticalEvaluator`, `AIPlayer` (Easy / Medium / Hard / Expert), `GameProvider` single-load/dispose wiring, `lib/main.dart` factory injection, and 4 Dart AI test files passing `flutter analyze --no-pub` (`No issues found!`).
  - **Remaining Verification Outside Sandbox (Required Before Marking 02B Complete):**
    - Execute `flutter test --no-pub test/features/game/domain/ test/features/ai/` in an unrestricted local shell without `HTTP_PROXY` intercepting loopback `127.0.0.1` (sandbox blocks `flutter_tester` WebSocket startup with HTTP 403).
    - Run `flutter build apk --debug` using JDK 17/21 (host Java `25.0.5.1` breaks Gradle 8.14 Kotlin DSL compilation; `flutter doctor -v` also notes missing `cmdline-tools`) and verify live `litert_xnnpack` execution & latency on physical Android hardware (`adb devices` had 0 connected devices).
- **Related CHK IDs:** `CHK-007`, `CHK-022`, `CHK-033` (AI tests)
- **Dependencies:** `02A`
- **Files / Subsystems Affected:**
  - `ai_training/**`, `assets/models/chkobba_ai_v1.tflite`, `pubspec.yaml`, `lib/main.dart`
  - `lib/features/ai/ai_engine/{ai_legal_move_generator,chkobba_feature_encoder,chkobba_model_runner,litert_model_runner,litert_session,litert_session_native,litert_session_web,ai_tactical_evaluator,ai_player}.dart`
  - `lib/features/game/presentation/providers/game_provider.dart`
  - `test/features/ai/{feature_encoder_and_golden_test,model_lifecycle_and_asset_test,ai_decision_and_difficulty_test,litert_runtime_integration_test}.dart`, `test/features/ai/fixtures/golden_vectors_v1.json`

---

### Milestone 02C — Offline Gameplay UX, Card Interactions, and Accurate Scoreboard *(Stabilization Sprint Code Complete; Local Tests & Physical Verification Pending)*

- **Status Update (2026-12-13 — Gameplay & UX Stabilization Sprint + Custom Art/Voice Pass):** Core 02C UX & lifecycle stabilization implemented and verified via static analysis (`0` errors, `0` warnings in modified files), Android debug build (`flutter build apk --debug --no-pub`, `49,8s`), and Redmi `obof5hbqu8lrso5l` APK launch (`pid 23928`, zero startup exceptions/overflows, plus earlier live Google Sign-In verification). Completed items: session termination & anti-resurrection (`endGameSession`, `PopScope`), `AudioService` scenes & 3-slot bounded SFX pool (`card_deal.mp3`/`chkkoba.mp3` repaired), Google Sign-In handling (`247782621193-...`) + `ProfileService` userId cache isolation & gender-to-voice sync, overflow-free theme-reactive `Nouvelle Partie` (`11/21/31` + `0/30/45/60s` timer), wall-clock timer, synchronized `CardDealingAnimation` + `dealing` gate, continuous multi-card drag-and-drop capture (`7 = 3 + 4`), Red/White board & scoreboard themes, custom Tunisian royal artwork (`Kawel`/`Moujira`/`Ray`), `El Haya` (`7♦`) + `Chkobba` celebrations with replaceable male/female MP3 clips, `Volume musique` settings + in-game quick audio dialog, **Bermila**, `windowLayoutInDisplayCutoutMode=shortEdges`, and watermark-free app icons across all platforms. Remaining before closing 02C: `RulesPage` / `TutorialPage` rules text alignment (Q=8, J=9), unrestricted local `flutter test` execution outside sandbox proxy 403, and interactive 5-cycle Redmi (`25080RABDG`) gameplay & memory verification ([GAMEPLAY_UX_STABILIZATION_IMPLEMENTATION_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/GAMEPLAY_UX_STABILIZATION_IMPLEMENTATION_REPORT.md)).
- **Related CHK IDs:** `CHK-011`, `CHK-012` (offline Chkobba), `CHK-013`, `CHK-017` (offline auto-play), `CHK-021`, `CHK-029` (theme & redeal fix), `CHK-034` (target score 31, labels, timer display)
- **Dependencies:** `02A`, `02B`
- **Expected Implementation:**
  - Introduce structured turn outcome events in `GameProvider` (`TurnResult`: played card, capture, `isChkobba`, round-end `RoundScores`, error feedback) so `GameBoardPage` never guesses Chkobba or SFX from `tableCards.isEmpty`.
  - Replace immediate silent tap-to-auto-play UX with intuitive selection/confirmation: show legal capture highlights, allow explicit selection among multiple sum combinations (or multiple equal-value single matches), and display clear validation feedback on illegal selection instead of swallowing `StateError`.
  - Fix `GameBoardPage._showGameEndDialog` to check `gameState.winnerPlayerId == human.id` (instead of `human.score >= targetScore`).
  - Fix `GameBoardPage._autoPlayCard` to use `ValidateCaptureUseCase.getBestCapture` (respecting mandatory capture) and clear stale UI selection.
  - Fix `GameBoardPage` & `CardDealingAnimation` so mid-round redeals only animate dealt hand cards (not `tableCards`), honor `ThemeProvider` (Red/White), and show accurate AI turn state instead of stale timer numbers.
  - Add **Bermila** row to `RoundScoreBoard`, display actual player names, pass round-level winner status for round headers, remove Italian labels (`Settebello`, `Fante`, `Cavallo`, `Re`) in favor of consistent Tunisian/French names, fix `RulesPage` & `TutorialPage` (Q=8, J=9, French suits, Bermila vs 7♦, 2-pt lead), and enable `31` in `GameSetupDialog`.
- **Files / Subsystems Affected:**
  - `lib/features/game/presentation/providers/game_provider.dart`
  - `lib/features/game/presentation/pages/game_board_page.dart`
  - `lib/features/game/presentation/pages/rules_page.dart`
  - `lib/features/tutorial/presentation/pages/tutorial_page.dart`
  - `lib/features/game/presentation/widgets/{round_score_board.dart,game_setup_dialog.dart,playing_card_widget.dart,draggable_card_widget.dart,card_dealing_animation.dart,game_end_dialog.dart}`
- **Acceptance Criteria:**
  - Human can inspect and choose between multiple valid sum captures before confirming play; invalid capture attempts show feedback and keep card in hand without false SFX.
  - Chkobba popup fires **iff** authoritative `Capture.isChkobba == true`.
  - `RoundScoreBoard` breaks down all 5 scoring categories (Cartes, Dinari, 7♦, Bermila, Chkobba) whose sum equals awarded round points.
  - `GameBoardPage` respects both Red and White themes; `RulesPage` and `TutorialPage` match the rules spec 100%.
- **Required Automated Tests:**
  - `game_provider_test.dart` (turn flow, error handling, Chkobba event accuracy, auto-play legality, `winnerPlayerId` alignment)
  - Widget tests for `RoundScoreBoard` (5 categories rendered) and `GameSetupDialog` (`11`, `21`, `31`).
- **Known Risks:** Consolidating `GameEndDialog` vs `RoundScoreBoard(isGameEnd: true)` requires deciding whether to merge the fireworks celebration into `RoundScoreBoard` or restore `GameEndDialog`.

---

### Milestone 02D — Complete 2v2 Team Gameplay

- **Related CHK IDs:** `CHK-018`
- **Dependencies:** `02A`, `02B`, `02C`
- **Expected Implementation:**
  - Integrate `Team` (`team.dart`) as a first-class concept inside `GameState` (2 teams of 2 players in 4P; optionally uniform 2-team representation or explicit `isTeamMode`).
  - Update `InitializeGameUseCase` to support 4-player alternating seating (`Team A P0 → Team B P1 → Team A P2 → Team B P3`).
  - Update `CalculateScoreUseCase` to aggregate captured cards, diamonds, 7♦, 7s/6s (Bermila), and Chkobbas at the **Team** level when `teams.isNotEmpty`.
  - Update `AIPlayer` for 2v2 partner awareness (avoid overriding/spoiling partner setups when possible; score team piles).
  - Build 4-player table layout (bottom human, top partner, left/right opponents) in `GameBoardPage` and enable `2 VS 2` in `GameSetupDialog` and `HomePage`.
- **Files / Subsystems Affected:**
  - `lib/features/game/domain/entities/{team.dart,game_state.dart}`
  - `lib/features/game/domain/usecases/{initialize_game_usecase.dart,play_card_usecase.dart,calculate_score_usecase.dart}`
  - `lib/features/ai/ai_engine/ai_player.dart`
  - `lib/features/game/presentation/{pages/game_board_page.dart,providers/game_provider.dart,widgets/game_setup_dialog.dart,widgets/round_score_board.dart}`
  - `lib/features/home/presentation/pages/home_page.dart`
- **Acceptance Criteria:**
  - Full 40-card 2v2 matches (16 initial cards + 2 redeals of 12) play from setup to target-score victory (`>= targetScore` with 2-pt team lead).
  - Partner captures pool into team score breakdown; `isFinalMove` applies only to the 12th move of the final deal.
- **Required Automated Tests:**
  - `team_gameplay_test.dart` (4P dealing counts `24 → 12 → 0`, alternating turn order, combined team Bermila/Carta/Dinari scoring, 2v2 full-match simulation).
- **Known Risks:** Landscape tablet/phone screen real estate for 4 hands + table cards requires careful responsive sizing.

---

### Milestone 02E — Animation, Visual Polish, Optional Flame Integration, Audio, and Haptics

- **Related CHK IDs:** `CHK-012` (celebration VFX), `CHK-026`, `CHK-027` (app/card visual assets), `CHK-029` (deal/play/capture animations)
- **Dependencies:** `02C`, `02D`
- **Expected Implementation:**
  - *(Completed ahead of 02E during 2026-12-11/13 stabilization: 3-slot `AudioService` SFX pool, `AudioScene` serialization, `WidgetsBindingObserver` pause/resume, repaired `chkkoba.mp3`/`card_deal.mp3`, male/female Chkobba & El Haya temporary voice clips + selector, `SettingsPage` + in-game `Volume musique` controls, `Kawel`/`Moujira`/`Ray` card artwork, and watermark-free app icons across Android/iOS/macOS/Web/Windows. Remaining for 02E: smooth hand->table & capture card flight animations, shuffle/error SFX, and owner final voice recordings / audio license audit.)*
  - Implement event-driven board animations: smooth card flight from hand → table, capture sweep from table → player/team capture pile, smooth card flip, opponent move reveals, and round-end remaining-card sweep; evaluate native Flutter vs board-scoped Flame `GameWidget` per [FLAME_TECHNICAL_ASSESSMENT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/FLAME_TECHNICAL_ASSESSMENT.md).
  - Add remaining missing SFX (shuffle, timer tick, combo select, round tally, error buzz), replace temporary synthesized male/female voice clips with owner-supplied voice assets, and document audio licenses.
- **Files / Subsystems Affected:**
  - `lib/core/services/audio_service.dart`
  - `lib/features/game/presentation/widgets/{card_dealing_animation.dart,playing_card_widget.dart,chkobba_popup.dart}`
  - `lib/features/game/presentation/pages/game_board_page.dart`
  - `assets/audio/*`, `assets/images/*`, `pubspec.yaml` (if Flame or image assets added)
- **Acceptance Criteria:**
  - No dropped SFX during transitions; `ffprobe` confirms all `.mp3` assets have genuine MP3 streams; music pauses on app background.
  - Card deal, play, capture, and round-end sweeps animate smoothly without hardcoded pixel overflows on small landscape phones.
- **Required Automated Tests:**
  - `audio_service_test.dart` (mocked player verification for throttling per sound type, pause/resume state, volume/mute persistence)
  - Board animation smoke/golden tests.
- **Known Risks:** Asset licensing audit / voice asset creation requires owner-supplied or royalty-free verified assets.

---

### Milestone 02F — Supabase Security, Schema Compatibility, and Authoritative Online Multiplayer

- **Related CHK IDs:** `CHK-001`, `CHK-002`, `CHK-003`, `CHK-008` (Lobby 16), `CHK-009`, `CHK-012` (online Chkobba), `CHK-014`, `CHK-015`, `CHK-016`, `CHK-017` (online auto-play), `CHK-020`, `CHK-024`, `CHK-034` (online UI polish)
- **Dependencies:** `02A`, `02C`, `02D`
- **Expected Implementation:**
  - **Schema & RLS Migration (`supabase/migrations/002_...sql`):**
    - Reconcile `profiles.gender` and `matches` participant metadata (or join against `profiles` view).
    - Fix RLS: allow joining `waiting` matches (`guest_id IS NULL` via RPC `join_match_by_code` / `quick_match`), allow host `DELETE` on `waiting` matches (or transition to `'cancelled'`), forbid public scraping of private match codes, and **revoke direct client `UPDATE` of `elo_rating`/`games_played`/`games_won`/`total_chkobbas`/`highest_score` on `profiles`**.
  - **Server-Authoritative Match Execution (Supabase Edge Functions + Postgres RPC + Private/Broadcast Projection):**
    - Move deck shuffle, dealing, move validation (sharing rules spec), scoring, turn timeouts, disconnect forfeit, and ELO updates to server/Edge Functions.
    - Never transmit `deck` or opponent hands to clients (`forPlayer` projection strictly masks hidden cards and omits `deck`).
    - Add monotonic move `sequence_number` / `version`, optimistic rollback/resync snapshot fetch on rejection or reconnect, handshake ready-check eliminating the waiting-room race (`CHK-015`), and unified rematch protocol (`rematch_host` / `rematch_guest` / `parent_match_id` migrating both players to the new match channel).
  - **Client Fixes:**
    - Remove `16` from `LobbyPage` (use `[11, 21, 31]`), fix `LeaderboardPage` stagger animation division-by-zero at `index >= 25` and query `leaderboard` view with pagination, handle `GameEvent.chkobba`, reset `_opponentForfeited` and call `leaveGame()` on exit, externalize Supabase URL/anonKey & Google `webClientId` via `--dart-define`.
- **Files / Subsystems Affected:**
  - `supabase/migrations/*`, `supabase/functions/*`
  - `lib/core/constants/supabase_constants.dart`
  - `lib/features/multiplayer/**`
  - `lib/features/leaderboard/presentation/pages/leaderboard_page.dart`
- **Acceptance Criteria:**
  - Modified client cannot see deck order, see opponent hand, submit illegal captures, self-edit ELO, or spoof match winner.
  - Guest join, host cancel, disconnect forfeit, reconnect snapshot recovery, and bidirectional rematch succeed end-to-end.
  - `LeaderboardPage` renders >50 entries without errors.
- **Required Automated Tests:**
  - `online_game_provider_test.dart` (optimistic rollback, sequence ordering, rematch handshake, disconnect forfeit, Chkobba event handling, mandatory auto-play)
  - Supabase SQL/RLS verification tests & Edge Function unit/integration tests.
- **Known Risks:** Live Supabase project may already contain manual dashboard modifications outside `001_initial_schema.sql`; must inspect/reconcile live schema before applying migrations.

---

### Milestone 02G — Profiles, History, Settings, Localization, and Account Lifecycle

- **Related CHK IDs:** `CHK-019`, `CHK-025`, `CHK-028`, `CHK-031`, `CHK-032`
- **Dependencies:** `02C`, `02F`
- **Expected Implementation:**
  - Consolidate `AuthService` and `ProfileService` into a single source of truth; scope all `SharedPreferences` profile and history keys by `userId`; reload profile reliably on account switch in `main.dart`.
  - Unify `GameHistoryService` for both offline and online matches (local per-user cache + Supabase `matches` history sync); wire `GameHistoryPage` empty-state `"Jouer maintenant"` button.
  - Persist and wire `SettingsPage` `_timerEnabled`, `_timerDuration`, and `_defaultDifficulty` to `GameBoardPage` and `GameSetupDialog`; align timeout constants.
  - Add `flutter_localizations` + `intl` with `.arb` localization bundles for **Arabic (`ar` with RTL `Directionality`)**, **French (`fr`)**, and **English (`en`)**, plus runtime language switcher in `SettingsPage`.
  - Add Email/Password UI & guest-to-account upgrade flow; wire or cleanly remove unused `share_plus` (room invite share) & `app_links` (`chkobba://` deep link invite); fix `ProfilePage` `TextEditingController` leak and `LobbyPage` stale `_mode`; delete obsolete `analyze_output.txt` / unused dead widgets after verification.
- **Files / Subsystems Affected:**
  - `lib/main.dart`, `lib/l10n/*`, `lib/core/services/{auth_service.dart,profile_service.dart,game_history_service.dart}`
  - `lib/features/{auth,home,profile,settings,multiplayer}/**`
- **Acceptance Criteria:**
  - Switching accounts on one device isolates profile cache and local history completely.
  - Changing timer enabled/duration or default difficulty in `SettingsPage` persists across restarts and takes effect in offline games.
  - Full UI renders cleanly in Arabic (RTL), French, and English without overflow or untranslated mixed Italian strings.
- **Required Automated Tests:**
  - `profile_isolation_test.dart`, `settings_persistence_test.dart`, `history_sync_test.dart`, RTL localization widget tests (`ar`, `fr`, `en`).
- **Known Risks:** Landscape layout widgets with tight widths may overflow when strings lengthen or flip RTL.

---

### Milestone 02H — Platform Configuration, Performance, Final Testing, and Release Readiness

- **Related CHK IDs:** `CHK-010`, `CHK-027` (store/platform icons), `CHK-030`, `CHK-033` (full regression suite & analyzer zero-warning baseline)
- **Dependencies:** `02E`, `02F`, `02G`
- **Expected Implementation:**
  - **Android & Multi-Platform Branding:** Add `android.permission.INTERNET` to `main/AndroidManifest.xml`, fix `android:label="Chkobba"`, configure unique production `applicationId` + release keystore signing, and deep-link intent filter (`chkobba://`). *(Note: watermark-free bespoke app icons across Android/iOS/macOS/Web/Windows and live debug Google Sign-In SHA-1/OAuth config are already complete.)*
  - **iOS / macOS / Web / Desktop:** Align bundle IDs & orientations, configure iOS `CFBundleURLTypes` / `GIDClientID`, add `com.apple.security.network.client` to macOS entitlements, replace `SplashPage` `dart:io` `InternetAddress.lookup` with web-safe connectivity check, update `web/index.html` & `web/manifest.json` branding, replace all stock Flutter app icons with bespoke Chkobba icons.
  - Resolve all remaining `flutter analyze` infos/warnings (including deprecated `withOpacity`, `Matrix4.translate`, `Switch.activeColor`).
  - Fix `test/widget_test.dart` with proper mocked/testable service injection and establish CI workflow running `flutter analyze` and full `flutter test` suite + release APK/AAB dry-run build.
- **Files / Subsystems Affected:**
  - `android/**`, `ios/**`, `macos/**`, `web/**`, `windows/**`, `linux/**`, `lib/**`, `test/**`
- **Acceptance Criteria:**
  - `flutter analyze --no-pub` reports **0 errors, 0 warnings, 0 infos**.
  - Complete unit + widget + integration test suite passes cleanly on CI and local runner.
  - Release Android APK/AAB connects to Supabase, signs in with Google/Guest, and completes offline & online matches on physical devices.
- **Required Automated Tests:**
  - Fixed `test/widget_test.dart`, full CI matrix (`flutter analyze`, `flutter test`, `flutter build apk --release`).
- **Known Risks:** iOS signing/TestFlight requires macOS + Apple Developer credentials; external Google OAuth & Supabase production config require owner dashboard access.
