# Tunisian Chkobba Game — Complete Project Discovery, Forensic Audit & Unity Migration Report

**Audit Date:** 2026-12-04  
**Repository:** `https://github.com/Farouk-MY/TunisianChkobbaGame.git`  
**Audited Workspace:** `c:\Users\MSI\Desktop\DEV\TunisianChkobbaGame`  
**Audited Commit (`HEAD`):** `3ad578703888d134464b5c532a48745ecc508426` (`main`, `2026-04-10 11:04:49 +0100`, `"third commit"`)  
**Audit Scope:** Discovery and forensic audit only (no source edits, refactors, fixes, dependency installs, or Unity scaffolding performed).

---

## 1. Executive Summary

The repository contains **Chkobba TN** (`chkobba_tn`), an unfinished Flutter/Dart 2-player mobile/cross-platform Chkobba card game using `provider`, `shared_preferences`, `audioplayers`, `supabase_flutter`, and `google_sign_in`, plus five historical planning PDFs (`plan/`) and one Supabase SQL migration (`supabase/migrations/001_initial_schema.sql`).

### Actual State vs. Intended Vision

| Dimension | Intended Final Vision | Current Implementation State | Gap Assessment |
|---|---|---|---|
| **Game Engine** | Authentic 2P & 4P (2v2) Tunisian Chkobba engine | Pure Dart domain models exist for 2P offline & online, but `isValidCapture` omits mandatory capture & single-match priority, `isFinalMove` flags an entire deal, `copyWith` cannot clear `lastCapturerPlayerId`, and `Team` is unused | **Partial / Defective** |
| **Game Rules Fidelity** | Authentic Tunisian rules (Q=8, J=9, K=10; 5 scoring categories incl. Bermila) | `GameConstants` and `CalculateScoreUseCase` implement Q=8/J=9/K=10 and 5 categories, but `RulesPage` & `TutorialPage` swap Jack/Queen, conflate 7♦ with Bermila, and `RoundScoreBoard` hides Bermila | **Inconsistent** |
| **Card Interactions & Feel** | Smooth drag/tap, multi-option capture choice, collection/sweep animations | Tap & drag immediately execute via `GameBoardPage` / `OnlineGamePage` with silent auto-pick if table selection is empty, no explicit capture-combo chooser, no card-collection flight, false Chkobba popups | **Basic / Buggy** |
| **AI Opponents** | Challenging difficulty tiers with legal strategic play | 4 tiers (`easy`, `medium`, `hard`, `expert`): `easy` violates mandatory capture 70% of the time; `medium` violates single-match priority; `_findAllCaptures` hardcodes `isFinalMove: false`; `expert` drop sign is inverted | **Rule-Breaking / Shallow** |
| **Audio & Haptics** | Reliable music, multi-SFX mixing, voice lines, lifecycle pause/resume | `AudioService` loads 9 tracks/SFX (1 misnamed AAC `.mp3`), drops non-Chkobba SFX within 180 ms on a single player, ignores `gender` voice selection, lacks app pause/resume handling | **Partially Working** |
| **Online Multiplayer** | Authoritative, cheat-resistant matchmaking, sync, reconnection, rematch | Host-authoritative Realtime Broadcast leaks `deck` to guests, skips guest rollback, breaks rematch in 3 independent places, lacks real disconnect forfeit, auto-plays illegally | **Broken / Insecure** |
| **Backend & Schema** | Cohesive Supabase auth, matches, stats, ELO, leaderboard | `001_initial_schema.sql` lacks `gender` on `profiles` and `host_name`/`guest_name`/avatars on `matches`; RLS blocks guest joins, match deletes, and opponent ELO updates while letting users edit their own ELO | **Incompatible / Vulnerable** |
| **Profiles, History & Settings** | Persistent synced accounts, full history, working game settings | `ProfileService` & `AuthService` duplicate profile logic without user-scoped cache; `GameHistoryService` is local-only & offline-only; 3 gameplay settings in `SettingsPage` are non-persisted UI state | **Disconnected** |
| **Localization & Accessibility** | Strong Tunisian identity + Arabic (RTL), French, English | Hardcoded French UI mixed with English constants and Italian card terms (`Fante`, `Cavallo`, `Re`, `Settebello`); zero `l10n`/ARB/RTL support | **Missing** |
| **Testing & Release Readiness** | Comprehensive rules/AI/MP tests & store-ready platform builds | 1 broken smoke test (`widget_test.dart`, 0 rules/AI/MP tests); Android release lacks `INTERNET` permission, uses debug signing & `com.example` ID; macOS entitlements lack network client; default Flutter icons used | **Not Release-Ready** |

---

## 2. Repository Snapshot

### 2.1 Git State

- **Workspace Root:** `c:\Users\MSI\Desktop\DEV\TunisianChkobbaGame`
- **Remote (`origin`):** `https://github.com/Farouk-MY/TunisianChkobbaGame.git` (fetch & push)
- **Active Branch:** `main` tracking `origin/main`
- **Remote Verification (`git ls-remote origin`):** `HEAD` and `refs/heads/main` both point to `3ad578703888d134464b5c532a48745ecc508426`. No remote-only branches or tags exist.
- **Commit History (3 commits):**

| Commit SHA | Date | Author | Message | Scope |
|---|---|---|---|---|
| `3ad578703888d134464b5c532a48745ecc508426` | `2026-04-10 11:04:49 +0100` | `MSI <faroukmessai221@gmai.com>` | `third commit` | Added Supabase integration, auth/profile services, online multiplayer (`lobby`, `online_game_page`, `online_game_provider`, services), `leaderboard_page.dart`, `profile_page.dart`, `supabase/migrations/001_initial_schema.sql` (27 files changed, +5785/-158) |
| `3f286ef8d374784a0848758739d6d1b8792b847a` | `2026-02-22 23:50:37 +0100` | `MSI <faroukmessai221@gmai.com>` | `second commit` | Added `chkkoba.mp3`, `icon.png`, `game_history_page.dart`, `tutorial_page.dart`; refactored audio/dealing/setup/scoreboard; deleted 7 earlier game widgets (`chkobba_celebration`, `player_info_widget`, `round_end_dialog`, `score_display_widget`, `table_area_widget`, `team_score_widget`, `turn_timer_widget`) (25 files changed, +3870/-3256) |
| `83ee10e0fb3e3a2718412cfb7d3e324f197fc5a4` | `2026-02-20 21:24:30 +0100` | `MSI <faroukmessai221@gmai.com>` | `First commit` | Initial Flutter project, platform folders, planning PDFs, `create_folders.sh`, core constants/theme/audio/history, domain entities/usecases, AI engine, offline game UI (185 files, +16819) |

### 2.2 Uncommitted & Ignored State

- **Uncommitted Tracked Modifications (`8` files):**
  1. `pubspec.lock`: 3 transitive dependency bumps (`matcher` `0.12.18` → `0.12.19`, `meta` `1.17.0` → `1.18.0`, `test_api` `0.7.9` → `0.7.11`).
  2. `linux/flutter/generated_plugin_registrant.cc` — CRLF/LF line-ending diff only (`git diff --ignore-cr-at-eol` is empty).
  3. `linux/flutter/generated_plugin_registrant.h` — CRLF/LF line-ending diff only.
  4. `linux/flutter/generated_plugins.cmake` — CRLF/LF line-ending diff only.
  5. `macos/Flutter/GeneratedPluginRegistrant.swift` — CRLF/LF line-ending diff only.
  6. `windows/flutter/generated_plugin_registrant.cc` — CRLF/LF line-ending diff only.
  7. `windows/flutter/generated_plugin_registrant.h` — CRLF/LF line-ending diff only.
  8. `windows/flutter/generated_plugins.cmake` — CRLF/LF line-ending diff only.
- **Untracked Non-Ignored Files:** None (prior to creating `audit/PROJECT_DISCOVERY_REPORT.md`).
- **Ignored Workspace Files (`17` files + plugin symlinks under `linux/flutter/ephemeral/.plugin_symlinks` and `windows/flutter/ephemeral/.plugin_symlinks`):**
  - `.dart_tool/dartpad/web_plugin_registrant.dart`, `.dart_tool/package_config.json`, `.dart_tool/package_graph.json`, `.dart_tool/version`
  - `.flutter-plugins-dependencies`
  - `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java`, `android/local.properties`
  - `ios/Flutter/Generated.xcconfig`, `ios/Flutter/flutter_export_environment.sh`, `ios/Flutter/ephemeral/{flutter_lldb_helper.py,flutter_lldbinit,flutter_native_integration.env}`, `ios/Runner/GeneratedPluginRegistrant.{h,m}`
  - `macos/Flutter/ephemeral/{Flutter-Generated.xcconfig,flutter_export_environment.sh,flutter_native_integration.env}`

### 2.3 Technology Stack & Project Roots

- **Project Roots:** Single Flutter application root (`pubspec.yaml`) with standard Flutter platform host folders (`android/`, `ios/`, `linux/`, `macos/`, `web/`, `windows/`). No Unity project exists anywhere in the repository.
- **Installed Local Toolchain:** Flutter `3.44.8` (`stable`), Dart `3.12.2` (`windows_x64`), Android SDK at `C:\Users\MSI\AppData\Local\Android\Sdk` (`adb.exe`), `javac.exe`, `ffprobe.exe`, `ffmpeg.exe`, Python 3 (`fitz`/`pypdf`/`pdfplumber`). `Unity` / `UnityHub` were not found on `PATH`.
- **Repository File Counts:** `212` non-`.git` workspace files (`195` Git-tracked, `17` Git-ignored); `49` project `.dart` files across `lib/` (48) and `test/` (1) totaling **17,083 lines of Dart code**.

---

## 3. Complete Folder and File Inventory

### 3.1 Summary by Directory

| Directory | Workspace Files | Tracked Files | Ignored Files | Category / Role | Inspection Status |
|---|---:|---:|---:|---|---|
| `(root)` | 9 | 8 | 1 | Build manifests, docs, lint rules, structure script, metadata | All read (except `.flutter-plugins-dependencies` JSON inspected via inventory) |
| `.dart_tool/` | 4 | 0 | 4 | Flutter/Pub generated package metadata | Categorized as generated |
| `.vscode/` | 1 | 1 | 0 | IDE Java build configuration hint | Read in full |
| `lib/` | 48 | 48 | 0 | Original Dart application source (`17,065` LOC) | **All 48 files read in full** |
| `test/` | 1 | 1 | 0 | Flutter widget test (`18` LOC) | **Read in full** |
| `supabase/` | 1 | 1 | 0 | PostgreSQL + RLS + Realtime schema migration | **Read in full** |
| `plan/` | 5 | 5 | 0 | Owner planning PDFs (24 pages total) | **All 24 pages extracted & read in full** |
| `assets/` | 10 | 10 | 0 | 9 audio assets + 1 image asset (`11.20` MB total) | Metadata probed (`ffprobe`/PNG header) + `icon.png` visually inspected |
| `android/` | 21 | 19 | 2 | Android host Gradle/Kotlin/Manifest/Res boilerplate + app config | Key configs read; icons visually checked |
| `ios/` | 46 | 39 | 7 | iOS Xcode project, Info.plist, AppDelegate, generated & default icons | Key configs read; icon visually checked |
| `web/` | 7 | 7 | 0 | Flutter Web template (`index.html`, `manifest.json`, default icons) | Key configs read; icon visually checked |
| `macos/` | 31 | 28 | 3 | macOS Xcode project, entitlements, Info.plist, boilerplate | Key configs read |
| `windows/` | 18 | 18 | 0 | Windows Win32/C++ runner, RC metadata, CMake boilerplate | Key configs read |
| `linux/` | 10 | 10 | 0 | Linux GTK/C++ runner, CMake boilerplate | Key configs read |
| **Total** | **212** | **195** | **17** | — | Complete |

### 3.2 Root-Level Files Inspection

| File | Purpose | Status & Assessment |
|---|---|---|
| [README.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/README.md) | Default `flutter create` boilerplate + owner note (L19) referencing `plan/` PDFs and `create_folders.sh` | Accurate as owner intent pointer; contains no build/setup docs |
| [pubspec.yaml](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/pubspec.yaml) | Package manifest (`chkobba_tn`, `1.0.0+1`, SDK `>=3.0.0 <4.0.0`) | Incomplete/inaccurate: declares unused `share_plus` & `app_links`; omits `assets/images/` while `assets/images/icon.png` exists on disk |
| [pubspec.lock](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/pubspec.lock) | Resolved package lockfile (SDK floor in lockfile `dart >=3.10.3`, `flutter >=3.38.4`) | Has uncommitted transitive bumps (`matcher`, `meta`, `test_api`) |
| [analysis_options.yaml](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/analysis_options.yaml) | Includes `package:flutter_lints/flutter.yaml` with no custom rules enabled | Stock template; currently yields 96 analyzer issues |
| [.gitignore](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/.gitignore) | Standard Flutter `.gitignore` (`.vscode/` commented out) | Causes `.vscode/settings.json` to be tracked |
| [.metadata](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/.metadata) | Flutter migrate revision tracker (`f6ff1529...`) | Standard generated metadata |
| [create_folders.sh](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/create_folders.sh) | Bash script intended to scaffold Clean Architecture folders under `lib/` | **Obsolete / Diverged** (see §4.2) |
| [analyze_output.txt](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/analyze_output.txt) | Committed failure output of `dart analyze --format=plain` (`"plain" is not an allowed value`) | **Unused / Junk artifact** from First commit |
| [.vscode/settings.json](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/.vscode/settings.json) | `java.configuration.updateBuildConfiguration: "interactive"` | IDE preference accidentally committed |
| [.flutter-plugins-dependencies](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/.flutter-plugins-dependencies) | Generated Flutter plugin map (ignored) | Generated artifact |

### 3.3 Complete Application Source Inventory (`lib/` & `test/`)

| Category | File | LOC | Status & Role |
|---|---|---:|---|
| **Entry** | [lib/main.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/main.dart) | 132 | Locks landscape orientation, initializes Supabase, wires 5 Providers & 11 named routes |
| **Core Constants** | [app_colors.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/constants/app_colors.dart) | 81 | Tunisian red/gold/white palette & gradients (uses deprecated `withOpacity`) |
| | [app_dimensions.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/constants/app_dimensions.dart) | 53 | Spacing/card size constants (mostly bypassed by magic numbers in widgets) |
| | [app_durations.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/constants/app_durations.dart) | 26 | Standard animation durations (only used in Splash) |
| | [app_strings.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/constants/app_strings.dart) | 38 | French splash/login strings & Unicode suit glyphs |
| | [game_constants.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/constants/game_constants.dart) | 283 | Deck, rank/value mapping (Q=8, J=9, K=10), rules flags, AI tiers, timing (`turnTimeout=60`) |
| | [supabase_constants.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/constants/supabase_constants.dart) | 28 | Hardcoded Supabase URL & anonKey, `turnTimeoutSeconds=30`, `deepLinkScheme='chkobba'` |
| **Core Services** | [audio_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/audio_service.dart) | 307 | Singleton dual-player (`_musicPlayer`, `_sfxPlayer`) audio + haptics + prefs persistence |
| | [auth_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/auth_service.dart) | 337 | Supabase Auth (Anonymous, Email/Pass, Google Sign-In) + duplicated profile cache |
| | [game_history_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/game_history_service.dart) | 187 | Local `SharedPreferences` offline match history (max 50) & aggregate stats |
| | [profile_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/profile_service.dart) | 176 | Dual-layer profile cache over unscoped `SharedPreferences` & Supabase `profiles` |
| | [supabase_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/supabase_service.dart) | 52 | Static wrapper around `Supabase.instance.client` with PKCE auth flow |
| **Core Theme** | [app_theme.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/theme/app_theme.dart) | 70 | Material 3 Red (dark) & White (light) themes |
| | [theme_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/theme/theme_provider.dart) | 88 | Persisted Red/White theme toggle & helper colors |
| **Game Domain** | [card.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/entities/card.dart) | 230 | `Card` Equatable entity + `Deck` generator/shuffler/helpers |
| | [capture.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/entities/capture.dart) | 345 | `Capture`, `CaptureType`, and `CaptureValidator` recursive subset-sum finder |
| | [player.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/entities/player.dart) | 326 | `Player` (`human`, `ai`, `online`), hand, captured pile, Chkobbas, score, serialization |
| | [team.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/entities/team.dart) | 139 | **Unused** 2v2 `Team` entity |
| | [game_state.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/entities/game_state.dart) | 515 | Complete `GameState` machine, dealing, turn progression, `toMap`/`fromMap` |
| | [game_repository.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/repositories/game_repository.dart) | 20 | **Unused** abstract save/load repository interface (0 implementations) |
| | [initialize_game_usecase.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/usecases/initialize_game_usecase.dart) | 102 | Validates players & target score, creates state, deals initial cards |
| | [validate_capture_usecase.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/usecases/validate_capture_usecase.dart) | 171 | Finds single/sum captures, builds `Capture`, validates selection |
| | [play_card_usecase.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/usecases/play_card_usecase.dart) | 106 | Turn execution, redeal trigger, round-end scoring, winner check |
| | [calculate_score_usecase.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/usecases/calculate_score_usecase.dart) | 202 | Round score calculation (5 categories) + win check (target & 2-pt lead) |
| **Game UI** | [game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/providers/game_provider.dart) | 235 | Offline `ChangeNotifier` wrapping use cases & `AIPlayer` |
| | [game_board_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/game_board_page.dart) | 891 | Offline vs-AI gameplay board, timer, drag/tap, popups, round/game dialogs |
| | [rules_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/rules_page.dart) | 213 | Static French rules page (contains factual rule errors) |
| | [card_dealing_animation.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/card_dealing_animation.dart) | 440 | Full-screen animated card dealing overlay |
| | [chkobba_popup.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/chkobba_popup.dart) | 383 | Animated Chkobba celebration modal with confetti & shimmer |
| | [draggable_card_widget.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/draggable_card_widget.dart) | 159 | Hover + tap + `LongPressDraggable` player hand card wrapper |
| | [game_end_dialog.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/game_end_dialog.dart) | 530 | **Unused** fireworks end-of-game dialog |
| | [game_setup_dialog.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/game_setup_dialog.dart) | 720 | Bottom sheet configuring offline game (1v1, score 11/21, AI difficulty, name) |
| | [playing_card_widget.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/playing_card_widget.dart) | 396 | Procedural vector-style card renderer with Italian face labels |
| | [round_score_board.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/round_score_board.dart) | 589 | Round & match-end score breakdown dialog (omits Bermila) |
| **AI** | [ai_player.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/ai_player.dart) | 304 | 4-tier heuristic AI (`easy`, `medium`, `hard`, `expert`) |
| **Multiplayer** | [matchmaking_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/data/services/matchmaking_service.dart) | 369 | Supabase CRUD & Postgres-Changes stream for `matches` + client-side ELO update |
| | [online_game_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/data/services/online_game_service.dart) | 210 | Supabase Realtime Broadcast channel (`game:$matchId`) & 5s heartbeat |
| | [online_game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/presentation/providers/online_game_provider.dart) | 750 | Host/Guest online match coordinator, 30s turn timer, presence, forfeit, rematch |
| | [lobby_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/presentation/pages/lobby_page.dart) | 837 | Online lobby (Quick Match, Create, Join) + inline 3s Waiting Room |
| | [online_game_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/presentation/pages/online_game_page.dart) | 1010 | Online gameplay board, connection overlays, forfeit & rematch UI |
| **Other Features** | [splash_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/splash/presentation/pages/splash_page.dart) | 385 | Animated splash, session check, `InternetAddress.lookup`, lobby music start |
| | [login_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/auth/presentation/pages/login_page.dart) | 522 | Google Sign-In & Anonymous Guest login (with offline fallback) |
| | [home_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/home/presentation/pages/home_page.dart) | 778 | Landscape hub: game modes, profile card, quick actions |
| | [game_history_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/home/presentation/pages/game_history_page.dart) | 628 | Local offline match history viewer |
| | [profile_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/profile/presentation/pages/profile_page.dart) | 708 | Profile view/edit (name, gender voice toggle, stats, logout) |
| | [leaderboard_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/leaderboard/presentation/pages/leaderboard_page.dart) | 319 | Top-50 ELO leaderboard queried from `profiles` |
| | [settings_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/settings/presentation/pages/settings_page.dart) | 959 | Theme, account summary, audio/haptics settings, disconnected game prefs, stats reset |
| | [tutorial_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/tutorial/presentation/pages/tutorial_page.dart) | 716 | 7-slide interactive tutorial (contains factual rule errors) |
| **Test** | [test/widget_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/widget_test.dart) | 18 | Single smoke test pumping `ChkobaApp()` without Supabase init |

### 3.4 Planning PDFs & Backend Schema Files

- `plan/Chkoba Mobile Game - Fast Track Build Plan.pdf` — 12 pages (`2025-12-08`)
- `plan/Chkoba Mobile Game — Complete Build Plan (2–4 Players).pdf` — 6 pages (ChatGPT Canvas / WeasyPrint)
- `plan/Chkobba_Advanced_Mobile_Game_Plan.pdf` — 2 pages (`2025-12-25`)
- `plan/Chkobba_Flutter_Ultimate_Game_Plan.pdf` — 2 pages (`2025-12-26`)
- `plan/Chkobba_Game_Logic_and_Rules_Specification.pdf` — 2 pages (`2025-12-27`, authoritative rules spec)
- `supabase/migrations/001_initial_schema.sql` — 127 lines (initial schema, trigger, leaderboard view, RLS, realtime publication)

---

## 4. Project Architecture

### 4.1 Current Architecture & Execution Flow

The codebase implements a **mixed Feature-First + Core-Services architecture** built on Flutter `ChangeNotifier` (`provider`) and direct singleton access (`AudioService()`, `MatchmakingService.instance`, `SupabaseService`). Dependency inversion is incomplete: `GameRepository` has zero implementations, `AuthService` and `ProfileService` directly embed Supabase client calls, and presentation widgets (`GameBoardPage`, `OnlineGamePage`) directly read/trigger domain outcomes and audio effects without an intermediate domain event bus.

```mermaid
flowchart TD
    Main["main.dart<br/>Landscape Lock + SupabaseService.initialize()"] --> MP["MultiProvider"]
    MP --> TP["ThemeProvider<br/>(SharedPreferences)"]
    MP --> AS["AuthService<br/>(Supabase Auth + GoogleSignIn + profiles)"]
    MP -->|ProxyProvider| PS["ProfileService<br/>(SharedPreferences + profiles)"]
    MP --> GP["GameProvider<br/>(Offline vs AI)"]
    MP --> OGP["OnlineGameProvider<br/>(Host/Guest Realtime)"]

    GP --> UseCases["Domain UseCases<br/>Initialize / ValidateCapture / PlayCard / CalculateScore"]
    GP --> AI["AIPlayer"]
    OGP --> UseCases
    OGP --> OGS["OnlineGameService<br/>(Supabase Realtime Broadcast)"]
    OGP --> MS["MatchmakingService<br/>(Supabase PostgREST + PostgresChanges)"]

    UI["Pages & Widgets<br/>GameBoardPage / OnlineGamePage / LobbyPage / etc."] --> GP
    UI --> OGP
    UI --> Audio["AudioService Singleton<br/>(audioplayers + HapticFeedback)"]
    UI --> Hist["GameHistoryService<br/>(SharedPreferences Static API)"]
```

#### Structural & Responsibility Anomalies
1. **Duplicate Profile Ownership:** Both `AuthService` (`auth_service.dart` L33–95, L248–328) and `ProfileService` (`profile_service.dart` L20–150) independently cache `displayName`, `avatarUrl`, `gender`, `eloRating`, `gamesPlayed`, `gamesWon`, `totalChkobbas` and issue independent queries/updates to `profiles`.
2. **UI Coupled to Domain & Effects:** `GameBoardPage` and `OnlineGamePage` compute capture auto-selection, trigger audio BEFORE domain validation, infer Chkobba celebrations from `tableCards.isEmpty`, and persist match history inside widget methods (`_showGameEndDialog`).
3. **Orphaned Abstractions:** `GameRepository` (`game_repository.dart`) and `Team` (`team.dart`) exist in `domain/` with zero consumers.

### 4.2 `create_folders.sh` vs. Actual Implementation

`create_folders.sh` (81 lines) targeted a strict **Clean Architecture** layout across 6 feature folders + `shared/`:

| Planned in `create_folders.sh` | Actual Workspace State | Divergence Analysis |
|---|---|---|
| `lib/core/{errors,utils}` | **Missing** | Errors handled via raw `StateError`/`Exception` strings & `debugPrint` |
| `lib/features/game/data/{models,datasources,repositories}` | **Missing** | `GameRepository` unimplemented; `toMap`/`fromMap` live directly on entities |
| `lib/features/game/presentation/widgets/{game_board,cards}` | **Missing** | Widgets live flat in `widgets/`; 7 earlier board widgets were deleted in commit 2 |
| `lib/features/ai/{domain,data}` | **Missing** | Only `ai_engine/ai_player.dart` exists |
| `lib/features/multiplayer/domain/*`, `data/{models,datasources,repositories}`, `presentation/widgets` | **Missing** | Replaced by `data/services/*` + `presentation/providers/online_game_provider.dart` |
| `lib/features/auth/{domain,data}`, `presentation/{providers,widgets}` | **Missing** | Auth moved to `core/services/auth_service.dart`; only `login_page.dart` under `auth/` |
| `lib/features/{home,splash}/presentation/widgets` | **Missing** | Built inline inside pages; `home/presentation/pages/game_history_page.dart` added |
| `lib/shared/widgets/{animated,buttons,loading}` | **Missing** | Zero shared widget library |
| *(Not in script)* | **Added** | `profile/`, `settings/`, `leaderboard/`, `tutorial/` |

**Unity Adaptation Note:** Preserve the *logical separation* (`Core` / `Domain` / `AI` / `Multiplayer` / `Presentation`) rather than Flutter folder names—specifically isolating a pure C# Rules & Domain assembly (`Chkobba.Core.dll`, zero `UnityEngine` dependency) from Unity MonoBehaviours, UI, and networking.

### 4.3 Planning Documents Comparison & Authority Matrix

Chronological inspection reveals that the 5 PDFs represent evolving iterations across conflicting technology stacks, with `Chkobba_Game_Logic_and_Rules_Specification.pdf` (`2025-12-27`) serving as the authoritative rules spec.

| Requirement | Source PDF & Page | Current Code Implementation | Conflict / Inconsistency | Recommended Interpretation | Confidence |
|---|---|---|---|---|---|
| **Client Stack** | Fast Track p.1, Complete p.3, Flutter Ultimate p.1: **Flutter + Riverpod**; Advanced p.1: **React Native (Expo) + TypeScript + Redux/Zustand** | Flutter + **Provider** (`ChangeNotifier`) | 3 PDFs specify Riverpod, 1 specifies React Native, code uses Provider; **new target is Unity (C#)** | Treat all Flutter/RN plans as legacy prototypes; port pure domain to C# for Unity | **Confirmed** |
| **Backend & Sync** | Fast Track p.2/8 (`rooms`, `room_players`, `game_states`, `moves` + version); Complete p.3–4 (Supabase + Edge Fn `validate_move.ts`); Advanced p.1 & Flutter Ultimate p.1 (Firebase); Rules Spec p.2 §10 (Server validation) | Supabase (`profiles`, `matches` + Realtime Broadcast, host-authoritative client) | DB schema in code (`001_initial_schema.sql`) discards Fast Track's 4-table normalized schema & omits Complete Build's Edge Function move validation | Follow Rules Spec p.2 §10 & Complete Build p.4: authoritative server move validation (no trust in host/guest clients) | **Confirmed** |
| **Deck & Values** | Fast Track p.4, Complete p.1, Advanced p.1, Flutter Ultimate p.1, Rules Spec p.1 §2: **40 cards, French suits, Ace=1, 2–7=face, Queen=8, Jack=9, King=10** | `GameConstants` & `Card`: French suits, Q=8, J=9, K=10. `RulesPage` L43–44 & `TutorialPage` L32: **J=8, Q=9**; `TutorialPage` L35: **Italian suits**; `PlayingCardWidget` L327: **Italian names** | UI documentation contradicts engine & all 5 PDFs | **Q=8, J=9, K=10**, French suits (`GameConstants` + Rules Spec) | **Confirmed** |
| **Target Scores** | Fast Track p.3 & Complete p.1: **11, 21**; Advanced p.1 & Flutter Ultimate p.1: **21**; Rules Spec p.1 §3.2: **11, 21 (default), or 31** | `GameConstants`: `[11, 21, 31]`; `GameSetupDialog`: `[11, 21]`; `LobbyPage`: **`[11, 16, 21]`** | `LobbyPage` option `16` crashes `InitializeGameUseCase`; `GameSetupDialog` lacks `31` | Support `[11, 21, 31]` (default `21`) per Rules Spec unless `16` is explicitly requested | **Confirmed** |
| **Lead to Win** | Rules Spec p.2 §9, Advanced p.1, Flutter Ultimate p.1: **Minimum 2-point lead** | `CalculateScoreUseCase`: 2-pt lead. `TutorialPage` L107: **"au moins 1 point d'avance"** | `TutorialPage` contradicts code & Rules Spec | Require **2-point lead** per Rules Spec §9 | **Confirmed** |
| **Scoring Categories** | Rules Spec p.2 §8: **5 categories** (Carta, Dinari, 7♦, Bermila [7s, tie 6s], Chkobba); Fast Track p.1 & Complete p.2 omit Bermila explicitly | `CalculateScoreUseCase`: all **5 categories** implemented. `RulesPage`, `TutorialPage`, `RoundScoreBoard`: **omit Bermila** & label 7♦ as "Bermila"/"Settebello" | UI & education omit Bermila despite domain calculating it | Implement & display **all 5 categories** separately per Rules Spec §8 | **Confirmed** |
| **2 vs 2 Team Mode** | Complete p.1–4, Fast Track p.4/8, Rules Spec p.1 §3.1: **2 or 4 players (2v2 teams)** | `Team` entity exists unused; `GameSetupDialog` & `HomePage` mark 2v2 "Coming Soon" | Planned core feature is dormant | Port 4-player 2v2 team support cleanly in Unity Phase 1/2 | **Confirmed** |
| **Localization & RTL** | Fast Track p.3/6, Complete p.3–4, Flutter Ultimate p.1: **Arabic (RTL) + English** | Hardcoded French UI + `GameConstants` unused Arabic maps | Intended bilingual AR/EN app built in unlocalized French | Build proper localization (`en`, `fr`, `ar` RTL) in Unity | **Confirmed** |
| **AI Strength** | Advanced p.1 & Flutter Ultimate p.1: **Rule-based + Monte Carlo**; Rules Spec p.2 §11: same legal rules as humans | Heuristic-only `AIPlayer`; Easy & Medium break game rules | No Monte Carlo / lookahead; rule violations present | Fix rule compliance first; add MCTS/ISMCTS for Hard/Expert in Unity | **Confirmed** |

---

## 5. Complete Screen and Feature Map

### 5.1 Navigation Architecture

```mermaid
flowchart LR
    Splash["/ (SplashPage)"] -->|Session valid| Home["/home (ChkobaHomePage)"]
    Splash -->|No session + Internet| Login["/login (LoginPage)"]
    Splash -->|No session + Offline| Home
    Login -->|Google or Guest| Home

    Home -->|Quick Game| Setup["GameSetupDialog (BottomSheet)"]
    Setup -->|JOUER| Board["GameBoardPage (Push, direct)"]
    Home -->|Multijoueur| Lobby["/lobby (LobbyPage)"]
    Lobby -->|Matched / Joined| Wait["_WaitingRoomInline (Push)"]
    Wait -->|3s Countdown| Online["/online-game (OnlineGamePage, PushReplacement)"]
    Home -->|Tutoriel| Tutorial["/tutorial (TutorialPage)"]
    Home -->|Classement| LB["/leaderboard (LeaderboardPage)"]
    Home -->|Historique| Hist["/history (GameHistoryPage)"]
    Home -->|Paramètres| Settings["/settings (SettingsPage)"]
    Home -->|Aide| Rules["/rules (RulesPage)"]
    Home -->|Profile Card| Profile["/profile (ProfilePage)"]
    Settings -->|Account Row| Profile
    Profile -->|Logout| Login
    Settings -->|Logout| Login
```

*Note:* `main.dart` registers 11 named routes (`/`, `/login`, `/home`, `/history`, `/settings`, `/rules`, `/tutorial`, `/lobby`, `/online-game`, `/profile`, `/leaderboard`). `GameBoardPage` is pushed via `PageRouteBuilder`, while `GameSetupDialog` and `_WaitingRoomInline` are inline modal/route widgets.

### 5.2 Feature Status Matrix

| Screen / Feature | Route / Entry | Implementation Status | Key Observations |
|---|---|---|---|
| **Splash** | `/` | **Working (flawed on Web)** | Checks Supabase session; uses `dart:io` `InternetAddress.lookup('google.com')` (fails on Web); bypasses `/login` when offline |
| **Login** | `/login` | **Partial** | Google Sign-In & Anonymous Guest work via Supabase; Email/Password exists in `AuthService` with **no UI**; Facebook string unused; Terms/Privacy links are non-tappable text; guest offline fallback skips auth |
| **Home Hub** | `/home` | **Partial** | Quick Game, Multiplayer, Tutorial, Profile card, Leaderboard, History, Settings, Rules, Theme toggle work; **Tournoi** and **2 vs 2** show `"en développement"` snackbars; stats mix remote `ProfileService` with local `_highestScore` |
| **Offline Setup** | `GameSetupDialog` | **Partial** | Name & target score (`11`, `21` — omits `31`) & AI difficulty (`easy..expert`) work; `2 VS 2` disabled (`BIENTÔT`); ignores `SettingsPage` defaults |
| **Offline Game Board** | `GameBoardPage` | **Buggy / 2P Only** | Always runs `startQuickGameVsAI` (ignores `config.playerCount`/`isTeamMode`), ignores `ThemeProvider`, contains capture/audio/Chkobba/win-check/timer defects |
| **Online Lobby & Waiting** | `/lobby` → `_WaitingRoomInline` | **Buggy** | Quick Match, Create, Join by code implemented, but offers invalid `targetScore = 16`, suffers guest broadcast race, leaves `_mode` stuck on return, blocked by RLS |
| **Online Game Board** | `/online-game` | **Buggy / Broken Rematch** | Live play works when host-guest sync holds, but rematch deadlocks/splits channels, opponent Chkobbas don't display, exit leaks streams, ignores `ThemeProvider` |
| **Profile** | `/profile` | **Partial / Schema Mismatch** | Displays stats & edits display name; voice gender toggle queries missing `gender` column; leaks initial `TextEditingController` in `initState` |
| **Leaderboard** | `/leaderboard` | **Buggy at ≥26 entries** | Queries `profiles` directly (ignores `leaderboard` SQL view); `index >= 25` divides by `<= 0` in stagger animation (`NaN`/crash) |
| **Game History** | `/history` | **Local & Offline Only** | Reads `SharedPreferences` (offline AI games only); empty-state `"Jouer maintenant"` button has no `onTap` |
| **Settings** | `/settings` | **Partially Disconnected** | Theme & Audio/Vibration persist and work; **Timer enabled, Timer duration, and Default AI difficulty are UI-only** (not persisted or connected) |
| **Tutorial** | `/tutorial` | **UI-Only / Wrong Rules** | 7-slide PageView with wrong J/Q values, Italian suits, wrong Bermila definition, wrong 1-pt lead rule |
| **Rules** | `/rules` | **Static / Wrong Rules** | Wrong J/Q values, wrong Bermila definition, missing 2-pt lead |
| **2 vs 2 / Tournaments / Chat** | Dormant / Missing | **Missing** | `Team` class orphaned; no 4-player seating, tournament, chat, or social UI |

---

## 6. Game Rules Specification

Authoritative baseline: `plan/Chkobba_Game_Logic_and_Rules_Specification.pdf` (2 pages), cross-checked against `GameConstants`, domain use cases, `RulesPage`, and `TutorialPage`.

### 6.1 Deck & Card Values

- **Deck Size:** 40 cards (`GameConstants.totalCards = 40`).
- **Suits:** 4 French suits (`hearts`, `diamonds`, `clubs`, `spades`).
- **Ranks:** `[1, 2, 3, 4, 5, 6, 7, 11, 12, 13]` (8, 9, 10 removed).
- **Capture Values:**
  - Ace (`1`) = `1`
  - Number cards (`2`–`7`) = face value (`2`–`7`)
  - Queen (`12`, Dame) = **`8`**
  - Jack (`11`, Valet / Lieutenant) = **`9`**
  - King (`13`, Roi) = **`10`**
- **Uniqueness & Shuffle:** `Deck.createFullDeck()` deterministically constructs all 40 unique `Card` instances (`id = '${rank}_$suit'`); `Deck.shuffle()` calls Dart `List.shuffle()` (non-cryptographic default `Random`).

### 6.2 Match Setup & Dealing

- **Players:** Rules Spec defines `2` or `4` players (2 teams of 2). Current implementation supports only `2` active players (domain `GameState.newGame` accepts `2..4` unpartnered players).
- **Target Score:** Rules Spec defines `11`, `21` (default), or `31`.
- **Initial Deal:** `3` cards to each player, `4` cards face-up on the table (`10` cards dealt in 2P, leaving `30` in deck; `16` in 4P, leaving `24`).
- **Turn Order & Starter:** `GameState.newGame()` and `GameState.startNewRound()` always assign `currentPlayerIndex = 0` (`players[0]` / human / host). Alternation of dealer/first player between rounds is **not implemented**.

### 6.3 Legal Moves, Captures & Mandatory Rules

Per `Chkobba_Game_Logic_and_Rules_Specification.pdf` (§4–§5) and `GameConstants`:
1. Player plays exactly 1 card per turn from hand.
2. **Mandatory Capture (`captureMandatory = true`):** If any legal capture exists on the table, the player MUST capture (cannot drop without capturing).
3. **Single-Match Priority (`singleMatchPriority = true`):** If a single card on the table equals the played card's value, it MUST be captured; sum combinations are illegal when a single match exists.
4. **Sum Combinations:** If no single match exists, any subset of ≥2 table cards whose values sum to the played card's value is a legal capture; if multiple valid subsets exist, the player chooses one.
5. **No Capture:** Only if no single match and no sum combination exist may the played card be placed onto the table.
6. **Chkobba (Table Sweep):** Clearing all cards from the table in a capture awards `+1` Chkobba point, **except on the final move of a round** (`chkobbaOnFinalMove = false`).

**Enforcement Gaps in Current Implementation:**
- `ValidateCaptureUseCase.isValidCapture()` (L70) **allows empty `selectedCards` even when captures exist** (violating mandatory capture), **does not check `singleMatchPriority`**, and **does not check uniqueness of `selectedCards`**.
- `ValidateCaptureUseCase.findPossibleCaptures()` returns `sumCombinations` even when `singleMatches` is non-empty.
- `Capture.isValid()` checks only value equality/sum, not table membership, mandatory capture, or single-match priority.
- `AIPlayer` violates mandatory capture (Easy, 70%) and single-match priority (Medium/Hard/Expert).
- `OnlineGameProvider._handleTurnTimeout()` auto-plays `lowestCard` with `selectedCards: []`, violating mandatory capture.

### 6.4 Scoring & Victory

- **End of Round:** When all players' hands and the deck are empty, remaining table cards go to `lastCapturerPlayerId` (does not count as Chkobba).
- **5 Scoring Categories (`CalculateScoreUseCase` & Rules Spec §8):**
  1. **Carta (`+1`):** Most total captured cards (tie → 0 points awarded).
  2. **Dinari (`+1`):** Most Diamond suit cards captured (tie → 0 points awarded).
  3. **7 of Diamonds (`+1`):** Player/team holding `7♦`.
  4. **Bermila (`+1`):** Most `7`s across all suits; if tied on `7`s, most `6`s breaks the tie; if tied on both `7`s and `6`s → 0 points awarded.
  5. **Chkobba (`+1` each):** Each legal table sweep during play.
- **Victory Condition:** First player/team to reach `>= targetScore` **with at least a 2-point lead** (`GameConstants.minPointLeadToWin = 2`).

### 6.5 Team Gameplay (2 vs 2)

- **Dormant / Unimplemented:** `Team` (`lib/features/game/domain/entities/team.dart`, 139 LOC) defines `Team.humanTeam`, `Team.aiTeam`, partner lookup, combined captures, and `Team.score`, **but is never referenced anywhere in `lib/` or `test/`**.
- `GameState` has no `teams` field, `CalculateScoreUseCase` scores individual `Player`s rather than partner aggregates, `GameBoardPage` hardcodes `players[0]` and `players[1]`, and `GameSetupDialog` / `HomePage` disable 2v2 (`BIENTÔT`).

---

## 7. Gameplay Mechanics Audit

Audit of every player interaction path across [game_board_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/pages/game_board_page.dart), [online_game_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/presentation/pages/online_game_page.dart), [draggable_card_widget.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/draggable_card_widget.dart), [playing_card_widget.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/widgets/playing_card_widget.dart), [game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/providers/game_provider.dart), and [online_game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/presentation/providers/online_game_provider.dart):

| # | Interaction Step | Input Handler | Validator | State Mutation | Audio / Anim | Identified Defects & Conflicts |
|---|---|---|---|---|---|---|
| 1 | Card appears in hand | `GameBoardPage._buildPlayerHand` / `OnlineGamePage._buildPlayerHand` | Turn flag `isCurrentTurn` / `isMyTurn` | `dealInitialCards()` / `dealNextRound()` | `CardDealingAnimation` (2.5s / 1.8s) + `playCardDeal` | Mid-round redeals animate existing `tableCards` from deck center; `GameBoardPage` lacks `!_showDealingAnimation` check around `_buildPlayerHand` |
| 2 | Hovering over card | `DraggableCardWidget` (`MouseRegion` L68) | `widget.isEnabled` | None | `_hoverController` (-15px Y, 150ms) | Desktop/web only; mobile touch relies on drag/tap |
| 3 | Selecting hand card | No two-step hand selection | None | None | None | Tapping a hand card **immediately plays it** (`onTap: _playCard`), offering no preview of possible captures |
| 4 | Press & hold card | `LongPressDraggable` (L75, `delay: 100ms`) | `isEnabled` | None | Scale `1.15`, gold shadow | Tap + 100ms `LongPressDraggable` in same `GestureDetector` can race on quick touch-and-slide |
| 5–6 | Dragging across screen | `DraggableCardWidget` `feedback` | `isEnabled` | None | Opacity `0.3` ghost in hand | `OnlineGamePage` drag-over banner (L548) shows `"Déposer = jeu sans capture"` when `_selectedTableCards.isEmpty`, even when capture is mandatory & will auto-select |
| 7 | Dropping card on table | `DragTarget<Card>.onAcceptWithDetails` | Offline: always `true` (`L444`); Online: `isMyTurn && !isProcessing` (`L437`) | Calls `_playCard()` | Triggers `_playCard` audio | Offline `onWillAcceptWithDetails` returns `true` even during AI turn or dealing animation (`GameProvider.playCard` allows playing during AI turn if user acts before `_isProcessing`!) |
| 8 | Selecting table cards | `GestureDetector.onTap` in `_buildGameTable` | None (any table card toggleable regardless of hand/sum) | Mutates BOTH local `_selectedTableCards` Set & Provider `_selectedCards` List | `AnimatedContainer` (-6px Y) + gold border | **Dual state copy** (`_selectedTableCards` in Widget vs `_selectedCards` in Provider); offline allows toggling during AI turn; tapping table cards gives no running sum or valid-combination feedback |
| 9 | Selecting legal capture combo | `_playCard()` + `ValidateCaptureUseCase` | `isValidCapture()` (incomplete) | `PlayCardUseCase.execute()` | `playCardCapture()` **before** validation | If `_selectedTableCards` is empty, silently auto-selects `singleMatches.first` or `sumCombinations.first`. If user pre-selected an invalid subset (e.g., sum when single match exists, or partial sum), `GameProvider.playCard` catches `StateError` silently, leaves card in hand, while `_playCard` ALREADY played capture audio and cleared `_selectedTableCards`! |
| 10 | Playing without capture | `_playCard()` | `isValidCapture([])` always `true`! | Appends card to `tableCards` | `playCardPlace()` | **Player can drop a card without capturing even when a capture is mandatory** if they selected nothing? No—when empty, UI auto-picks; however if user tapped an unrelated single wrong card or calls domain directly, domain permits `[]`; conversely, player cannot choose between ambiguous combos cleanly |
| 11–12 | Single / Multi-card capture | `PlayCardUseCase.execute()` | `isValidCapture()` | Removes captured cards, adds `playedCard + capturedCards` to `player.capturedCards` | `playCardCapture()` | **Zero card-movement animation** from hand/table to capture pile—cards snap instantaneously on state rebuild |
| 13 | Collecting captured cards | `_buildRightPanel` | None | `player.addCapturedCards` | None | Offline shows up to 12 suit icons + `+N`; online shows only numeric count |
| 14 | Clearing the table | `ValidateCaptureUseCase.createCapture` | `!isFinalMove && selectedCards.length == tableCards.length` | Increments `player.chkobbas` | Same | False visual trigger when `isFinalMove == true` or on AI round-end |
| 15 | Chkobba celebration | `GameBoardPage` L706/758; `OnlineGamePage` L733 | **Broken** (checks `tableCards.isEmpty` instead of `capture.isChkobba`) | Domain sets `isChkobba` separately | `playChkobba()` + 2.5s `ChkobbaPopup` | Fires on final-move sweeps & AI round-end; online guest never sees opponent's Chkobba popup |
| 16 | Switching turns | `GameState.nextTurn()` | None | Rotates `currentPlayerIndex` | Turn pill text changes | Offline `_playCard` does not `await` `gameProvider.playCard(card)` (though synchronous inside try, future async breaks it); AI delay starts blindly via `_handleAITurn` |
| 17 | Dealing next hand | `PlayCardUseCase.execute()` L60–68 | `allPlayersOutOfCards && !isDeckEmpty` | `dealNextRound()` | Detected via `_lastHandCount == 0 && currentHandCount == 3` in `build()` | Redeal animation wrongly re-deals existing `tableCards`; `isFinalMove` set true for entire last hand |
| 18 | Ending a round | `PlayCardUseCase._endRound()` | `allPlayersOutOfCards && isDeckEmpty` | `endRound()`, scores added, winner checked | `playRoundEnd()` + `RoundScoreBoard` (10s auto-close) | `RoundScoreBoard` omits Bermila; offline uses cumulative `humanScore >= aiScore` for header highlight; online guest auto-closing dialog waits blindly for host |
| 19 | Showing final score | `RoundScoreBoard(isGameEnd: true)` | `winnerId != null` | `phase = GamePhase.gameEnd` | `playVictory()` / `playDefeat()` | `GameBoardPage` L826 checks `human.score >= targetScore` instead of `winnerPlayerId`, misreporting defeat as victory when both pass target score (`21–23`)! `GameEndDialog` is dead code |
| 20 | Starting another match | `onPlayAgain` → `playAgain()` / `requestRematch()` | `GameProvider` / `OnlineGameProvider` | Reinitializes state | Dealing overlay (offline) | Offline works; **Online rematch is critically broken** (see §13) |

---

## 8. Game State and Round Lifecycle

```mermaid
stateDiagram-v2
    [*] --> setup: GameState.newGame()
    setup --> playing: dealInitialCards() [3 each, 4 table]
    playing --> playing: playCard() + nextTurn()
    playing --> playing: allPlayersOutOfCards && !isDeckEmpty -> dealNextRound() [BUG sets isFinalMove=true]
    playing --> roundEnd: allPlayersOutOfCards && isDeckEmpty -> endRound() + CalculateScore
    roundEnd --> gameEnd: checkWinner() != null (score >= target && lead >= 2)
    roundEnd --> dealing: startNewRound() [BUG lastCapturerPlayerId not cleared]
    dealing --> playing: dealInitialCards()
    gameEnd --> [*]
```

### Critical Lifecycle & Stale-State Bugs

1. **`GameState.copyWith()` Cannot Clear Nullable Fields (`game_state.dart` L394–426):**
   - `lastCapturerPlayerId: lastCapturerPlayerId ?? this.lastCapturerPlayerId` (L418) and `winnerPlayerId: winnerPlayerId ?? this.winnerPlayerId` (L422).
   - Calling `copyWith(lastCapturerPlayerId: null)` inside `startNewRound()` (L375) **retains the previous round's `lastCapturerPlayerId`**. If an entire subsequent round occurs without a capture (edge case) or stale inspection occurs, remaining table cards are awarded to the previous round's capturer.
2. **`isFinalMove` Marks the Entire Final Deal (`game_state.dart` L252):**
   - `dealNextRound()` sets `isFinalMove: remainingDeck.isEmpty`.
   - In a 2-player game (40 cards: 10 initial + 5 subsequent deals of 6 cards), on the 6th deal (`remainingDeck.isEmpty`), **all 6 turns** have `isFinalMove == true` (12 turns in 4-player mode). `CaptureValidator.isChkobba()` therefore suppresses Chkobba points across the entire final hand instead of only the final move of the round.
3. **Round Starter Never Rotates (`game_state.dart` L183, L366):**
   - `startNewRound()` always sets `currentPlayerIndex: 0` and `updatedPlayers[0].setCurrentTurn(true)`. Player 0 always goes first in every round.
4. **`GameBoardPage` Redeal Detection Bug (`game_board_page.dart` L163–178 & `card_dealing_animation.dart` L91–99):**
   - When `_lastHandCount == 0 && currentHandCount == 3`, `GameBoardPage` triggers `CardDealingAnimation(isRedeal: true, tableCards: gameState.tableCards)` — visually re-dealing all cards already sitting on the table. Same bug occurs in `OnlineGamePage` (L207).
5. **Dual Turn-Timer Ownership & Leak (`game_board_page.dart` L93–118; `online_game_provider.dart` L530–548):**
   - Offline `GameBoardPage` only runs `_turnTimer` when `isHumanTurn`, yet displays `_remainingSeconds` in the AI badge (`L391`) when `player.isCurrentTurn`.
   - Offline `_autoPlayCard()` plays `hand.first` without clearing `_selectedTableCards`, risking `StateError('Invalid capture')` and stalling the turn if the user had tapped invalid table cards before timeout.
   - Exiting `OnlineGamePage` via `_showExitDialog` calls `forfeit()` without `leaveGame()`, leaving `_turnTimer`, `_presenceCheckTimer`, and Realtime subscriptions running until provider disposal.

---

## 9. Scoring Audit

### 9.1 Implemented Scoring Logic ([calculate_score_usecase.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/usecases/calculate_score_usecase.dart))

| Category | Domain Rule (`CalculateScoreUseCase`) | Tie Handling | Rules Spec Alignment | UI / Docs Alignment |
|---|---|---|---|---|
| **Carta** | Most `capturedCardCount` → `+1` (L27–32, L82–97) | Strict tie between top 2 → `0` pts | **Matches** (§8.1) | Displayed in `RoundScoreBoard`, `RulesPage`, `TutorialPage` |
| **Dinari** | Most `diamondCount` → `+1` (L35–40, L99–113) | Strict tie between top 2 → `0` pts | **Matches** (§8.2) | Displayed as `Dinari` (`RoundScoreBoard`), `carreaux` (`RulesPage`), `Deniers` (`TutorialPage`) |
| **7 of Diamonds** | Player with `7♦` → `+1` (L43–48, L115–120) | Unique card (no tie) | **Matches** (§8.3) | Mislabelled `Settebello` in `RoundScoreBoard`; mislabelled `"Bermila / Setta"` in `RulesPage` & `"Bermila"` in `TutorialPage` |
| **Bermila** | Most `sevenCount`; tie broken by `sixCount` → `+1` (L51–56, L122–147) | Equal `sevenCount` AND `sixCount` → `0` pts | **Matches** (§8.4) | **COMPLETELY OMITTED** from `RoundScoreBoard`, `RulesPage`, and `TutorialPage` |
| **Chkobba** | `player.chkobbas` × `1` (L20) | Cumulative per player | **Matches** (§8.5), *except* `isFinalMove` over-suppresses sweeps on last deal | Displayed in `RoundScoreBoard` |
| **Victory Check** | `leader.score >= targetScore` AND `leader.score - secondPlace.score >= 2` (L62–80) | Requires ≥2 pt lead | **Matches** (§9) | `GameBoardPage` L826 only checks `human.score >= targetScore` (wrong!); `TutorialPage` L107 claims 1-pt lead (wrong!) |

### 9.2 Scoring Defects Summary

1. **`GameBoardPage._showGameEndDialog` Wrong Winner Determination (`game_board_page.dart` L826):**
   - `final isHumanWinner = human.score >= gameState.targetScore;`
   - If AI reaches `23` and Human reaches `21` (target `21`), `CalculateScoreUseCase.checkWinner()` sets `winnerPlayerId = 'ai_1'`, yet `GameBoardPage` sets `isHumanWinner = true`, plays `playVictory()`, saves a Human win to `GameHistoryService`, and displays `"VICTOIRE!"`. (Note: `OnlineGamePage` L801 correctly uses `gs.winnerPlayerId == provider.myId`.)
2. **Bermila Invisible in Scoreboard (`round_score_board.dart` L76–101):**
   - `_scoreItems` displays only 4 rows (`Cartes`, `Dinari`, `Settebello`, `Chkobba`). When a player earns `+1` for Bermila, the sum of displayed points appears 1 higher than explained by the breakdown rows.
3. **Round-End Header Winner Check (`game_board_page.dart` L785 & `online_game_page.dart` L778):**
   - Passes `isHumanWinner: humanScore >= aiScore` (cumulative match score instead of round points won).
4. **No Team Score Aggregation:** `CalculateScoreUseCase` cannot compute 2v2 combined team piles (`Team.capturedCards`).

---

## 10. Animation Audit

### 10.1 Existing Animation Inventory

| Animation | Source File | Trigger | Duration | Type | Target | Current Behavior & Problems |
|---|---|---|---|---|---|---|
| **Card Dealing** | `card_dealing_animation.dart` | Initial deal & mid-round redeal (`hand: 0→3`) | 2500ms (initial) / 1800ms (redeal) + 400ms hold | `AnimationController` + `Curves.easeOutCubic` + `Transform.rotate/scale` | Full-screen overlay stack | Hardcoded pixel spacing (`72`, `82`, `52`) & screen fractions; wrong redeal of `tableCards`; 2P-only destinations; un-cancellable `Future.delayed` sound callbacks; blocks board underneath completely |
| **Chkobba Celebration** | `chkobba_popup.dart` | `_showChkobbaOverlay` (2.5s timer) | 700ms entrance + 1600ms confetti + 1200ms repeat shimmer + 1000ms glow | 4 `AnimationController`s + `CustomPaint` + `ShaderMask` | Centered 360×360 overlay | Confetti array (`_pieces`) is `static final`, fine; trigger condition in `GameBoardPage` & `OnlineGamePage` is buggy; never fires for online opponent |
| **Card Hover Lift** | `draggable_card_widget.dart` | `MouseRegion` enter/exit & drag start/end | 150ms | `AnimationController` (`0` → `-15px` Y) | Hand card | Coupled to `LongPressDraggable` inside `GestureDetector` |
| **Table Card Selection Lift** | `game_board_page.dart` L499 / `online_game_page.dart` L515 / `playing_card_widget.dart` L34 | Tap table card | 150ms / 200ms | `AnimatedContainer` (`-6px` / `-10px` Y) | Table card | Double `GestureDetector` nesting (`_buildGameTable` wraps `PlayingCardWidget` which has its own `GestureDetector`) |
| **Scoreboard Entrance** | `round_score_board.dart` | Round end / game end | 500ms | `ScaleTransition` (`Curves.easeOutBack`) | Dialog | 10s auto-close timer calls `onContinue` blindly |
| **Game End Fireworks** *(Unused)* | `game_end_dialog.dart` | *(Dead code — never called)* | 4000ms repeat + 1500ms glow + 1000ms trophy | 3 controllers + `_FireworksPainter` | Dialog | Dead code; `RoundScoreBoard` used instead |
| **Online Reconnect Banner** | `online_game_page.dart` L57 | `ConnectionStatus.reconnecting` | 800ms reverse repeat | `AnimationController` alpha pulse | Top banner | Cosmetic only; underlying recovery is incomplete |
| **Splash / Login / Home / Profile / History / Tutorial / Leaderboard** | Respective page files | `initState` | 500ms–4000ms | Ambient sparkles, floating cards, fade/slide, list stagger | UI elements | `LeaderboardPage` L204 crashes/`NaN` at `index >= 25` due to `(1 - index * 0.04) <= 0` |

### 10.2 Missing Core Gameplay Animations

1. **Card Play Flight (Hand → Table):** Played cards teleport onto table/capture pile on rebuild.
2. **Capture Collection Sweep (Table → Player/AI Capture Pile):** Zero motion/collection animation when single or multiple cards are captured.
3. **Table Sweep Visual Cue:** No card-gathering sweep preceding Chkobba popup.
4. **Card Flip Shader/Tween:** `CardDealingAnimation` flips instantly at `raw > 0.50` (`showFace` boolean swap) with no 3D Y-axis rotation (`0 → π/2 → π`).
5. **AI & Online Opponent Card Reveal:** Opponent plays appear instantaneously without flying from opponent's hand to table.
6. **Score Tally Tick-Up:** Scores jump immediately; no point-by-point animation.
7. **Turn Transition & Last-Cards Sweep:** Remaining table cards at round end vanish into `lastCapturer` silently without animation.

### 10.3 Unity Animation Architecture Recommendations

- **State-Driven Event Queue (`AnimationDirector`):** Domain emits immutable events (`CardsDealt`, `CardPlayed`, `CardsCaptured`, `ChkobbaScored`, `RoundEndedSweep`). Unity presentation consumes events sequentially via an async/coroutine queue rather than inferring animations from UI diffs.
- **Transform + `AnimationCurve` + Coroutines (or Tween Engine):** Animate `CardView` transforms (`Vector3` position arcs, `Quaternion` tilt/flip at 90° sprite swap, `AnimationCurve` easing) independent of exact screen pixel resolution using normalized anchor transforms (Hand Anchor, Table Slots, Deck Anchor, Capture Pile Anchors).
- **Sorting Layers & Dynamic Sorting Order:** Assign dedicated layers (`TableBackground`, `TableCards`, `PlayedCards`, `FlyingCards`, `DragFeedback`, `Overlays`) and increment `sortingOrder` per card index during flights/drags to prevent Z-fighting.
- **Object Pooling & Card Prefabs:** Pool the 40 `CardView` prefabs + particle bursts (Chkobba confetti/glow) across rounds to eliminate runtime allocations/GC spikes on mobile.
- **Input Locking:** Lock local hand/table interaction during `Dealing`, `ResolvingCapture`, and `RoundEndSweep` states, while allowing interruptible hover/drag cancellation cleanly.

---

## 11. Audio Audit

### 11.1 Complete Audio Asset Inventory (`assets/audio/`)

All 9 audio files were inspected using `ffprobe`. Total audio size: **8,846,356 bytes (~8.44 MB)**.

| File Path | Declared Format vs Actual Codec | Size (bytes) | Duration (s) | Sample Rate | Ch | Bitrate | Code Reference(s) | Played? | Issues / Notes |
|---|---|---:|---:|---:|---:|---:|---|---|---|
| `assets/audio/background_music.mp3` | MP3 / `mp3` | 3,790,080 | 118.44 | 48,000 Hz | 2 | 256 kbps | `audio_service.dart` L176 (`startGameMusic`) | Yes | No license/attribution tag; large 256 kbps MP3 |
| `assets/audio/background_music2.mp3` | MP3 / `mp3` | 4,362,240 | 136.32 | 48,000 Hz | 2 | 256 kbps | `audio_service.dart` L171 (`startLobbyMusic`) | Yes | No license/attribution tag; large 256 kbps MP3 |
| `assets/audio/button_tap.mp3` | MP3 / `mp3` | 11,040 | 0.552 | 24,000 Hz | 2 | 160 kbps | `audio_service.dart` L260, L265 (`playButtonTap`, `playTimerWarning`) | Yes | Also reused as timer warning (`L265`); different sample rate (24 kHz) |
| `assets/audio/card_capture.mp3` | MP3 / `mp3` | 30,929 | 0.967 | 44,100 Hz | 1 | 256 kbps | `audio_service.dart` L227, L245 (`playCardCapture`, `playRoundEnd`) | Yes (Human only) | **Never played on AI turns** (`GameBoardPage` L755 plays `card_place`); reused for `playRoundEnd` |
| `assets/audio/card_deal.mp3` | MP3 / `mp3` | 147,456 | **4.608** | 48,000 Hz | 1 | 256 kbps | `audio_service.dart` L217 (`playCardDeal`) | Partially | **4.6s long file**; re-triggered multiple times in `CardDealingAnimation._scheduleSounds`, causing cutoffs & throttling |
| `assets/audio/card_place.mp3` | MP3 / `mp3` | 13,824 | 0.432 | 48,000 Hz | 1 | 256 kbps | `audio_service.dart` L222 (`playCardPlace`) | Yes | Wrongly played for AI captures too |
| `assets/audio/chkkoba.mp3` | **`.mp3` ext / ACTUAL `aac` in `mp42` container** | 58,004 | 2.219 | 48,000 Hz | 2 | ~209 kbps | `audio_service.dart` L238 (`playChkobba`) | Yes | **CRITICAL FORMAT MISMATCH:** AAC-in-MP4 renamed `.mp3` (`creation_time: 2026-02-22T14:37:14Z`); filename typo `chkkoba`; will fail strict MP3 importers/Unity |
| `assets/audio/defeat.mp3` | MP3 / `mp3` | 106,997 | 3.344 | 44,100 Hz | 2 | 256 kbps | `audio_service.dart` L255 (`playDefeat`) | Yes | May be suppressed if fired <180ms after `card_capture`/`card_place` |
| `assets/audio/victory.mp3` | MP3 / `mp3` | 326,844 | 10.214 | 44,100 Hz | 2 | 256 kbps | `audio_service.dart` L250 (`playVictory`) | Yes | May be suppressed if fired <180ms after `card_capture`/`card_place` |

*Licensing Risk:* None of the 9 audio files carry embedded artist/license tags (only `chkkoba.mp3` has `creation_time: 2026-02-22`), and there is no `LICENSE` or attribution inventory in the repository. Commercial release requires origin/license verification or replacement.

### 11.2 `AudioService` Behavioral Defects ([audio_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/audio_service.dart))

1. **Global SFX Throttling Drops Legitimate Sounds (L40–41, L276–280):** A single `_lastSfxTime` with `_sfxMinIntervalMs = 180` blocks *any* second SFX within 180ms—even distinct events (e.g., `playButtonTap` → `playCardDeal`, `playCardCapture` → `playRoundEnd` / `playVictory` / `playDefeat`).
2. **Single SFX Player Cutoff:** One `AudioPlayer _sfxPlayer` cannot overlap sounds; any new SFX stops the previous SFX mid-playback (e.g., `playCardCapture` immediately cut off by `playChkobba` or `victory`).
3. **Unconditional Music Auto-Resume (L290–294):** Every `_playSfx` call schedules a 100ms delayed `_musicPlayer.resume()` whenever `_currentlyPlayingAsset != null && _musicEnabled`, unintentionally resuming paused music even if `pauseBackgroundMusic()` was called.
4. **Unused Voice Gender Infrastructure:** `audio_service.dart` L233 has `TODO (online mode): use male/female voice variant based on player gender`, while `AuthService` and `ProfileService` store `gender`—no female/male voice assets exist.
5. **No App Lifecycle Integration:** No `WidgetsBindingObserver` pauses/resumes music when backgrounded (`AppLifecycleState.paused`/`resumed`).
6. **Duplicate / Wrong Triggers in UI:** `GameBoardPage._handleAITurn` (L755) unconditionally plays `playCardPlace()` even when AI captured cards; `OnlineGamePage` never triggers SFX for opponent moves or opponent Chkobbas.

### 11.3 Missing Sound Effects Checklist for Unity

- [ ] Short crisp single-card deal flick (100–200 ms, distinct from shuffle)
- [ ] Deck shuffle sound (round start)
- [ ] Card hover / pick-up rustle
- [ ] Card selection tick (table card tap)
- [ ] Multi-card capture sweep / stack thud (distinct from single-card capture)
- [ ] Valid/re-encoded `.wav`/`.ogg` Chkobba celebration stinger + male/female Tunisian voice variants (`"Chkobba!"`)
- [ ] Dedicated turn-timer countdown warning tick (currently reuses `button_tap.mp3`)
- [ ] Round-end tally sound (distinct from `card_capture.mp3`)
- [ ] Turn-change cue (your turn vs opponent turn)
- [ ] Invalid move / error buzz
- [ ] Matchmaking found / room joined chime

---

## 12. AI Audit

Analyzed from [ai_player.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/ai_player.dart) (304 LOC).

### 12.1 Algorithm Breakdown by Difficulty

```mermaid
flowchart TD
    Start["AIPlayer.selectMove(gameState)"] --> Diff{"Difficulty?"}
    Diff -->|easy| Easy["30% chance: _findAllCaptures -> random pick<br/>70% chance: drop random card [VIOLATES MANDATORY CAPTURE]"]
    Diff -->|medium| Med["_findAllCaptures -> sort by captureCards.length DESC<br/>[VIOLATES SINGLE-MATCH PRIORITY]<br/>Else drop lowest value card"]
    Diff -->|hard| Hard["_findAllCaptures -> heuristic score<br/>(count*2 + 7♦:20 + ♦:3 + 7s:4 + Chkobba:15)<br/>Else _selectSafeDrop"]
    Diff -->|expert| Exp["_findAllCaptures -> heuristic score<br/>(count*3 + 7♦:50 + ♦:5 + 7s:8 + 6s:2 + Chkobba:25 - sum<=10:10)<br/>Else _selectExpertDrop [BUG: risk -= card.value]"]
```

### 12.2 Rules Compliance & Implementation Defects

1. **Easy AI Violates Mandatory Capture (`ai_player.dart` L41–55):** 70% of turns bypass `_findAllCaptures` and drop a random card with `captureCards: []`, illegal under Chkobba rules.
2. **All Tiers Violate Single-Match Priority (`ai_player.dart` L190–214):** `_findAllCaptures()` adds both `options.singleMatches` and `options.sumCombinations` into the same flat list. Medium (`L63–64`) sorts by `captureCards.length` descending, actively preferring sum captures over mandatory single matches! Hard & Expert likewise select sum captures over single matches whenever sum heuristics outscore single-card heuristics.
3. **Hardcoded `isFinalMove: false` (`ai_player.dart` L197):** `_findAllCaptures()` passes `isFinalMove: false` to `findPossibleCaptures` (though Hard/Expert re-check `gameState.isFinalMove` at lines 106 and 158).
4. **Expert Drop Inverted Card-Value Term (`ai_player.dart` L280–281):** Comment states `// Low base value cards are safer`, yet line 281 executes `risk -= card.value;` (making `King=10` appear *less risky* to drop than `Ace=1`!). Compare with `_selectSafeDrop` line 239 (`dangerScore -= (10 - card.value);`).
5. **No True Opponent Prediction / Card Counting / Endgame Awareness:** Despite the comment `/// Expert: Full game analysis with opponent prediction` (L124), Expert performs only a 1-ply check (`remainingSum <= 10` → `-10`) and never tracks unseen cards, player/opponent captured totals (Carta, Dinari, Bermila locks), or 2v2 partner states.
6. **Zero Determinism / Seed Injection:** `final Random _random = Random();` (L12) is unseeded, preventing reproducible unit tests or replay verification.

### 12.3 Unity AI Roadmap

1. **Enforce Shared Legal Move Generator:** AI must consume the exact same `RulesEngine.GetLegalMoves(state, playerId)` function as humans (mandatory capture + single-match priority baked in).
2. **Difficulty Architecture:**
   - *Easy:* Legal moves only, random choice weighted slightly away from optimal scoring.
   - *Medium:* 1-ply heuristic (Carta/Dinari/7♦/Bermila/Chkobba + correct safe drop).
   - *Hard:* Heuristic + card-counting tracker (remaining unseen 7s, 6s, diamonds, card values that can sweep current table) + score-state awareness (e.g., ignore Carta if already won/lost).
   - *Expert:* Determinized **Information Set Monte Carlo Tree Search (ISMCTS)** / Expectimax over hidden deck & opponent hand samples, keeping pure C# deterministic via injectable `IRandom` for unit testing & benchmarks.

---

## 13. Multiplayer Architecture and Security

### 13.1 Authentication Lifecycle ([auth_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/core/services/auth_service.dart), [login_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/auth/presentation/pages/login_page.dart))

- **Supported Methods in `AuthService`:** Anonymous (`signInAnonymously`), Email/Password (`signUpWithEmail`, `signInWithEmail`), Google (`GoogleSignIn` → `signInWithIdToken` with hardcoded `webClientId` at L174).
- **UI Exposure:** `LoginPage` exposes **only Google and Guest** buttons. Email/Password has zero UI; `AppStrings.facebook` is unused; Terms & Privacy links are non-interactive text spans.
- **Session & Offline Edge Cases:** `SplashPage` routes offline users straight to `/home` unauthenticated (`SupabaseService.currentUserId == null`), and `LoginPage._handleGuestLogin` silently routes to `/home` on error—causing `LobbyPage` actions to fail with `'Not authenticated'`. `MainActivity` / `Info.plist` have zero `chkobba://` deep-link handlers despite `SupabaseConstants.deepLinkScheme` and `app_links`.

### 13.2 Matchmaking Lifecycle ([matchmaking_service.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/data/services/matchmaking_service.dart), [lobby_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/multiplayer/presentation/pages/lobby_page.dart))

1. **Create Match:** Host queries `profiles`, generates 6-char code, loops up to 10 times checking `_codeExists`, inserts into `matches` (referencing nonexistent `host_name`/`host_avatar` columns!).
2. **Join by Code:** Guest looks up `status='waiting'`, checks `hostId != userId`, updates `matches` with `guest_id`, `guest_name`, `guest_avatar`, `status='playing'`. **Blocked by RLS** (`guest_id` is `NULL` so `USING (auth.uid() = host_id OR auth.uid() = guest_id)` fails!).
3. **Quick Match:** Queries up to 5 waiting matches ordered oldest-first and tries only `waitingMatches.first` (if another player snipes `first`, it immediately creates a new match instead of trying entries 2..5!).
4. **Target Score Crash (`lobby_page.dart` L290):** `LobbyPage` lets players pick `[11, 16, 21]`, but `16` fails `GameConstants.isValidTargetScore(16)` and throws `ArgumentError` in `InitializeGameUseCase.execute()` when the match starts!
5. **Waiting Room Race (`lobby_page.dart` L650–678):** Host and Guest start separate 3-second local countdowns and only call `joinChannel(matchId)` when their countdown finishes. If Host finishes first and broadcasts initial `GameState` before Guest subscribes to `game:$matchId`, Guest never receives initial state and hangs indefinitely on `"Connexion en cours…"`.
6. **Stale Lobby State:** Returning from `OnlineGamePage` pops to `LobbyPage`, which still holds `_mode == _LobbyMode.waitingForOpponent` and `_createdMatch` from before navigation. No stale room expiration cleanup exists.

### 13.3 Synchronization, Authority & Information Leakage

```mermaid
sequenceDiagram
    participant H as Host Client (Untrusted Device)
    participant RT as Supabase Realtime Broadcast (game:matchId, self=true)
    participant G as Guest Client (Untrusted Device)
    participant DB as Supabase Postgres

    H->>H: InitializeGameUseCase (Host holds full shuffled deck!)
    H->>RT: broadcastGameState(toMap(forPlayer: guestId))
    Note over RT,G: LEAK: payload still contains full remaining deck[] in exact order!
    RT-->>G: GameState (or missed if Guest joined channel late!)
    G->>G: Optimistic _playCard.execute() locally
    G->>RT: broadcastAction(playedCardId, selectedCardIds)
    RT-->>H: Guest action
    alt Action rejected by Host (not turn / invalid / processing)
        H--xG: Drops silently (NO rollback state sent to Guest -> permanent desync!)
    else Action accepted by Host
        H->>RT: broadcastGameState + events (chkobba/roundEnd/gameOver)
    end
    H->>DB: finishMatch() & updateElo() from client (RLS blocks loser update!)
```

**Critical Sync & Anti-Cheat Vulnerabilities:**
1. **Deck Exposure (`game_state.dart` L449):** Even when `toMap(forPlayer: guestId)` redacts Host's hand, `deck` is transmitted in full order on every broadcast.
2. **Client-Side Host Authority:** Host executes shuffling, dealing, rules validation, scoring, `finishMatch()`, and `updateElo()` locally. A modified host client can rig decks, inspect guest's hand, falsify scores, and submit forged match results.
3. **No Sequence Numbers / Acks / State Recovery:** Broadcasts are fire-and-forget JSON blobs with no `version`/`sequenceNumber`, no idempotency keys, and no resync/rejoin API on channel reconnect.
4. **Broken Guest Optimistic Rollback (`online_game_provider.dart` L348–382):** If Host rejects `_handleGuestAction()` (L251–277, L301–305) or `broadcastAction` fails, Guest's local optimistic `_gameState` is never rolled back.
5. **Auto-Play Rule Violation (`online_game_provider.dart` L550–575):** `_handleTurnTimeout()` auto-plays `lowestCard` with `selectedCards: []`, violating mandatory capture.
6. **Silent Opponent Chkobba (`online_game_provider.dart` L494–526):** `_handleEvent` omits `case GameEvent.chkobba:`, so Guest/Host never displays Chkobba celebrations triggered via broadcast events.

### 13.4 Disconnection, Forfeit & Rematch Failures

- **Disconnection Check Does Nothing (`online_game_provider.dart` L598–615):** After 30s without opponent heartbeat, `_presenceCheckTimer` sets `_connectionStatus = ConnectionStatus.disconnected` and ignores its own comment `// Opponent disconnected — handle forfeit`—it never ends the match, updates DB, or awards victory. If Host crashes, Guest is trapped forever.
- **Forfeit & Exit Leaks (`online_game_page.dart` L903; `online_game_provider.dart` L688–697):** Exiting calls unawaited `forfeit()` without `leaveGame()`, leaving timers and channel active; `leaveGame()` fails to reset `_opponentForfeited`.
- **Rematch Broken in Three Ways (`online_game_service.dart` L66; `online_game_provider.dart` L498–505, L639–675):**
  1. `RealtimeChannelConfig(self: true)` loops back your own `GameEvent.rematchRequest`, and `_handleEvent` sets `_opponentRequestedRematch = true` without checking `playerId != myId`.
  2. If Host requests rematch first, Guest hitting rematch calls `_startRematch()`, which exits immediately (`if (!_isHost) return;`), while Host's `case GameEvent.rematchAccept:` is an empty `break;` → **permanent deadlock**.
  3. Even when Host triggers `_startRematch()`, Host creates a brand-new `matchId` in DB, never attaches `guest_id` in DB, never notifies Guest of the new `matchId`, and joins `game:$newMatchId` alone while Guest remains stranded on `game:$oldMatchId`.

### 13.5 Recommended Authoritative Multiplayer Architecture for Unity

- **Do NOT put match authority on the Host client.** Move game initialization, RNG deck shuffle, hidden-hand filtering (per-player projections omitting `deck` and opponents' hands), legal-move validation, Chkobba/score calculation, turn timers, disconnection grace/forfeit, and ELO updates onto an **authoritative server**.
- **Architecture Options & Trade-offs:**
  - *Option A (Supabase Edge Functions / Realtime + Postgres RPC):* Keeps current Supabase Postgres/Auth ecosystem; good for turn-based Chkobba (~2–4 moves/min) if using Postgres transactional `submit_move` RPC/Edge Function + private per-player channels or server-pushed hand states. Trade-off: higher turn latency (100–300ms HTTP RPC) and manual timer/disconnect worker complexity.
  - *Option B (Dedicated Authoritative Game Server: Unity NGO / Mirror / FishNet headless or Nakama / Photon Fusion Shared-to-Server):* Nakama (Go/TS modules + built-in matchmaking, rooms, ELO, leaderboards, Postgres) or Unity Gaming Services / headless C# server running the **same shared `Chkobba.Core.dll` C# rules engine**. Best long-term fit for 2v2, reconnection recovery, server turn timers, chat, tournaments, and zero duplicated rule logic.

---

## 14. Database Schema Compatibility

Comparison of [001_initial_schema.sql](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/supabase/migrations/001_initial_schema.sql) against all application references in `AuthService`, `ProfileService`, `MatchmakingService`, and `LeaderboardPage`.

| DB Object | App Code Reference (File & Lines) | Defined in `001_initial_schema.sql`? | Compatibility / Security Status |
|---|---|---|---|
| `profiles.id`, `display_name`, `avatar_url`, `elo_rating`, `games_played`, `games_won`, `total_chkobbas` | `AuthService`, `ProfileService`, `MatchmakingService`, `LeaderboardPage` | Yes (L8–16) | **Partial** — `total_chkobbas` & `highest_score` (L16) are never updated by `MatchmakingService.finishMatch` / `updateElo` |
| `profiles.gender` | `AuthService` (L78, L263, L305), `ProfileService` (L81, L133) | **NO** | **CRITICAL DRIFT:** PostgREST SELECT/UPDATE/UPSERT referencing `gender` fails against migration schema |
| `matches.id`, `match_code`, `host_id`, `guest_id`, `status`, `target_score`, `winner_id`, `host_score`, `guest_score`, `created_at`, `finished_at` | `MatchmakingService` (L55–72, L118–125, L180–187, L267–276) | Yes (L45–61) | Compatible |
| `matches.host_name`, `matches.host_avatar`, `matches.guest_name`, `matches.guest_avatar` | `MatchmakingService` (L60–64, L121–122, L184–185) | **NO** | **CRITICAL DRIFT:** `createMatch()` and `joinByCode()` write nonexistent columns |
| `matches.rematch_host`, `rematch_guest`, `parent_match_id`, `status` (`'cancelled'`, `'rematch_pending'`) | Unused anywhere in Dart | Yes (L51, L56–58) | Orphaned schema design |
| `public.leaderboard` (SQL view) | Unused (`LeaderboardPage` queries `profiles` directly) | Yes (L72–87) | Unused |
| `profiles` RLS (`UPDATE` `USING (auth.uid() = id)`) | `MatchmakingService.updateElo` updates BOTH `winnerId` & `loserId` | L101–103 | **BROKEN & INSECURE:** Blocks host updating opponent's ELO/stats, yet allows any user to overwrite their own `elo_rating`, `games_won`, etc. |
| `matches` RLS (`UPDATE` `USING (auth.uid() = host_id OR auth.uid() = guest_id)`) | `MatchmakingService.joinByCode` sets `guest_id` when `guest_id IS NULL` | L118–120 | **BROKEN:** Guest cannot join a waiting match because `guest_id` is `NULL` (`auth.uid() != host_id` and `!= NULL`) |
| `matches` RLS (`DELETE`) | `MatchmakingService.cancelMatch()` calls `.delete()` | **NO `DELETE` POLICY** | **BROKEN:** RLS default-denies all `DELETE` operations on `matches` |
| `matches` RLS (`SELECT` `USING (true)`) | `MatchmakingService` | L110–112 | Exposes all active/private room codes (`match_code`) to any public/anon query! |
| Trigger `on_auth_user_created` | `handle_new_user()` | L22–39 | Auto-inserts `profiles` row on auth signup (`SECURITY DEFINER`) |

---

## 15. Profiles, Settings and History

### 15.1 Profile Data Flow

- **Dual Source of Truth Conflict:** `AuthService` maintains `_cachedDisplayName`, `_cachedAvatarUrl`, `_gender`, `_eloRating`, `_gamesPlayed`, `_gamesWon`, `_totalChkobbas` in memory from Supabase; `ProfileService` maintains a separate copy backed by `SharedPreferences` + Supabase. UI screens mix them (`LobbyPage` reads `AuthService.displayName`, `HomePage` & `ProfilePage` read `ProfileService`, `GameSetupDialog` uses separate `SharedPreferences` key `'player_name'`).
- **Missing Account Isolation (`profile_service.dart` L11–17; `main.dart` L64–68):** `ProfileService` stores all keys unscoped (`'profile_display_name'`, etc.) and `main.dart` only calls `p.load(auth.userId!)` when `!p.loaded`. Switching users without `p.clear()` (or reading prefs during unawaited `_refreshFromSupabase`) exposes Account A's cached stats/name under Account B.
- **Avatar Handling:** Read-only from OAuth metadata (`avatar_url`); `updateAvatar` exists in services with no avatar picker/upload UI.

### 15.2 History & Statistics Flow

- **Local & Offline-Only:** `GameHistoryService` persists up to 50 `GameResult` records (`'game_history'`) and 1 `PlayerStats` object (`'player_stats'`) in unscoped `SharedPreferences`.
- **Disconnected from Online & Cloud:** Online matches update `matches` (and intend to update `profiles`), never `GameHistoryService`; offline matches never update `profiles`. History does not survive app reinstall, is not shared across devices, and is not isolated per user account.
- **Note on Duplicate Save:** Offline `GameBoardPage` guards `_gameEndScheduled` / `_showingScoreBoard`, so `saveGameResult` runs once per finished offline match—unless the UI widget triggers the bug where Human loss >= targetScore is recorded as `isHumanWinner: true`.

### 15.3 Settings Connectivity Audit ([settings_page.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/settings/presentation/pages/settings_page.dart))

| Setting in `SettingsPage` | Persistence | Connected to Gameplay / App? | Classification | Evidence |
|---|---|---|---|---|
| **Theme (Red / White)** | `SharedPreferences` (`theme_mode`) | Partially (ignored on `GameBoardPage` & `OnlineGamePage`) | **Partially operational** | `theme_provider.dart` L10, L27; `game_board_page.dart` L196; `online_game_page.dart` L159 |
| **Musique de fond** | `SharedPreferences` (`audio_music_enabled`) | Yes (`AudioService`) | **Fully operational** | `audio_service.dart` L45, L138 |
| **Volume musique** | `SharedPreferences` (`audio_music_volume`) | Yes (`AudioService`) | **Fully operational** | `audio_service.dart` L47, L154 |
| **Effets sonores** | `SharedPreferences` (`audio_sound_enabled`) | Yes (subject to SFX throttle bugs) | **Partially operational** | `audio_service.dart` L44, L133 |
| **Volume effets** | `SharedPreferences` (`audio_sfx_volume`) | Yes (`AudioService`) | **Fully operational** | `audio_service.dart` L48, L160 |
| **Vibrations (Haptics)** | `SharedPreferences` (`audio_vibration_enabled`) | Yes (`AudioService._vibrate`) | **Fully operational** | `audio_service.dart` L46, L149 |
| **Timer par tour** (`_timerEnabled`) | **None** | **No** (`GameBoardPage` & `OnlineGameProvider` always run timers) | **UI-only / Not persisted / Not connected** | `settings_page.dart` L28, L164 |
| **Durée du timer** (`_timerDuration`) | **None** | **No** (Offline hardcoded `60s`, Online hardcoded `30s`) | **UI-only / Not persisted / Not connected** | `settings_page.dart` L29, L545 |
| **Difficulté IA par défaut** (`_defaultDifficulty`) | **None** | **No** (`GameSetupDialog` hardcoded `aiMedium`) | **UI-only / Not persisted / Not connected** | `settings_page.dart` L30, L608; `game_setup_dialog.dart` L62 |
| **Réinitialiser les statistiques** | Clears `SharedPreferences` (`game_history`, `player_stats`) | Yes (local offline stats only; does not affect Supabase profile stats) | **Partially operational** | `settings_page.dart` L770–771 |
| **Voix du jeu (`gender` in `ProfilePage`)** | Prefs + broken DB `gender` column | **No** (`AudioService` never reads `gender`; 1 Chkobba file) | **Not connected** | `profile_page.dart` L521; `audio_service.dart` L233 |

---

## 16. UI/UX, Accessibility and Localization

- **Orientation & Responsiveness:** `main.dart` L30–33 locks landscape (`landscapeLeft`/`landscapeRight`), whereas `HomePage` uses fixed horizontal column widths (`450 + 280 + 200 = 930px` inside a horizontal `SingleChildScrollView`), `CardDealingAnimation` uses fixed offsets, `LobbyPage` uses fixed row spacing (`3 × 150px` cards), and `web/manifest.json` declares `"orientation": "portrait-primary"`. Portrait mobile is unsupported, and small landscape phones clip/scroll awkwardly.
- **Touch Targets & Feedback:** Table cards (`55×80`), mini close icons (`24×24`), and `LobbyPage` chips fall below standard 44–48dp ergonomic targets on phones; `GameHistoryPage` empty-state `"Jouer maintenant"` badge (L385–409) looks like a primary CTA button but has zero tap handler.
- **Visual Consistency & Theme Gaps:** `GameBoardPage` and `OnlineGamePage` hardcode dark red felt regardless of White theme; `OnlineGamePage` uses indigo card backs (`Colors.indigo`) while `CardDealingAnimation` uses crimson/gold card backs; `PlayingCardWidget` mixes French corners (`J/Q/K`), Italian face captions (`Fante/Cavallo/Re`), and English code names (`Jack/Queen/King`).
- **Localization & RTL:** Zero `flutter_localizations`, zero `.arb` / JSON resource bundles, zero Arabic (`ar`) RTL UI or `Directionality` handling, despite `GameConstants.rankNamesArabic` / `suitNamesArabic` and requirements in Fast Track, Complete, and Flutter Ultimate plans.
- **Accessibility:** Zero `Semantics` widgets, no color-blind suit pattern differentiation beyond small suit symbols, small font sizes (`7px`–`10px` badges in `GameSetupDialog`, `HomePage`, `ProfilePage`, `GameBoardPage`), and heavy reliance on emojis (`🎴`, `🃏`, `🔥`, `🏆`) which render inconsistently across OS/Unity fonts.
- **Screens to Preserve vs Redesign for Unity:**
  - *Preserve as concepts:* Landscape table layout with felt center & right capture/timer rail, Red/Gold vs White/Red Tunisian theme dichotomy, Setup BottomSheet quick-config, Round breakdown modal, 7-step interactive tutorial, Online Lobby (Quick / Create / Join), Profile & Leaderboard cards.
  - *Redesign completely in Unity:* Card drag/tap/multi-capture picker UX, animated card dealing & capture piles, 4-player cross-table seating (2v2), custom Tunisian/French card artwork, localized UI (AR RTL + FR + EN), and non-blocking async overlays.

---

## 17. Assets and Dependencies

### 17.1 Non-Audio Assets & App Icons

- `assets/images/icon.png`: `1024×1024` PNG (`2,354,889` bytes). Visually verified to depict 3 Aces + Tunisian flag emblem **with a visible `"ChatGPT"` watermark in the bottom-right corner**. Moreover, `assets/images/` is **not declared in `pubspec.yaml`** and `icon.png` has **0 references** in code.
- **Platform Icons (`android/app/src/main/res/mipmap-*`, `ios/.../AppIcon.appiconset/*`, `web/icons/*`):** Visually verified on `mipmap-xxxhdpi/ic_launcher.png`, `Icon-App-1024x1024@1x.png`, and `web/icons/Icon-512.png` to be **stock Flutter blue logo placeholders**! (`macos` and `windows` icon binaries were not visually opened and remain unverified, assumed default template unless regenerated.)
- **Fonts:** No custom font files in `assets/`; relies on system fonts.

### 17.2 Dependencies Audit ([pubspec.yaml](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/pubspec.yaml) & [pubspec.lock](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/pubspec.lock))

| Package | Constraint (`yaml`) | Locked (`lock`) | Code Usage | Status |
|---|---|---|---|---|
| `provider` | `^6.1.5+1` | `6.1.5+1` | State management across `main.dart` & pages | Active |
| `equatable` | `^2.0.7` | `2.0.7` | Value equality on `Card`, `Capture`, `Player`, `Team`, `GameState` | Active |
| `shared_preferences` | `^2.5.4` | `2.5.4` | `ThemeProvider`, `AudioService`, `ProfileService`, `GameHistoryService`, `GameSetupDialog` | Active |
| `audioplayers` | `^6.5.1` | `6.5.1` | `AudioService` | Active |
| `supabase_flutter` | `^2.8.0` | `2.12.0` | `SupabaseService`, `AuthService`, `ProfileService`, `MatchmakingService`, `OnlineGameService`, `LeaderboardPage` | Active |
| `google_sign_in` | `^6.2.2` | `6.3.0` | `AuthService.signInWithGoogle()` | Active (Android/iOS/Web platform setup incomplete) |
| `share_plus` | `^10.1.4` | `10.1.4` | **0 references** in `lib/` and `test/` | **Unused** |
| `app_links` | `^6.3.3` | `6.4.1` | **0 references** in `lib/` and `test/` | **Unused** |
| `flutter_lints` (dev) | `^3.0.0` | `3.0.2` | `analysis_options.yaml` | Active |

### 17.3 Credential Exposure & Security Secrets Audit

*(Actual secret values are intentionally omitted per security rules.)*

| Location | Credential / Identifier Type | Exposure Risk | Required Remediation |
|---|---|---|---|
| `lib/core/constants/supabase_constants.dart` L9 & L12 | Hardcoded Supabase project URL (`url`) and Supabase JWT `anonKey` | Committed to public Git history; combined with permissive `profiles` & `matches` RLS, allows direct REST/Realtime abuse from outside the app | Move public config to build-time environment injection (`--dart-define` / `.env` / Unity config asset excluded from VCS) and lock down Postgres RLS + move sensitive writes to Edge Functions / authoritative server |
| `lib/core/services/auth_service.dart` L174 | Hardcoded Google OAuth `webClientId` (`*.apps.googleusercontent.com`) | Committed to VCS; ties repository directly to owner's Google Cloud OAuth client | Externalize per-environment OAuth configuration (`--dart-define` / Unity platform build configs) and restrict OAuth origins/SHA-1 fingerprints in Google Cloud Console |

### 17.4 Platform & Release Readiness

- **Android (`android/`):**
  - `android/app/src/main/AndroidManifest.xml`: **Missing `<uses-permission android:name="android.permission.INTERNET"/>`** (present only in `debug/` and `profile/`), breaking all online features in release APKs; `android:label="Chkkoba"` typo; missing `chkobba://` deep-link intent-filter.
  - `android/app/build.gradle.kts`: Placeholder `namespace`/`applicationId` `"com.example.chkobba_tn"`; `release` build uses **debug signing config** (L37); no `google-services.json` or release keystore setup.
- **iOS (`ios/`):**
  - `ios/Runner/Info.plist`: `CFBundleDisplayName = "Chkobba Tn"`; allows Portrait orientations despite Dart landscape lock; missing `CFBundleURLTypes` (`chkobba://` & reversed Google Client ID) and `GIDClientID`; `Runner.xcodeproj` uses `com.example.chkobbaTn`.
- **macOS (`macos/`):**
  - `Release.entitlements` (and `DebugProfile.entitlements`) lack `com.apple.security.network.client` (sandboxing blocks outbound Supabase calls); bundle ID `com.example.chkobbaTn`.
- **Web (`web/`):**
  - `web/index.html` & `web/manifest.json` use default `"chkobba_tn"`, `"portrait-primary"`, `"A new Flutter project."`; `SplashPage` imports `dart:io` `InternetAddress` (crashes Web runtime check).
- **Windows / Linux:** Stock `com.example.chkobba_tn` / `chkobba_tn` 1280×720 boilerplate.

---

## 18. Test and Build Results

### 18.1 Static Analysis & Test Execution

| Check | Command | Exit Code | Actual Result |
|---|---|---:|---|
| **Toolchain Version** | `flutter --version; dart --version` | `0` | Flutter `3.44.8` (`stable`), Dart `3.12.2` (`windows_x64`) |
| **Static Analyzer** | `flutter analyze --no-pub` | `1` | **96 issues found** in 1.5s: **0 errors, 7 warnings, 89 infos** (rules: `prefer_const_constructors`: 51, `deprecated_member_use`: 18, `prefer_const_literals_to_create_immutables`: 10, `prefer_const_declarations`: 6, `unused_import`: 5, `prefer_final_fields`: 2, `unnecessary_import`: 1, `unnecessary_null_comparison`: 1, `prefer_conditional_assignment`: 1, `unused_local_variable`: 1) |
| **Automated Tests** | `flutter test --no-pub` | `1` | Failed to load `test/widget_test.dart`: Flutter tester harness aborted before test execution with `WebSocketException: Connection to 'http://127.0.0.1:61292#' was not upgraded to websocket, HTTP status code: 403` |
| **Runtime App Launch / Native Builds** | *(Not executed)* | — | Live Supabase DB state, APK/IPA/Desktop build behavior, and runtime gameplay were **not executed** (read-only audit constraints + sandbox WebSocket restriction) |

### 18.2 Analyzer Warnings Observed

1. `lib/features/auth/presentation/pages/login_page.dart:8:8` — `unused_import` (`app_dimensions.dart`)
2. `lib/features/game/domain/usecases/calculate_score_usecase.dart:4:8` — `unused_import` (`card.dart`)
3. `lib/features/game/domain/usecases/play_card_usecase.dart:4:8` — `unused_import` (`capture.dart`)
4. `lib/features/game/domain/usecases/validate_capture_usecase.dart:5:8` — `unused_import` (`game_constants.dart`)
5. `lib/features/game/presentation/pages/game_board_page.dart:239:54` — `unnecessary_null_comparison`
6. `lib/features/multiplayer/presentation/pages/online_game_page.dart:767:11` — `unused_local_variable` (`gs`)
7. `lib/features/multiplayer/presentation/providers/online_game_provider.dart:11:8` — `unused_import` (`calculate_score_usecase.dart`)

### 18.3 Test Coverage Assessment

- **Actual Coverage:** Effectively **0%** of gameplay, rules, AI, scoring, serialization, and multiplayer logic. Even `test/widget_test.dart` (18 LOC) pumps `ChkobaApp()` without calling or mocking `SupabaseService.initialize()`, whereas `AuthService()` accesses `SupabaseService.auth` in its constructor—meaning `widget_test.dart` would fail with a Supabase initialization assertion even outside the sandbox WebSocket issue.

---

## 19. Complete Bug and Technical Debt Register

### 19.1 Findings Table (Grouped by Root Cause)

| ID | Subsystem | Finding | Severity | Confidence | Evidence | Impact |
|---|---|---|---|---|---|---|
| **CHK-001** | Database / RLS | `matches` RLS `UPDATE` policy blocks guest joining (`guest_id IS NULL`), lacks any `DELETE` policy (blocks `cancelMatch`), exposes all room codes (`SELECT true`), while `profiles` RLS blocks host ELO updates on opponent yet lets any user overwrite their own ELO/stats | **P0** | Confirmed | `supabase/migrations/001_initial_schema.sql` L93–121; `matchmaking_service.dart` L180–191, L234–239, L352–362 | Online matchmaking, room cancellation, and ELO updates fail under migrated RLS; stats trivially spoofable |
| **CHK-002** | Database Schema | Schema drift: `profiles` lacks `gender` column queried/written by `AuthService` & `ProfileService`; `matches` lacks `host_name`, `host_avatar`, `guest_name`, `guest_avatar` written by `MatchmakingService` | **P0** | Confirmed | `001_initial_schema.sql` L8–19, L45–61; `auth_service.dart` L78, L263, L305; `profile_service.dart` L81, L133; `matchmaking_service.dart` L60–64, L121–122, L184–185 | Match creation/joining and gender profile updates fail on PostgREST unless live DB was altered out-of-band |
| **CHK-003** | Multiplayer / Security | Client-authoritative multiplayer & information leak: `GameState.toMap(forPlayer:)` always serializes full remaining `deck`; Host holds full shuffled deck, validates moves, calculates ELO, and submits match outcomes | **P0** | Confirmed | `game_state.dart` L432–459 (`deck` L449); `online_game_provider.dart` L153–162, L469–489 | Modified client can see entire deck, peek at cards, rig shuffles, and forge match wins/ELO |
| **CHK-004** | Rules Engine | `ValidateCaptureUseCase.isValidCapture()` omits mandatory-capture enforcement (returns `true` for empty `selectedCards`), omits `singleMatchPriority`, and omits duplicate-card checks; `CaptureValidator.findSumCombinations` / `findPossibleCaptures` expose sum combos alongside single matches | **P0** | Confirmed | `validate_capture_usecase.dart` L9–24, L65–85; `capture.dart` L125–142 | Illegal drops when capture exists and illegal sum captures when single match exists pass domain validation |
| **CHK-005** | Rules / State | `GameState.copyWith()` cannot clear nullable `lastCapturerPlayerId` or `winnerPlayerId` (`??` fallback preserves old value), breaking `startNewRound()` clearing | **P0** | Confirmed | `game_state.dart` L375, L418, L422 | Stale `lastCapturerPlayerId` leaks across rounds if no capture occurs in subsequent round |
| **CHK-006** | Rules / Lifecycle | `GameState.dealNextRound()` sets `isFinalMove: remainingDeck.isEmpty` for the entire final deal (6 turns in 2P / 12 in 4P) instead of only the final move of the round | **P0** | Confirmed | `game_state.dart` L252; `capture.dart` L337–344 | Valid Chkobba sweeps throughout the final deal are silently denied points |
| **CHK-007** | AI Engine | AI breaks core Chkobba rules: `_selectEasyMove` skips mandatory captures 70% of the time; `_findAllCaptures` ignores `singleMatchPriority` (so `medium` sorts by length and prefers sum combos) and hardcodes `isFinalMove: false` | **P0** | Confirmed | `ai_player.dart` L41–66, L190–214 (`L197`) | AI plays illegal moves that humans cannot/should not play and violates Rules Spec §11 |
| **CHK-008** | Multiplayer / Lobby | `LobbyPage` offers `targetScore = 16`, which is rejected by `GameConstants.isValidTargetScore(16)` and throws `ArgumentError` in `InitializeGameUseCase.execute()` | **P0** | Confirmed | `lobby_page.dart` L290; `game_constants.dart` L74; `initialize_game_usecase.dart` L27–32 | Selecting 16 in online lobby crashes match startup after countdown |
| **CHK-009** | Multiplayer / Rematch | Rematch broken in 3 places: `self: true` broadcast echoes `rematchRequest` onto sender (`playerId` unfiltered); Host-first rematch deadlocks (`rematchAccept` is empty `break;`, Guest returns on `!_isHost`); Host-triggered `_startRematch` switches to a new `matchId` channel without notifying or migrating Guest | **P0** | Confirmed | `online_game_service.dart` L66; `online_game_provider.dart` L498–505, L639–675 | Online rematch is completely unusable across players |
| **CHK-010** | Platform / Android | Release APK configuration incomplete: `main/AndroidManifest.xml` lacks `INTERNET` permission, uses `"Chkkoba"` typo, lacks `chkobba://` deep-link filter; `build.gradle.kts` uses `com.example.chkobba_tn` & debug release signing | **P0** | Confirmed | `android/app/src/main/AndroidManifest.xml` L1–45; `android/app/build.gradle.kts` L9, L24, L34–38 | Release Android builds fail all network/Supabase/Google calls and cannot publish to Play Store |
| **CHK-011** | Gameplay / Scoring UI | `GameBoardPage._showGameEndDialog` determines match victory via `human.score >= gameState.targetScore` instead of `winnerPlayerId` | **P1** | Confirmed | `game_board_page.dart` L826; contrast `calculate_score_usecase.dart` L62–80 | If AI beats Human past target score (e.g., 23–21), UI declares Human winner, plays victory music, and logs a win |
| **CHK-012** | Gameplay / Presentation | Chkobba popups uncoupled from authoritative `Capture.isChkobba`: offline human doesn't `await` `playCard` or check errors/finalMove; AI turn fires Chkobba whenever `tableCards.isEmpty` (fires on EVERY round end where AI plays last); online never shows opponent Chkobba (`GameEvent.chkobba` unhandled) | **P1** | Confirmed | `game_board_page.dart` L705–710, L757–760; `online_game_page.dart` L732–738; `online_game_provider.dart` L494–526 | False Chkobba celebrations & audio on final moves / round ends; silent missing celebrations online |
| **CHK-013** | Rules / Docs / UI | Incorrect & inconsistent rule text and scoreboard breakdown: `RulesPage` & `TutorialPage` swap Jack=8 / Queen=9 (engine has Q=8, J=9), conflate 7♦ with Bermila, omit Bermila (most 7s/6s), `TutorialPage` states Italian suits & 1-pt lead; `RoundScoreBoard` omits Bermila row | **P1** | Confirmed | `rules_page.dart` L43–44, L70–79; `tutorial_page.dart` L32–35, L93, L107; `round_score_board.dart` L76–101 | Players taught wrong values & scoring; scoreboard total mismatches visible breakdown when Bermila is scored |
| **CHK-014** | Multiplayer / Sync | Optimistic guest updates in `OnlineGameProvider.playCard` have no rejection/rollback path when Host drops or fails `_handleGuestAction`; no move sequence numbers or resync mechanism | **P1** | Confirmed | `online_game_provider.dart` L234–306, L340–383 | Guest & Host game states permanently diverge on race conditions or invalid optimistic plays |
| **CHK-015** | Multiplayer / Startup | Waiting room race condition: Host & Guest use independent 3s local timers before `joinChannel`; if Host broadcasts initial `GameState` before Guest subscribes, Guest hangs permanently on `"Connexion en cours…"` | **P1** | Confirmed | `lobby_page.dart` L650–678; `online_game_provider.dart` L162, L177–189 | Online matches randomly stall on load depending on network/timer skew |
| **CHK-016** | Multiplayer / Reliability | Disconnection heartbeat check sets `ConnectionStatus.disconnected` after 30s but never triggers forfeit/DB finish; Host crash leaves Guest stuck; `OnlineGamePage` exit calls `forfeit()` without `leaveGame()` and leaks timers/subscriptions; `_opponentForfeited` never reset | **P1** | Confirmed | `online_game_provider.dart` L598–615, L679–699; `online_game_page.dart` L900–905 | Abandoned games stall indefinitely without resolution and leak background timers/channels |
| **CHK-017** | Multiplayer / Timer | Online auto-play on timeout drops `lowestCard` with `selectedCards: []` (violates mandatory capture); offline `_autoPlayCard` leaves stale `_selectedTableCards` and can throw `Invalid capture` | **P1** | Confirmed | `online_game_provider.dart` L550–575; `game_board_page.dart` L120–130 | Turn timeouts execute illegal drops or fail silently |
| **CHK-018** | Features / 2v2 | 2 vs 2 team gameplay (`Team` entity) is entirely unimplemented in `GameState`, `CalculateScoreUseCase`, `AIPlayer`, `GameBoardPage`, and `OnlineGameProvider` | **P1** | Confirmed | `team.dart` (0 imports anywhere); `game_setup_dialog.dart` L254–266; `home_page.dart` L433–439 | Core 4-player product requirement does not exist in gameplay |
| **CHK-019** | Data / Profiles | `ProfileService` uses unscoped `SharedPreferences` keys, does not reload on direct user switch when `_loaded == true`, and duplicates profile logic/state with `AuthService` | **P1** | Confirmed | `profile_service.dart` L11–17, L51–57; `main.dart` L59–70; `auth_service.dart` L33–95 | Cross-account cache contamination on shared devices and stale profile UI |
| **CHK-020** | Security / Secrets | Hardcoded Supabase URL, Supabase `anonKey` JWT, and Google OAuth `webClientId` committed in source | **P1** | Confirmed | `supabase_constants.dart` L9, L12; `auth_service.dart` L174 | Secrets/identifiers exposed in repository history |
| **CHK-021** | Gameplay / UX | Hand cards play immediately on tap with silent auto-capture when table selection is empty; pre-selecting invalid table cards plays capture audio & discards selection while `GameProvider` silently swallows `StateError` | **P1** | Confirmed | `game_board_page.dart` L677–714; `online_game_page.dart` L704–741; `game_provider.dart` L116–142 | Confusing UX with no combo picker and silent turn-stall/audio desync on bad taps |
| **CHK-022** | AI Engine | `_selectExpertDrop` subtracts `card.value` (`risk -= card.value`), preferring to drop high-value cards—opposite of its comment and `_selectSafeDrop` | **P2** | Confirmed | `ai_player.dart` L280–281 (vs L239) | Expert AI discards valuable high-rank cards prematurely |
| **CHK-023** | Rules / Turn Flow | `GameState.startNewRound()` always assigns turn index `0` to Player 0 every round (never alternates dealer/first player) | **P2** | Confirmed | `game_state.dart` L183, L366 | Player 0 holds permanent first-mover bias across all rounds |
| **CHK-024** | Leaderboard / UI | `LeaderboardPage` stagger animation computes `((_controller.value - index * 0.04) / (1 - index * 0.04))`, causing division by zero / `NaN` / negative denominator once leaderboard exceeds 25 entries | **P1** | Confirmed | `leaderboard_page.dart` L49 (`.limit(50)`), L203–204 | Runtime UI crash or invisible corrupted rows at entry #26+ |
| **CHK-025** | Settings | `_timerEnabled`, `_timerDuration`, and `_defaultDifficulty` in `SettingsPage` are ephemeral widget state—never persisted and never connected to offline/online games; `GameConstants.turnTimeout` (60s) conflicts with `SupabaseConstants.turnTimeoutSeconds` (30s) | **P2** | Confirmed | `settings_page.dart` L28–30, L164, L545, L608; `game_constants.dart` L135; `supabase_constants.dart` L21 | User settings silently reset on exit and never affect matches |
| **CHK-026** | Audio | `AudioService` global 180ms throttle on single `_sfxPlayer` drops distinct back-to-back SFX; `card_deal.mp3` is 4.61s long; `chkkoba.mp3` is actually AAC-in-MP4 (`mp42`) misnamed `.mp3`; `AI` captures play `card_place.mp3`; `_playSfx` resumes paused music; no lifecycle observer | **P2** | Confirmed | `audio_service.dart` L40–41, L272–294; `game_board_page.dart` L755; `ffprobe` on `assets/audio/*` | Dropped sounds, wrong AI SFX, music unexpectedly resuming, audio format failure risk in Unity |
| **CHK-027** | Assets / Branding | `assets/images/icon.png` contains a `"ChatGPT"` watermark and is undeclared in `pubspec.yaml`; Android/iOS/Web app icons remain stock Flutter logos | **P2** | Confirmed | `assets/images/icon.png`; `pubspec.yaml` L38–39; `mipmap-xxxhdpi/ic_launcher.png`, `Icon-App-1024x1024@1x.png`, `web/icons/Icon-512.png` | Unprofessional default icons & watermarked unused icon asset; audio licensing undocumented |
| **CHK-028** | Data / History | Match history (`GameHistoryService`) is strictly local, offline-only, unscoped by account, and never syncs online matches; `GameHistoryPage` empty-state `"Jouer maintenant"` button has no tap handler | **P2** | Confirmed | `game_history_service.dart` L7–88; `game_history_page.dart` L385–409 | Online history unavailable; history lost on reinstall or device switch; dead CTA button |
| **CHK-029** | Animation | Mid-round redeals animate `tableCards` flying from deck center; `CardDealingAnimation` uses fixed pixel offsets; `GameBoardPage` & `OnlineGamePage` hardcode Red theme and ignore `ThemeProvider` | **P2** | Confirmed | `card_dealing_animation.dart` L91–99, L287–305; `game_board_page.dart` L196, L245–246; `online_game_page.dart` L159, L207 | Visual glitches on redeal, layout overflow risk on narrow screens, broken White theme in matches |
| **CHK-030** | Platform / Web & macOS | `SplashPage` imports `dart:io` `InternetAddress.lookup` (unsupported on Web); `macos` entitlements lack `com.apple.security.network.client`; `web/manifest.json` locks `portrait-primary` against landscape Dart lock; `ios` Info.plist enables Portrait | **P2** | Confirmed | `splash_page.dart` L5, L122; `macos/Runner/{Release,DebugProfile}.entitlements`; `web/manifest.json` L9; `ios/Runner/Info.plist` L32–43 | Broken Web login routing, blocked macOS Supabase networking, orientation conflicts |
| **CHK-031** | Localization & UX | Zero localization/RTL (`ar`/`en`/`fr`) infrastructure; mixed French UI, English card names, and Italian Scopa labels (`Fante`, `Cavallo`, `Re`, `Settebello`) | **P2** | Confirmed | `playing_card_widget.dart` L327–329; `round_score_board.dart` L91; `pubspec.yaml` (no `flutter_localizations`/`intl`) | Inaccessible to non-French players and Arabic-first Tunisian audience |
| **CHK-032** | Dependencies & Dead Code | `share_plus` and `app_links` declared in `pubspec.yaml` with 0 usages; `GameEndDialog` (530 LOC) and `GameRepository` (20 LOC) orphaned; `create_folders.sh` obsolete; `analyze_output.txt` junk file committed; `ProfilePage` leaks initial `TextEditingController`; `LobbyPage` leaves `_mode` stale on back-pop | **P3** | Confirmed | `pubspec.yaml` L28–29; `game_end_dialog.dart`; `game_repository.dart`; `profile_page.dart` L39–43; `lobby_page.dart` L140–151 | Bloated build/registrants, dead code confusion, minor memory leak, broken return-to-lobby UX |
| **CHK-033** | Testing & Quality | Zero domain/AI/multiplayer tests; single 18-line `widget_test.dart` omits Supabase setup; `flutter analyze --no-pub` fails exit code 1 with 96 lint issues (7 warnings, 89 infos); `flutter test` failed in local sandbox harness (HTTP 403 WebSocket) | **P1** | Confirmed (static/coverage) / Unverified (runtime widget pass) | `test/widget_test.dart`; `flutter analyze --no-pub`; `flutter test --no-pub` | Zero regression safety net for rules, scoring, AI, or sync |
| **CHK-034** | Multiplayer / Profile | `OnlineGamePage` / `RoundScoreBoard` issues: hardcoded `'VOUS'`/`'IA'` headers instead of actual player names; `RoundScoreBoard` uses cumulative score (`myPlayer.score >= opponent.score`) for round header; Guest closing round dialog early sees frozen board until Host clicks Continuer; `GameBoardPage` AI turn timer renders stale human countdown; `GameSetupDialog` omits target score `31` | **P2** | Confirmed | `round_score_board.dart` L296, L324; `online_game_page.dart` L778–791; `game_board_page.dart` L391; `game_setup_dialog.dart` L68 | Misleading online scoreboard labels, awkward round wait state, missing `31` point option |

### 19.2 Validation Index for Phase O Investigation Leads (1–24)

| Lead # | Status | Related Bug ID(s) | Verification Summary |
|---|---|---|---|
| 1 | **Verified** | CHK-005 | `GameState.copyWith` uses `??` on `lastCapturerPlayerId` & `winnerPlayerId`; `startNewRound()` fails to clear `lastCapturerPlayerId` |
| 2 | **Verified** | CHK-003 | `GameState.toMap` unconditionally broadcasts full `deck` (`L449`) |
| 3 | **Verified** | CHK-002 | `001_initial_schema.sql` `matches` omits `host_name`, `host_avatar`, `guest_name`, `guest_avatar` |
| 4 | **Verified** | CHK-002 | `001_initial_schema.sql` `profiles` omits `gender` |
| 5 | **Verified** | CHK-001 | `001_initial_schema.sql` has no `DELETE` policy on `matches` (plus blocks guest `UPDATE` & opponent ELO `UPDATE`) |
| 6 | **Verified** | CHK-004, CHK-007 | `AIPlayer._selectEasyMove` drops illegally 70% of turns; `isValidCapture` permits empty selection |
| 7 | **Verified** | CHK-004, CHK-007 | `AIPlayer._findAllCaptures` ignores `singleMatchPriority`; Medium prefers sum captures over single matches |
| 8 | **Verified** | CHK-007 | `AIPlayer._findAllCaptures` hardcodes `isFinalMove: false` (`L197`) |
| 9 | **Verified** | CHK-006 | `GameState.dealNextRound` sets `isFinalMove: remainingDeck.isEmpty` (`L252`) for the whole final deal |
| 10 | **Verified** | CHK-012 | `GameBoardPage` & `OnlineGamePage` trigger Chkobba from `tableCards.isEmpty`, firing falsely on final moves & AI round-end |
| 11 | **Verified** | CHK-013 | `RulesPage` & `TutorialPage` swap Jack=8 / Queen=9 vs `GameConstants` (Q=8, J=9) & Rules Spec |
| 12 | **Verified** | CHK-013 | `RulesPage` & `TutorialPage` misidentify 7♦ as Bermila & omit 7s/6s; `RoundScoreBoard` hides Bermila |
| 13 | **Verified** | CHK-025 | `SettingsPage` `_timerEnabled`, `_timerDuration`, `_defaultDifficulty` are unpersisted & disconnected |
| 14 | **Verified** | CHK-014 | Guest optimistic update lacks host rejection / state rollback |
| 15 | **Verified** | CHK-009 | Rematch breaks via `self: true` loopback, Host-first deadlock, and unshared `newMatch.id` channel switch |
| 16 | **Verified** | CHK-017 | `OnlineGameProvider._handleTurnTimeout` drops `lowestCard` with `selectedCards: []` |
| 17 | **Verified** | CHK-028 | `GameHistoryService` writes only offline games to local `SharedPreferences` |
| 18 | **Verified** | CHK-019 | `ProfileService` keys are not `userId`-scoped; `ProxyProvider` skips reload when `loaded == true` |
| 19 | **Verified** | CHK-026 | `AudioService._playSfx` shares 180ms throttle & 1 player across all SFX, dropping consecutive triggers |
| 20 | **Verified** | CHK-032 | `share_plus` and `app_links` declared in `pubspec.yaml` with 0 imports/usages in `lib/` & `test/` |
| 21 | **Verified** | CHK-010 | Android `main/AndroidManifest.xml` lacks `INTERNET` permission & deep links; `build.gradle.kts` uses debug signing & `com.example` |
| 22 | **Verified** | CHK-018 | `Team` model is dead code; 2v2 disabled in setup & home |
| 23 | **Verified** | CHK-033 | Only 18-line `widget_test.dart` exists (broken without Supabase init; 0 rules/AI/MP tests) |
| 24 | **Verified** | §4.2 | `create_folders.sh` differs markedly from actual `lib/` structure (`shared/`, `core/{errors,utils}`, `data/` layers absent) |

---

## 20. Missing Features Register

Everything required by the intended long-term product vision and planning PDFs that is missing or partial:

1. **4-Player 2 vs 2 Team Mode:** Cross-table seating, partner synergy, shared team capture pile, team scoring, AI partner behavior, 4-player online rooms.
2. **Authoritative Multiplayer Server:** Server-side deck/hand hiding, legal-move verification, server turn timers, graceful reconnect/rejoin snapshot recovery, disconnect-to-forfeit automation, functional rematch flow.
3. **Authentication Completeness:** Email/password UI, account upgrade (anonymous → Google/email), account switching isolation, deep-link invite opening (`chkobba://room/CODE`), Terms/Privacy screens.
4. **Cloud Match History & Replay:** Persistent cross-device online & offline history, match logs/replays, accurate profile `total_chkobbas` & `highest_score` aggregation.
5. **Interactive Capture Disambiguation:** Clear UI picker when multiple sum combinations (or multiple single matches) exist rather than silent auto-selection.
6. **Tunisian Identity & Card Artwork:** Authentic custom Tunisian-styled 40-card deck sprites/prefabs, custom table felt/wood themes, brand logo/app icon without AI watermark.
7. **Complete Animation Pipeline:** Card play arcs, multi-card capture sweep/collection, smooth 3D card flips, opponent move animations, score tally animations.
8. **Complete Audio & Localization:** Voice variants (male/female Tunisian announcer), non-throttled SFX polyphony, app lifecycle audio pause/resume, Arabic RTL + French + English localization.
9. **Social, Competitive & Accessibility Features:** Ranked leagues/seasons, tournaments, friends list, quick-chat/emojis/reactions, sound-only/colorblind/accessibility options, portrait/tablet layout adaptation.
10. **Automated Test Suite & CI/CD:** Unit tests for rules/scoring/AI, deterministic multiplayer state tests, release signing/store pipelines.

---

## 21. Unity Migration Map

### 21.1 Migration Classification Table

| Subsystem / Component | Classification | Rationale & Unity Strategy |
|---|---|---|
| **Card Model** | **PORT** | Port 40-card rank/suit/value semantics (`Q=8, J=9, K=10`) to immutable C# `struct`/`record` (`CardId`, `Suit`, `Rank`, `CaptureValue`) inside pure C# core |
| **Deck** | **PORT** | Port deterministic 40-card creation & Fisher-Yates shuffle behind `IRandomSource` (and CSPRNG server-side) |
| **Player** | **PORT** | Port player state (`SeatIndex`, `TeamId`, `Hand`, `CapturedPile`, `Chkobbas`, `Score`) into pure C# domain |
| **Teams** | **NEW / PORT** | `Team.dart` was unused; build proper `TeamState` (2 teams of 2 in 4P, or 1v1 abstraction via `Team` everywhere) into core engine from day 1 |
| **Game State** | **REDESIGN + PORT** | Redesign around explicit state machine (`Setup`, `Dealing`, `AwaitingMove`, `ResolvingMove`, `RoundEnd`, `MatchEnd`), immutable/snapshot-safe transitions, round starter rotation, and event log; fix `isFinalMove` & `lastCapturer` clearing |
| **Rules Engine** | **REDESIGN + PORT** | Unify under single pure C# `ChkobbaRulesEngine`: legal move enumeration (mandatory capture + single-match priority), exact validation, final-move Chkobba rule |
| **Capture Validation** | **PORT + FIX** | Port recursive subset-sum generator + add mandatory-capture check, `singleMatchPriority` check, duplicate-card rejection, and public view projection (`HiddenCard` masks) |
| **Scoring** | **PORT + FIX** | Port 5-category scorer (`Carta`, `Dinari`, `7♦`, `Bermila [7s→6s]`, `Chkobba`) operating uniformly on `Teams` (1v1 = teams of 1; 2v2 = teams of 2) + 2-pt lead victory check |
| **Round Lifecycle** | **PORT + FIX** | Port deal/redeal/endRound/newRound with proper dealer rotation, accurate `IsFinalCardOfRound`, and non-leaky round resets |
| **AI** | **REPLACE / REDESIGN** | Replace broken `AIPlayer` with rule-compliant C# AI reading `RulesEngine.GetLegalMoves`; keep 4 tiers culminating in card-counting + determinized ISMCTS |
| **Card Interactions** | **REDESIGN** | Build responsive Unity input (click-to-select + drag-to-table, clear capture-combo picker popup/highlight when >1 legal sum exists, drag hover previews) |
| **Animations** | **REPLACE** | Replace Flutter widget animations with Unity coroutine/tween `AnimationDirector`, `AnimationCurve` flights, 3D flip shaders/rotations, pooled `CardView` prefabs, particle Chkobba bursts, input locking |
| **Audio** | **REDESIGN (REUSE valid tracks)** | Replace `AudioService` with Unity `AudioMixer` (Music/SFX/Voice channels) + pooled `AudioSource`s; **REUSE** valid MP3 music/SFX temporarily after verifying licenses, **REPLACE** misnamed `chkkoba.mp3` & overlong 4.6s `card_deal.mp3`, add missing SFX & gender voice lines |
| **Menus** | **REDESIGN** | Preserve screen flow concepts (`Splash`, `Login`, `Home`, `Setup`, `Lobby`, `Table`, `Scoreboard`, `Profile`, `Leaderboard`, `History`, `Settings`, `Tutorial`, `Rules`), redesign UI in Unity UI Toolkit or uGUI with responsive anchors |
| **Authentication** | **REDESIGN** | Keep Supabase Auth / OAuth concept or move to unified backend auth SDK (`Supabase C#` / `Nakama` / `UGS`) with proper Google Sign-In native SDKs, Email/Pass UI, Guest upgrade, and user-scoped token/cache isolation |
| **Multiplayer** | **REPLACE** | Discard host-authoritative Broadcast prototype; implement authoritative server validation, hidden hands/deck, move sequence numbers, reconnect snapshots, server turn timers, and unified rematch rooms |
| **Database** | **REPLACE / FIX** | Fix schema drift (`gender`, normalized match participants, rematch links), fix RLS (`JOIN`, `DELETE`, remove self-ELO write), move match/ELO mutation to server-side RPC/Edge/Server |
| **History** | **REDESIGN** | Unify offline & online match history behind an `IMatchHistoryRepository` (local JSON/SQLite cache scoped by `userId` + cloud sync for online/authenticated matches) |
| **Profiles** | **REDESIGN** | Consolidate `AuthService`/`ProfileService` split into single `PlayerProfileRepository` keyed by `userId`, backed by authoritative DB stats |
| **Leaderboard** | **PORT + FIX** | Query authoritative `leaderboard` view / server RPC with pagination and safe UI rendering (no stagger crash) |
| **Settings** | **REDESIGN** | Create persistent `GameSettingsService` actually wired to `AudioMixer`, `Haptics`, `TurnTimer` (offline default), `DefaultAIDifficulty`, `Theme`, and `Language` |
| **Localization** | **NEW** | Implement Unity Localization package (or custom key-based table) supporting `ar` (RTL text shaping/layout mirroring), `fr`, and `en` from launch |
| **Card & Icon Art** | **REPLACE / NEW** | Do **not** reuse `icon.png` (ChatGPT watermark) or default Flutter logos; commission/create bespoke Tunisian card sprites, table art, and store icons |

### 21.2 Recommended Unity C# Architecture

Enforce strict assembly boundaries using `.asmdef` files so the gameplay core can be tested via `dotnet test` / Unity EditMode tests in milliseconds and shared directly with a C# server if desired:

```mermaid
flowchart TB
    subgraph Core["Chkobba.Core (.asmdef — Pure C#, NO UnityEngine)"]
        Domain["Domain Models<br/>Card, Deck, Player, Team, GameStateSnapshot"]
        Rules["Rules & Validation<br/>ChkobbaRulesEngine, CaptureFinder, Scorer"]
        Loop["Match Engine<br/>MatchController, DomainEvent Stream"]
        AI["Chkobba.AI (.asmdef)<br/>IAIPlayer, LegalHeuristics, ISMCTS"]
        AI --> Rules
        Loop --> Rules
        Rules --> Domain
    end

    subgraph Services["Chkobba.Services (Pure C# / Interfaces + Impl)"]
        Ports["ISettingsRepo, IProfileRepo, IHistoryRepo, IAuthProvider, INetworkTransport"]
        Net["Authoritative Client Adapter / Local Loopback Server"]
        Net --> Loop
    end

    subgraph UnityApp["Chkobba.Unity (MonoBehaviours & Presentation)"]
        Flow["GameSessionCoordinator<br/>Subscribes to DomainEvents"]
        Anim["AnimationDirector + ObjectPool<CardView>"]
        Input["CardInputController<br/>Drag / Tap / Combo Selector"]
        Audio["AudioManager (AudioMixer + Pooled AudioSources + Haptics)"]
        UI["UI Screens (uGUI / UI Toolkit + Localization RTL/LTR)"]
    end

    UnityApp --> Core
    UnityApp --> Services
```

- **Backend Trade-Off Summary (for Prompt 02 Decision):**
  - *Keep & Fix Supabase (C# SDK + Postgres RLS + Edge Functions / RPC + Realtime):* Low migration friction for existing Supabase project & SQL schema, zero server hosting fees initially, great for profiles/leaderboards/history; requires moving turn validation & deck RNG into Edge Functions / Postgres RPC and designing turn-timer/disconnect workers carefully.
  - *Adopt Nakama (Open-source C#/Go/TS Game Server + Postgres):* Built-in authoritative match handler (ideal for running server-side timers, disconnect grace windows, rematch rooms, ELO, matchmaking, chat, tournaments); adds self-hosting or Heroic Cloud ops cost.
  - *Unity Gaming Services (Lobby/Relay/NGO) + External DB:* Smooth Unity integration, but Relay/Host-client still exposes deck state to the host unless running Dedicated Server (Multiplay), which adds per-CCU hosting cost for a lightweight card game.

---

## 22. Prioritized Development Roadmap

Dependency-aware phased plan from pure C# domain foundation to competitive online release (no arbitrary time estimates):

| Phase | Task ID | Related Bug IDs | Priority | Dependencies | Expected Result | Acceptance Criteria | Required Tests |
|---|---|---|---|---|---|---|---|
| **Phase 0: Governance & Spec Lock** | `ROAD-001` | CHK-006, CHK-013, CHK-020, CHK-023 | P0 | None | Locked rules specification & secret hygiene | Owner confirms §23 rules decisions; legacy hardcoded credentials rotated & removed from future config | Manual checklist sign-off |
| **Phase 1: Pure C# Core Engine** | `ROAD-002` | CHK-004, CHK-005, CHK-006, CHK-018, CHK-023 | P0 | `ROAD-001` | Pure C# `Chkobba.Core` assembly (`Card`, `Deck`, `Team`, `GameState`, `RulesEngine`, `Scorer`) | Zero `UnityEngine` refs; supports 2P (1v1) & 4P (2v2); mandatory capture + single-match priority enforced; accurate `IsFinalCardOfRound`; round starter alternates; clean state reset | 100% branch unit tests for deck (40 unique cards), captures, priorities, Chkobba, final-move rule, Bermila 7s/6s ties, 2v2 team scoring, 2-pt win lead |
| **Phase 1: Rule-Compliant AI** | `ROAD-003` | CHK-007, CHK-022 | P0 | `ROAD-002` | Deterministic C# `Chkobba.AI` (`Easy`, `Medium`, `Hard`, `Expert`) | All tiers pull exclusively from `RulesEngine.GetLegalMoves`; fixed drop-risk math; team-aware evaluation; seeded RNG support | Automated AI legality stress test (1,000+ simulated games with 0 rule violations) + tier win-rate benchmark |
| **Phase 2: Unity Vertical Slice (Offline)** | `ROAD-004` | CHK-011, CHK-012, CHK-021, CHK-029, CHK-034 | P0 | `ROAD-002`, `ROAD-003` | Playable offline 1v1 & 2v2 Unity scene | Event-driven `AnimationDirector` (deal, flip, play arc, capture sweep, final sweep, Chkobba VFX); interactive combo disambiguation UI; accurate end/round scoreboard showing all 5 categories incl. Bermila; theme support | PlayMode tests for deal/play/capture/combo-picker/round-end/game-end flows |
| **Phase 2: Audio, Settings & Local Persistence** | `ROAD-005` | CHK-025, CHK-026, CHK-028 | P1 | `ROAD-004` | Unity `AudioManager`, persistent `SettingsService`, `userId`-scoped `HistoryService` | Pooled SFX polyphony; valid `.wav`/`.ogg` assets (replacing misnamed `chkkoba.mp3` & 4.6s `card_deal.mp3`); app pause/resume handling; settings (`timerEnabled`, `timerDuration`, `defaultDifficulty`, audio, theme) persisted & wired to game | EditMode serialization tests + PlayMode settings-wiring & audio mute/pause tests |
| **Phase 3: Art, Localization & Polish** | `ROAD-006` | CHK-027, CHK-031 | P1 | `ROAD-004` | Original Tunisian card/table art, icon set, `ar` (RTL) / `fr` / `en` localization, Tutorial & Rules rewrite | Zero watermarked or Flutter-default icons; responsive landscape UI across phone/tablet ratios; accurate rules/tutorial text matching `ROAD-001` | Snapshot/UI tests across aspect ratios & `ar`/`fr`/`en` locales |
| **Phase 4: Backend & Authoritative Multiplayer** | `ROAD-007` | CHK-001, CHK-002, CHK-003, CHK-008, CHK-009, CHK-014, CHK-015, CHK-016, CHK-017 | P0 | `ROAD-002` | Fixed DB schema + strict RLS + authoritative match server running `Chkobba.Core` | Hidden hands & deck never leave server; server validates moves, timers, disconnects, forfeits, ELO, and rematch rooms; guest join/cancel/rematch verified; `targetScore` validated (`11/21/31`) | Integration tests for auth, matchmaking race conditions, invalid-move rejection, deck invisibility, disconnect timeout, rematch migration, RLS penetration checks |
| **Phase 5: Accounts, Profiles, Leaderboard & Release** | `ROAD-008` | CHK-010, CHK-019, CHK-024, CHK-028, CHK-030, CHK-032, CHK-033 | P1 | `ROAD-005`, `ROAD-006`, `ROAD-007` | Unified `ProfileRepository`, cloud+local history, safe paginated leaderboard, store-ready Android/iOS builds | Account switch clears prior user cache; Android manifest/signing/package ID configured; iOS/Web/Desktop configs finalized; CI running core + integration tests | End-to-end soak tests, device matrix smoke checks, store pre-submission validation |

---

## 23. Open Questions and Unresolved Decisions

1. **Definition of "Final Move" for Chkobba (`CHK-006`):** `Chkobba_Game_Logic_and_Rules_Specification.pdf` (§6.3) states *"A Chkobba cannot be scored on the final move of a round."* Does the owner intend this strictly for the **very last card played in the round** (the 40th card, when all hands and deck are empty), or for the **final round of hands (last 3 cards per player)**?
2. **Round Starter / Dealer Rotation (`CHK-023`):** Should the starting player alternate every round (`(roundNumber - 1) % playerCount`), or always be the non-dealer / winner of previous round?
3. **Target Score Options:** Should online & offline offer `11, 21, 31` (matching `GameConstants` & Rules Spec) or include `16` (currently present in `LobbyPage`)?
4. **Bermila / 7 of Diamonds Nomenclature (`CHK-013`):** Confirm preferred localized labels in Arabic, French, and English (e.g., *El Haya / 7 de Carreau / 7 of Diamonds* vs *Bermila / Most 7s*) so Rules, Tutorial, and Scoreboard match 100%.
5. **Traditional Initial-Table Edge Case (Unaddressed in Spec):** In some Tunisian Chkobba variants, if the initial 4 table cards include 3 or 4 Kings / identical cards or sum rules at deal time, is a redeal triggered? Not currently in Rules Spec or code.
6. **Live Supabase Instance Drift (`CHK-001`, `CHK-002`):** Were `gender` and `host_name`/`guest_name`/avatar columns added manually in the live Supabase Dashboard outside `001_initial_schema.sql`, or are those calls currently failing against production? (Not probed during read-only audit.)
7. **Target Unity Backend Choice:** Decide between (a) Hardened Supabase (Edge Functions / Postgres RPC + Realtime), (b) Nakama authoritative server + C#/TS runtime, or (c) Dedicated C# server sharing `Chkobba.Core.dll` (e.g., Mirror/NGO/custom WebSocket).
8. **Credential Rotation (`CHK-020`):** Should the current Supabase anon key / project and Google OAuth `webClientId` be rotated or replaced with a clean production environment for the Unity build?
9. **Audio Asset Licensing & Scope:** Confirm provenance/commercial rights for the 9 existing audio files (especially the 2 music tracks and `chkkoba.mp3`), and confirm whether female/male voice lines will be recorded for Unity.

---

## 24. Handoff Instructions for Prompt 02

```yaml
handoff_version: "1.0"
source_audit: "audit/PROJECT_DISCOVERY_REPORT.md"
audited_commit: "3ad578703888d134464b5c532a48745ecc508426"
target_engine: "Unity (C#)"
current_engine: "Flutter/Dart 3.44.8 / 3.12.2 (DO NOT migrate directly as-is)"

confirmed_critical_blockers:
  - id: CHK-001
    summary: "Supabase RLS blocks guest joinByCode, blocks cancelMatch delete, blocks opponent ELO update, and allows self-ELO tampering."
  - id: CHK-002
    summary: "Migration 001_initial_schema.sql lacks profiles.gender and matches.{host_name,host_avatar,guest_name,guest_avatar} used by app code."
  - id: CHK-003
    summary: "Online mode is host-client-authoritative and GameState.toMap() leaks full deck[] order to guests."
  - id: CHK-004
    summary: "ValidateCaptureUseCase.isValidCapture() does not enforce mandatory capture or singleMatchPriority."
  - id: CHK-005
    summary: "GameState.copyWith() cannot clear nullable lastCapturerPlayerId or winnerPlayerId."
  - id: CHK-006
    summary: "GameState.dealNextRound() sets isFinalMove=true for all turns of the final deal rather than final move."
  - id: CHK-007
    summary: "AIPlayer violates mandatory capture (Easy 70%), singleMatchPriority (Medium+), and inverts Expert drop card-value sign."
  - id: CHK-008
    summary: "LobbyPage offers targetScore=16 which throws ArgumentError in InitializeGameUseCase."
  - id: CHK-009
    summary: "Online rematch fails via self:true echo bug, Host-first deadlock, and unshared new matchId channel switch."
  - id: CHK-010
    summary: "Android main manifest lacks INTERNET permission; release build uses debug signing and com.example ID."

other_confirmed_finding_ids:
  - CHK-011 # Offline game-end winner check ignores winnerPlayerId
  - CHK-012 # Chkobba celebrations fire on tableCards.isEmpty (AI round-end / final move); online opponent Chkobba missing
  - CHK-013 # RulesPage/TutorialPage swap J/Q values & misdefine Bermila; RoundScoreBoard omits Bermila
  - CHK-014 # Guest optimistic update lacks host rejection/rollback
  - CHK-015 # WaitingRoom 3s countdown causes initial GameState broadcast race
  - CHK-016 # Presence timeout never forfeits; online exit leaks timers/channels
  - CHK-017 # Online timeout auto-play violates mandatory capture
  - CHK-018 # Team (2v2) model unused in gameplay
  - CHK-019 # ProfileService prefs lack userId scoping & duplicate AuthService
  - CHK-020 # Hardcoded Supabase URL/anonKey and Google webClientId in VCS
  - CHK-021 # Tap-to-play lacks combo disambiguation & swallows StateError after playing audio
  - CHK-022 # Expert drop sign inverted
  - CHK-023 # Round starter never rotates
  - CHK-024 # LeaderboardPage animation divides by <=0 at index >= 25
  - CHK-025 # SettingsPage timer & AI difficulty are unpersisted UI-only state
  - CHK-026 # AudioService global 180ms throttle drops SFX; chkkoba.mp3 is AAC-in-MP4; card_deal.mp3 is 4.61s
  - CHK-027 # assets/images/icon.png has ChatGPT watermark & undeclared; platform icons are stock Flutter logos
  - CHK-028 # GameHistoryService is local-only/offline-only; empty CTA button has no handler
  - CHK-029 # Redeal animates existing tableCards; game boards ignore White theme
  - CHK-030 # SplashPage dart:io lookup breaks Web; macOS lacks network.client entitlement
  - CHK-031 # Zero l10n / Arabic RTL; mixed FR/EN/IT terms
  - CHK-032 # share_plus, app_links, GameEndDialog, GameRepository unused; create_folders.sh obsolete
  - CHK-033 # 0 rules/AI/MP tests; widget_test.dart lacks Supabase init; 96 analyzer issues
  - CHK-034 # Hardcoded VOUS/IA labels, early guest round-end freeze, missing targetScore 31 in setup

required_architecture_decisions:
  - "Isolate Chkobba.Core as a pure C# assembly (.asmdef with zero UnityEngine dependency) reusable across Unity client, EditMode/dotnet tests, and C# server."
  - "Represent 1v1 and 2v2 uniformly via Team entities in Chkobba.Core from Day 1."
  - "Drive Unity animations, audio, and UI strictly from immutable domain events emitted by Chkobba.Core (never infer Chkobba/redeal from visual table emptiness)."
  - "Replace host-client-authoritative broadcast with server-authoritative move validation, hidden hands/deck, server turn timers, and unified rematch state."
  - "Adopt Unity Localization (AR RTL + FR + EN) and responsive anchor-based layouts."

unity_migration_next_actions:
  1: "Resolve §23 Open Questions (especially isFinalMove scope, dealer rotation, target scores, and target multiplayer backend)."
  2: "Scaffold Unity solution + Chkobba.Core pure C# class library and test project."
  3: "Implement & 100%-test Card, Deck, Team, GameState, RulesEngine (mandatory capture + singleMatchPriority), and 5-category Scorer (incl. Bermila)."
  4: "Implement rule-compliant C# AI tiers + automated 1,000-game legality/winrate verification suite."
  5: "Build Unity Presentation (CardView pool, AnimationDirector, interactive combo-picker UX, AudioMixer, Settings, Localization) and Server/DB fixes."

constraints_for_prompt_02:
  - "Do not port Flutter bugs (CHK-001 through CHK-034) into C#."
  - "Do not carry assets/images/icon.png (ChatGPT watermark) or misnamed chkkoba.mp3 into Unity as-is."
  - "Keep all API keys/credentials out of tracked source files."
  - "Maintain strict read/write separation between pure C# domain and Unity MonoBehaviours."
```
