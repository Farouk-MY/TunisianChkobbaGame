# Chkobba — Gameplay & UX Stabilization Implementation Report

**Date:** 2026-12-13  
**Project:** `chkobba_tn` (`c:\Users\MSI\Desktop\DEV\TunisianChkobbaGame`)  
**Companion Forensic Audit:** [GAMEPLAY_UX_STABILIZATION_AUDIT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/GAMEPLAY_UX_STABILIZATION_AUDIT.md)

---

## 1. Executive Summary

This stabilization sprint addressed the lifecycle, audio, authentication, setup UX, turn timer, card-dealing synchronization, continuous multi-card drag-and-drop capture, edge-to-edge responsiveness, and scoreboard/labeling defects identified during physical Android testing (`Redmi 25080RABDG`) while preserving:

- Phase 02A Chkobba domain rules (`CaptureValidator`, `ValidateCaptureUseCase`, `PlayCardUseCase`, `CalculateScoreUseCase`, `GameState`)
- Phase 02B custom on-device LiteRT neural AI (`assets/models/chkobba_ai_v1.tflite`, `XNNPackDelegate`)
- Android Java 25.0.5.1 / Flutter 3.50.1 / Gradle 9.5.0 / AGP 9.3.1 / KGP 2.4.20 toolchain

All code and test edits compile cleanly with **0 analyzer errors**, **0 analyzer warnings in touched/created files** (`85` total analyzer issues including `2` pre-existing warnings in untouched multiplayer files), and a passing Android debug APK build (`build\app\outputs\flutter-apk\app-debug.apk`, `49,8s`). Runtime unit/widget execution inside this sandbox remains blocked by the sandbox HTTP proxy returning `403` on loopback `127.0.0.1` (`flutter test`). On the physical Redmi device (`obof5hbqu8lrso5l`), the latest APK installed and launched cleanly (`pid 23928`) with zero startup exceptions or layout overflows (`[Audio] Ready ✓`, `[Audio] Music (AudioScene.lobby)`), while the full interactive 5-cycle gameplay/profiling walkthrough and unrestricted local `flutter test` execution remain required acceptance gates for the owner.

---

## 2. Game Session Termination, Audio Timeout & Rendering Diagnostics

### 2.1 Root Cause of Continuing Game Sessions After Exit

In the prior implementation, [GameProvider](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/providers/game_provider.dart) was registered as an app-scoped `ChangeNotifierProvider` inside [lib/main.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/main.dart), while [GameBoardPage](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/game_board_page.dart) separately managed `_turnTimer`, `_chkobbaTimer`, uncancelled `Future.delayed(1200ms)` AI triggers, and `CardDealingAnimation` uncancelled `Future.delayed(...)` audio/completion callbacks. Exiting back to the lobby popped the route without explicitly terminating the session, allowing timers, delayed AI execution, LiteRT inference callbacks, and game SFX to keep mutating state or emitting audio back in the lobby.

### 2.2 Timer, Async & AI Cancellation Mechanism (`endGameSession`)

Implemented an idempotent session lifecycle inside [GameProvider](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/providers/game_provider.dart) and wired it across [GameBoardPage](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/game_board_page.dart) and [lib/main.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/main.dart):

- **Explicit lifecycle enums & state:** `GameSessionPhase` (`idle`, `dealing`, `playing`, `roundEnd`, `gameEnd`, `terminated`) and `GameSessionEndReason` (`exit`, `backButton`, `routePop`, `gameOver`, `restart`, `disposed`).
- **Monotonic cancellation tokens:** Every session increments `_activeSessionId` and `_sessionEpoch`; every turn increments `_turnEpoch`; every AI request increments `_aiRequestToken`.
- **Idempotent `endGameSession({reason})`:**
  1. Advances `_sessionEpoch`, `_turnEpoch`, and `_aiRequestToken`, marks `_isSessionTerminated = true`, sets `_sessionPhase = GameSessionPhase.terminated`, and clears `_activeSessionId`.
  2. Cancels wall-clock `_turnTimer`, `_aiScheduleTimer`, and `_aiPacingTimer` / `_aiPacingCompleter`.
  3. Disposes session-owned `_aiPlayer` (releasing the LiteRT interpreter cleanly without disposing app-scoped `AudioService`, `AuthService`, `ProfileService`, or `ThemeProvider`).
  4. Stops game SFX (`stopGameSfx()` / `stopGameAudio()` / `enterLobby()` depending on exit reason).
  5. Every `await` boundary in `startQuickGameVsAI`, `_executeAiTurn`, `_applyMoveInternal`, and `completeDealing` validates `_isSessionTokenValid` / `_isValidAiExecutionToken` so late LiteRT results never resurrect an exited session or leak into a restarted session.
- **Structured `[GameSession]` diagnostics:** Logs `CREATED`, `DEALING_STARTED`, `GAMEPLAY_STARTED`, `AI_TURN_STARTED`, `TIMER_STARTED`, `EXIT_REQUESTED`, `AI_CANCELLED`, `TIMER_CANCELLED`, `AUDIO_STOPPED`, and `CLEANUP_COMPLETED` without sensitive card or auth data.
- **Route & system Back guards:** [GameBoardPage](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/game_board_page.dart) uses `PopScope(canPop: false, onPopInvokedWithResult: ...)` for hardware/gesture Android back, awaits `endGameSession` before popping on confirmation or `onHome`, and falls back safely in `dispose()` using a cached `_gameProvider` reference (`GameSessionEndReason.disposed`).
- **CardDealingAnimation & ChkobbaPopup timer cleanup:** Replaced all uncancelled `Future.delayed(...)` audio/completion calls with controller-tick listeners and cancellable `Timer` fields explicitly cancelled in `dispose()`.

### 2.3 Audio `card_place` 30s Timeout & Asset Root Cause

Inspection via `ffprobe` and [AudioService](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/audio_service.dart) uncovered three compounding causes behind `TimeoutException after 0:00:30.000000` and overlapping lobby/game music:

1. **Corrupt / mismatched media containers:** `assets/audio/chkkoba.mp3` was an MP4/AAC container (`ftypmp42`) misnamed `.mp3`, and `assets/audio/card_deal.mp3` was a `4.608s` multi-flick recording.
   - Re-encoded `assets/audio/chkkoba.mp3` to valid MP3 (`codec_name=mp3`, `duration=2.218667s`) and trimmed `assets/audio/card_deal.mp3` to a single crisp card flick (`codec_name=mp3`, `duration=0.440000s`). Originals were preserved outside version control in scratch backup (`scratch/audio_backup/`).
2. **Unserialized single-player contention:** Rebuilt [AudioService](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/audio_service.dart) with explicit `AudioScene` (`none`, `lobby`, `game`, `paused`), serialized `_musicEpoch` + `_musicQueue` transitions, and an injectable `AudioPlayerAdapter` (`AudioService.forTesting(...)`).
3. **Blocking/hanging SFX playback:** Replaced the single `_sfxPlayer` and uncancelled `Future.delayed(100ms, () => _musicPlayer.resume())` with a **3-slot round-robin SFX pool**, per-slot serialized queues, a **2-second bounded timeout** (`_sfxTimeout`), and `_sfxEpoch` / `gameOnly` gating (`stopGameSfx()`, `stopGameAudio()`, `enterLobby()`). App background/foreground events flow through `_AppLifecycleBridge` (`WidgetsBindingObserver`) in [lib/main.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/main.dart) to `AudioService.handleAppLifecycleState(...)` and `GameProvider.handleAppLifecycleState(...)`.

### 2.4 `BLASTBufferQueue` Backpressure, Edge-to-Edge Cutouts & GC Investigation

- **Rendering & cutout diagnostics:**
  - `HomePage` rendered fixed-width `450 + 280 + 200` horizontal-scroll columns inside `SafeArea`, clipping along the left camera cutout border (Image 5). `android/app/src/main/res/values/styles.xml` and `values-night/styles.xml` lacked `android:windowLayoutInDisplayCutoutMode`, and `main.dart` did not configure `SystemUiMode.edgeToEdge`.
  - Added `<item name="android:windowLayoutInDisplayCutoutMode" tools:targetApi="p">shortEdges</item>` in both Android style themes, enabled `SystemUiMode.edgeToEdge` in [lib/main.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/main.dart), made `ThemeProvider._updateSystemUI()` keep `systemNavigationBarColor: Colors.transparent`, moved full-bleed background gradients outside `SafeArea` in `HomePage` and `GameBoardPage`, and replaced fixed horizontal pixel widths with responsive `LayoutBuilder` constraints.
  - Added `RepaintBoundary` around animated layers (`LoginPage` background, `HomePage` background/CTA, `GameBoardPage` felt pattern & captured pile, `CardDealingAnimation` board overlay, `ChkobbaPopup`) and reduced `ChkobbaPopup` `BoxShadow` blur radius from `80`/`spreadRadius: 30` to `28`/`spreadRadius: 12` to reduce GPU offscreen blur backpressure under Vulkan Impeller.
- **Physical profiling limitation:** Because `adb devices -l` returned no connected Android device during final verification, Impeller/SurfaceView frame timings, `dumpsys gfxinfo`, DevTools Memory snapshots, and the **5-cycle Redmi runtime acceptance test** were **not** executed in this run and remain pending on physical hardware.

---

## 3. Summary of Feature & UX Changes Implemented

| Area | Key Changes | Modified / Added Files |
|---|---|---|
| **Google Sign-In & Profile Isolation** | Added `GoogleSignInGateway`, `SupabaseAuthGateway`, `GoogleAuthException` (`cancelled`, `developerConfig` for `ApiException: 10`, `missingToken`, `playServicesUnavailable`, `networkOrSupabase`, `alreadyInProgress`), concurrent sign-in guard, `signOut()` Google cleanup, non-secret logging; calm cancel UX & disabled-while-loading buttons on login; per-`userId` SharedPreferences namespace & stale fetch guard in `ProfileService`; user-switch `ProfileService` reload in `main.dart`. | [auth_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/auth_service.dart), [login_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/auth/presentation/pages/login_page.dart), [profile_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/profile_service.dart), [main.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/main.dart) |
| **Nouvelle Partie & Home Layout** | Replaced overflow-prone `IntrinsicHeight` sheet with responsive theme-reactive (`context.watch<ThemeProvider>()`) layout; exposed target scores `11 / 21 / 31`; added turn timer selector (`0s Sans / 30s / 45s / 60s`) in `GameConfig`; removed disabled `2 VS 2` teaser from `Nouvelle Partie` & `HomePage`; added AI tier descriptions; removed horizontal cutout overflow on `HomePage`. | [game_setup_dialog.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/game_setup_dialog.dart), [home_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/home/presentation/pages/home_page.dart) |
| **Wall-Clock Turn Timer & Endgame Accuracy** | Moved timer ownership into `GameProvider` (`_turnDeadline`, 1s display updates, `pauseTurnTimer()`, `resumeTurnTimer()`, `turnTimeoutSeconds == 0` infinity mode, legal timeout auto-play using `ValidateCaptureUseCase.getBestCapture()`); removed hardcoded `60` AI timer badge; updated `_showGameEndDialog` to use `gameState.winnerPlayerId == human.id`. | [game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/providers/game_provider.dart), [game_board_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/game_board_page.dart) |
| **Dealing Animation & Sync** | Replaced opaque gradient cover with translucent board-aligned `CardDealingAnimation` (`LayoutBuilder` coordinates, left-deck riffle -> table/hand reveal flip -> face-down AI badge); locked input, timer, and AI until `completeDealing()` clears `GameSessionPhase.dealing`; mid-round redeal preserves visible table cards and pauses turn timer cleanly. | [card_dealing_animation.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/card_dealing_animation.dart), [game_board_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/game_board_page.dart) |
| **Continuous Multi-Card Drag Capture & Board UX** | Updated `DraggableCardWidget` (`Draggable`, `onDragUpdateCard`, live `feedbackGlowColor`) and `GameBoardPage` pointer hit-testing over `_tableCardKeys` so dragging `7` over `3` then `4` selects `[3, 4]`, validates live via `GameProvider.canPlayWithSelection`, highlights valid/incomplete/illegal state, executes on drop, resets cleanly on cancel, and preserves tap-to-select fallback; Chkobba popup triggers strictly from `TurnOutcome.isChkobba`. | [draggable_card_widget.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/draggable_card_widget.dart), [game_board_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/game_board_page.dart), [chkobba_popup.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/chkobba_popup.dart) |
| **Card Labels, Themes & Scoreboard** | Added White & Red theme palettes to `GameBoardPage` and `RoundScoreBoard`; replaced Italian labels (`Fante`/`Cavallo`/`Re`, `Settebello`, hardcoded `VOUS`) with Tunisian court names (**`Kawel`** / **`Moujira`** / **`Ray`**) and custom portrait artwork (`assets/images/cards/{kawel,moujira,ray}.png`), `7 de Dinari`, actual player names, and official **Bermila (7s & 6s tie-break)** row. | [playing_card_widget.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/playing_card_widget.dart), [round_score_board.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/round_score_board.dart), [pubspec.yaml](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/pubspec.yaml) |
| **Chkobba & El Haya (`7♦`) Voice Celebrations** | Added `TurnOutcome.isElHaya` (on captures involving `7♦`, distinct from round-final-card Chkobba rule) and `CelebrationType` (`chkobba`, `elHaya` -> `EL HAYA ! 7♦`, `chkobbaAndElHaya` -> `CHKOBBA + HAYA!`); generated 4 replaceable temporary male/female MP3 clips (`chkobba_man.mp3`, `chkobba_woman.mp3`, `haya_man.mp3`, `haya_woman.mp3`), added `AudioService.setVoiceGender` / `playChkobba` / `playElHaya` / `playVoicePreview`, and synced `ProfileService.gender` <-> `AudioService`. | [audio_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/audio_service.dart), [game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/providers/game_provider.dart), [chkobba_popup.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/chkobba_popup.dart), [profile_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/profile/presentation/pages/profile_page.dart) |
| **Settings & In-Game Volume Controls** | Promoted `Audio & Voix` to the top of `SettingsPage` (responsive 2-column layout for `maxWidth >= 580`) with always-visible `Volume musique` & `Volume effets` sliders, real-time direct music volume updates (`_applyMusicVolumeDirect`), and `Voix Chkobba & El Haya` (`voice_male_chip`, `voice_female_chip`) preview selector; added in-game top-bar `audio_quick_controls_button` quick-control dialog in `GameBoardPage`. | [settings_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/settings/presentation/pages/settings_page.dart), [game_board_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/game_board_page.dart), [audio_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/audio_service.dart) |
| **Watermark-Free Tunisian App Icons** | Replaced the old `ChatGPT`-watermarked icon with a custom gold/crimson Tunisian Chkobba medallion (`assets/images/icon.png`, `1024x1024`) and regenerated all platform launcher assets (`android` `mdpi`..`xxxhdpi`, `ios` `AppIcon.appiconset`, `macos` `AppIcon.appiconset`, `web` icons/favicon, `windows` `app_icon.ico` `256x256`). | [icon.png](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/assets/images/icon.png), [ic_launcher.png](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png), [app_icon.ico](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/windows/runner/resources/app_icon.ico) |
| **Android Cutout Edge-to-Edge & Pre-Rotation Splash/Login** | Added `android:windowLayoutInDisplayCutoutMode="shortEdges"` and transparent `SystemChrome` navigation/status overlays; rebuilt `_buildContent` in `SplashPage` and `LoginPage` to stack vertically under transient portrait/narrow launch constraints (`maxWidth < 540`) and scale cleanly in landscape, eliminating the 67px `SplashPage` `RenderFlex` overflow on launch. | [styles.xml](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/app/src/main/res/values/styles.xml), [values-night/styles.xml](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/app/src/main/res/values-night/styles.xml), [theme_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/theme/theme_provider.dart), [splash_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/splash/presentation/pages/splash_page.dart), [login_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/auth/presentation/pages/login_page.dart) |

---

## 4. Tests Added

1. [test/core/services/audio_service_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/core/services/audio_service_test.dart) — Serialized `Lobby -> Game -> Lobby` scene transitions, game SFX suppression in lobby, bounded timeout recovery on a hung SFX slot across the 3-slot pool, volume/mute & lifecycle pause/resume behavior, and male/female Chkobba (`chkobba_man`/`chkobba_woman`) & El Haya (`haya_man`/`haya_woman`) voice routing.
2. [test/features/game/presentation/game_session_lifecycle_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/game/presentation/game_session_lifecycle_test.dart) — Dealing gate locking input/timer/AI, exit while LiteRT inference is held pending via `Completer` (anti-resurrection check), repeated idempotent `endGameSession`, wall-clock countdown/pause/resume/timeout mandatory capture, `turnTimeoutSeconds == 0` mode, and `playAgain` session isolation.
3. [test/core/services/auth_service_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/core/services/auth_service_test.dart) — Google token exchange & `signOut()`, user cancel classification, `ApiException: 10` mapping, missing token / Supabase error handling, duplicate concurrent tap guard, `ProfileService` user-id isolation against stale async refreshes, and `SettingsPage audio volume & voice controls` widget test.
4. [test/features/game/presentation/game_setup_screen_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/game/presentation/game_setup_screen_test.dart) — `11/21/31` scores, `0/30/45/60` timer presets, absence of unimplemented `2 VS 2`, difficulty descriptions, live Red/White theme toggle, zero-overflow checks (`640x360`, `844x390`, `1024x768`) for `GameSetupDialog` / `ChkobaHomePage`, and `SplashPage` pre-rotation portrait (`393.8x786.2`) + compact landscape checks.
5. [test/features/game/presentation/game_board_interaction_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/game/presentation/game_board_interaction_test.dart) — Continuous drag-and-drop `7 -> 3 -> 4` multi-card capture, `singleMatchPriority` enforcement on drag, cancel on drop outside table, `dealing -> playing` lock + route removal cleanup, Red/White multi-viewport board layout, `KAWEL`/`MOUJIRA`/`RAY` labels, El Haya (`7♦`) celebration & voice routing (`playedAssets`), and `RoundScoreBoard` (`7 de Dinari`, `Bermila`, real player names).

---

## 5. Verification Results Observed

| Check | Exact Command | Result in This Environment |
|---|---|---|
| **Static Analysis (Full `lib/ test/`)** | `C:\flutter\bin\flutter.bat analyze --no-pub lib/ test/` | **0 errors**, **0 warnings in all modified/created files** (`85` total issues: 2 pre-existing unused warnings in untouched [online_game_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/presentation/pages/online_game_page.dart#L767) and [online_game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/presentation/providers/online_game_provider.dart#L11), plus 83 SDK/style infos). |
| **Android Debug APK Build** | `C:\flutter\bin\flutter.bat build apk --debug --no-pub` | **Succeeded (exit code 0, `49,8s`)** — Built `build\app\outputs\flutter-apk\app-debug.apk`. |
| **Physical Redmi Device (`obof5hbqu8lrso5l`) Startup Check** | `adb -s obof5hbqu8lrso5l install -r build\app\outputs\flutter-apk\app-debug.apk` + monkey launcher + `logcat -d --pid=23928` | Installed & launched cleanly under Vulkan Impeller (`pid 23928`): zero startup exceptions or `RenderFlex` overflows, `supabase_flutter` init completed, `[Audio] Ready ✓`, `[Audio] Music (AudioScene.lobby) → audio/background_music2.mp3 ✓`. Interactive in-game testing & 5-cycle exit/memory profiling remain for manual verification. |
| **Previous Live Google Sign-In Verification (`obof5hbqu8lrso5l`)** | `logcat` after GCP OAuth reconfiguration | Verified Google Sign-In against Supabase (`[AuthService] Google auth success userId=1cc0ef08-7f7f-4650-8089-2807c2f25128`). |
| **Automated Test Execution** | `C:\flutter\bin\flutter.bat test --no-pub test/features/game/domain/ test/features/ai/ test/core/services/ test/features/game/presentation/` | **Blocked by sandbox environment** — `flutter_tester` failed before loading suites (`WebSocketException: Connection to 'http://127.0.0.1:...#' was not upgraded to websocket, HTTP status code: 403` observed on suites `1`–`12`; command canceled while proxy blocked remaining load). No assertion pass/fail results could be observed inside this sandbox. |

---

## 6. Owner Action Checklist (Custom Voice Replacement & Local Verification)

### A. Replacing the Temporary Voice Clips Later
Replace these 4 valid MP3 files in `assets/audio/` with your own recordings while keeping exact filenames:
- `assets/audio/chkobba_man.mp3` & `assets/audio/chkobba_woman.mp3`
- `assets/audio/haya_man.mp3` & `assets/audio/haya_woman.mp3`

*(Note: Google OAuth Web Client ID `247782621193-eogharpja51he66b7p4mur858351sh7c.apps.googleusercontent.com` is active in [auth_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/auth_service.dart#L209-L210) and verified on Redmi; keep release keystore SHA-1 registered in Google Cloud Console before publishing release builds.)*

### B. Required Local Test & 5-Cycle Redmi Device Verification
Run in your unrestricted local PowerShell (without sandbox `HTTP_PROXY` blocking `127.0.0.1`):
```powershell
C:\flutter\bin\flutter.bat test --no-pub test/features/game/domain/ test/features/ai/ test/core/services/ test/features/game/presentation/
```
On the already-installed app on Redmi (`obof5hbqu8lrso5l`, or via `C:\flutter\bin\flutter.bat run -d obof5hbqu8lrso5l`):
1. Confirm the new launcher icon appears cleanly on the home screen.
2. Adjust **Volume musique** & **Voix Chkobba & El Haya** (`Homme` / `Femme`) in **Paramètres** and via the in-game audio icon, then capture a table-clearing **Chkobba** and **`7♦` (El Haya)** and verify court cards (**Kawel**, **Moujira**, **Ray**).
3. Execute 5 consecutive cycles (**Lobby -> Guest Offline Match -> Play Turns -> Exit/Back -> Lobby -> Start New Match**) and verify:
   - `[GameSession] EXIT_REQUESTED` & `CLEANUP_COMPLETED` appear with zero subsequent game events or SFX for the terminated `sessionId`.
   - Zero `card_place` 30s `TimeoutException` logs.
   - No edge cutout black border on `LoginPage`, `HomePage`, or `GameBoardPage` (both Red and White themes).
   - Check `adb shell dumpsys gfxinfo com.example.chkobba_tn` / DevTools Memory & Performance tabs to confirm `BLASTBufferQueue` / heap retention remain stable across repeated entries and exits.
