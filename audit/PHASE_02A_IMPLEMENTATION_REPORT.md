# Phase 02A Implementation Report — Core Rules, State Integrity & Domain Tests

**Date:** 2026-12-04  
**Scope Completed:** Milestone `02A` ONLY (no changes to AI strategy, UI, animations, Flame installation, audio, localization, Supabase/backend, or release builds)  
**Branch / HEAD Commit:** `main` (`3ad578703888d134464b5c532a48745ecc508426 | 2026-04-10 11:04:49 +0100 | third commit`)  
**Related Roadmap & Architecture Docs:**
- [PROJECT_DISCOVERY_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PROJECT_DISCOVERY_REPORT.md)
- [FLAME_TECHNICAL_ASSESSMENT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/FLAME_TECHNICAL_ASSESSMENT.md)
- [FLUTTER_IMPLEMENTATION_ROADMAP.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/FLUTTER_IMPLEMENTATION_ROADMAP.md)

---

## 1. Executive Summary

Milestone `02A` hardened the pure-Dart Chkobba domain layer and established a dedicated domain unit-test suite under `test/features/game/domain/`:

1. **Authoritative Capture Legality (`CHK-004`):** Unified capture discovery and validation inside `CaptureValidator` and delegated `ValidateCaptureUseCase` directly to it, eliminating rule divergence and enforcing mandatory capture, single-match priority, `>= 2` sum cardinality, duplicate rejection, table membership, active-hand validation, and strict Chkobba set verification.
2. **GameState Clear Semantics & Round Reset (`CHK-005`):** Added sentinel-based `_unset` handling plus `clearLastCapturer` / `clearWinner` flags to `GameState.copyWith()`, and fixed `Player.resetForNewRound()` to clear `isCurrentTurn: false` so new rounds never inherit stale `lastCapturerPlayerId`, `winnerPlayerId`, or dual-active turn flags.
3. **Final-Move Chkobba Precision (`CHK-006`):** Replaced the coarse `remainingDeck.isEmpty` final-deal flag with centralized `FinalMoveRule` (`FinalMoveRule.finalCardOfRound` provisionally) and `GameState.computeIsFinalMove()` / `isFinalMoveForCurrentPlay`, so Chkobba is suppressed **only** on the actual final card of the round.
4. **State Transition Hardening & Provisional Policies (`CHK-008`, `CHK-023`):** Verified target scores `[11, 21, 31]` (`defaultTargetScore = 21`, `16` rejected in domain validation), isolated the round-starter rule behind `GameState.resolveStartingPlayerIndex(...)` returning `0` provisionally, and ensured rejected moves throw `StateError` without mutating state and `endRound()` cannot collect remaining table cards twice.
5. **Domain Static Analysis:** Reduced repo-wide `flutter analyze --no-pub` issues from `96` (`0 errors, 7 warnings, 89 infos`) to `91` (`0 errors, 4 warnings, 87 infos`), with **0 issues** (`No issues found!`) across `lib/features/game/domain/` and `test/features/game/domain/`.
6. **Execution Blocker in Sandbox Environment:** All 4 new domain test files compile cleanly in Dart/Flutter static analysis, and compilation succeeded once rank constants were corrected, **but `flutter test --no-pub` could not run test assertions to completion in this sandbox environment** because `flutter_tester` loopback WebSocket startup is rejected with `HTTP status code: 403` due to the active sandbox proxy environment.

---

## 2. Files Changed & Created in Milestone 02A

### 2.1 Planning & Assessment Deliverables
- [FLAME_TECHNICAL_ASSESSMENT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/FLAME_TECHNICAL_ASSESSMENT.md) — Evaluates Flutter native animations vs. an optional board-scoped Flame `GameWidget` for Milestone `02E`. Flame is **not** installed in `02A`.
- [FLUTTER_IMPLEMENTATION_ROADMAP.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/FLUTTER_IMPLEMENTATION_ROADMAP.md) — Maps all `CHK-001` through `CHK-034` findings across Milestones `02A`–`02H`.
- [PHASE_02A_IMPLEMENTATION_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PHASE_02A_IMPLEMENTATION_REPORT.md) — This report.

### 2.2 Domain Production Changes
| File | Key Changes | Findings Addressed |
|---|---|---|
| [capture.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/entities/capture.dart) | Hardened `Capture.isValid()` (`capturedCards.isEmpty && !isChkobba` for drops; `>= 2` distinct cards for sums). Expanded `CaptureValidator` into the single source of truth with `findLegalSumCombinations`, `hasAnyCapture`, `isValidCaptureSelection`, `getBestCapture`, and set-checked `isChkobba`. | `CHK-004` |
| [validate_capture_usecase.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/usecases/validate_capture_usecase.dart) | Removed duplicated recursive combination code and unused `game_constants.dart` import. Delegated `findPossibleCaptures`, `createCapture`, `isValidCapture` (adding optional `playerHand` parameter while preserving existing 3-argument callers), and `getBestCapture` to `CaptureValidator`; `createCapture` now throws `StateError` on illegal selections. | `CHK-004` |
| [player.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/entities/player.dart) | Fixed `Player.resetForNewRound()` to explicitly set `isCurrentTurn: false` alongside clearing `hand`, `capturedCards`, and `chkobbas`. | `CHK-005` / turn integrity |
| [game_state.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/entities/game_state.dart) | Added sentinel `_unset` + `clearLastCapturer` / `clearWinner` in `copyWith()`. Added `FinalMoveRule`, `computeIsFinalMove`, `isFinalMoveForCurrentPlay`, and synchronized `isFinalMove` across `dealInitialCards`, `dealNextRound`, `playCard`, `nextTurn`, `endRound`, `startNewRound`, `endGame`. Isolated `resolveStartingPlayerIndex`. Hardened `playCard`, `endRound`, `dealInitialCards`, `dealNextRound` phase/card/Chkobba checks and cleaned `const []` literals. | `CHK-004`, `CHK-005`, `CHK-006`, `CHK-023` |
| [play_card_usecase.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/usecases/play_card_usecase.dart) | Removed unused `capture.dart` import; passes `playerHand: gameState.currentPlayer.hand` to `validateCaptureUseCase.isValidCapture` and `createCapture`; uses `gameState.isFinalMoveForCurrentPlay` for final-move Chkobba suppression. | `CHK-004`, `CHK-006` |
| [calculate_score_usecase.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/domain/usecases/calculate_score_usecase.dart) | Removed unused `../entities/card.dart` import (`warning`). Scoring & 2-pt lead victory logic verified without rewrite. | Analyzer hygiene |

### 2.3 Pure-Dart Domain Unit Test Suite Created (`CHK-033`)
1. [card_and_deck_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/game/domain/card_and_deck_test.dart) — 40-card composition, rank exclusions (`8, 9, 10`), Tunisian value mapping (`Ace=1, 2-7, Q=8, J=9, K=10`), special card flags, shuffle conservation, invalid card errors, `toMap`/`fromMap` serialization roundtrip, target score `[11, 21, 31]` validation (`CHK-008`).
2. [capture_validation_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/game/domain/capture_validation_test.dart) — Single captures, sum captures, `singleMatchPriority` enforcement, mandatory capture enforcement, drop-only-when-no-capture rule, duplicate selection rejection, off-table card rejection, out-of-hand rejection, malformed `Capture` rejection, `findPossibleCaptures` vs `isValidCapture` agreement invariant, and `isChkobba` edge cases (`CHK-004`).
3. [game_state_lifecycle_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/game/domain/game_state_lifecycle_test.dart) — `InitializeGameUseCase` player count / target score (`16` rejected, `[11, 21, 31]` accepted), `copyWith` sentinel clearing (`lastCapturerPlayerId`, `winnerPlayerId`), `startNewRound` state & turn-flag reset (`CHK-005`), deterministic 40-card 2-player and 4-player round loops verifying `isFinalMove` stays `false` through early final-deal turns and flips `true` only on the last card (`CHK-006`), final-deal valid Chkobba vs final-card Chkobba suppression, card conservation across all transitions, rejected-move state immutability, forged-Chkobba rejection, and single-collection enforcement on `endRound`.
4. [calculate_score_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/game/domain/calculate_score_test.dart) — All 5 scoring categories (Carta, Dinari, 7♦, Bermila 7s + 6s tiebreaker + full tie, Chkobba), Carta/Dinari ties (`20-20`, `5-5`), 2-point lead check (`checkWinner`), and end-to-end `PlayCardUseCase` continuation on 1-point lead (`roundEnd`) vs victory on `>= 2`-point lead (`gameEnd`).

### 2.4 Preserved Pre-Existing Owner Changes
All owner uncommitted modifications from Phase 01 remain untouched (`pubspec.yaml`, `pubspec.lock`, 7 generated plugin registrant files under `linux/`, `macos/`, `windows/`, and [PROJECT_DISCOVERY_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PROJECT_DISCOVERY_REPORT.md)).

---

## 3. Provisional Rules Decisions & Owner Confirmation Items

1. **Final-Move Chkobba Policy (`CHK-006` — `GameState.finalMoveRule`):**
   - **Provisional 02A behavior:** `FinalMoveRule.finalCardOfRound` suppresses Chkobba **only** on the actual final card played in the round (`deck.isEmpty && totalCardsInHands == 1`), so a player who sweeps the table earlier in the final deal still earns Chkobba.
   - **Action for Owner:** Confirm whether this matches the intended rule (`finalCardOfRound`) or whether the entire final deal should block Chkobba (`FinalMoveRule.entireFinalDeal`).
2. **Round Starter / Dealer Rotation (`CHK-023` — `GameState.resolveStartingPlayerIndex`):**
   - **Provisional 02A behavior:** Preserves index `0` starting every round, isolated behind `GameState.resolveStartingPlayerIndex(...)`.
   - **Action for Owner:** Confirm whether multi-round matches should alternate/rotate starter (`(roundNumber - 1) % players.length`) in a subsequent milestone (`02C`/`02D`/`02F`).

---

## 4. Verification Results

### 4.1 Static Analysis (`flutter analyze --no-pub`)
- **Targeted Domain & Test Scope:**
  `flutter analyze --no-pub lib/features/game/domain/ test/features/game/domain/`
  - **Exit Code:** `0`
  - **Result:** `No issues found! (ran in 1.2s)`
- **Full Repository Scope:**
  `flutter analyze --no-pub`
  - **Exit Code:** `1` (pre-existing repository warnings/infos outside `02A` scope)
  - **Result:** `91 issues found. (ran in 1.4s)` -> `0` errors, `4` warnings, `87` infos (down from Phase 01 baseline of `96` issues: `0` errors, `7` warnings, `89` infos).

### 4.2 Automated Test Execution (`flutter test --no-pub`)
- `flutter test --no-pub test/features/game/domain/` (and each of the 4 test files individually)
  - **Exit Code:** `1`
  - **Observed Result:** All 4 domain test files compile cleanly in static analysis and during Dart compilation (`0` compile errors after fixing `GameConstants` rank references), **then fail before executing assertions** inside `flutter_tester` startup:
    `Shell: Exception: WebSocketException: Connection to 'http://127.0.0.1:<port>#' was not upgraded to websocket, HTTP status code: 403`
  - **Root Cause:** Local sandbox environment variables (`http_proxy` / `https_proxy` set to `http://127.0.0.1:49703`) intercept `127.0.0.1` loopback VM service WebSocket connections. Following security/sandbox guidelines, proxy variables were **not** altered or bypassed.
  - **Owner Action Required:** Run `flutter test --no-pub test/features/game/domain/` on an unrestricted local Flutter shell or CI runner to record runtime pass/fail status of all test assertions.

---

## 5. Exact Handoff State & Next Recommended Milestone

- **Current State:** Milestone `02A` domain code and test suite are complete, statically clean (`0` analyzer issues in `lib/features/game/domain/` and `test/features/game/domain/`), and uncommitted on `main` alongside pre-existing owner files.
- **Recommended Next Milestone:** **Milestone `02B` — AI Legality, Strategy, and Difficulty Balancing** (`CHK-007`, `CHK-022`, `CHK-033` AI tests), once the owner reviews Milestone `02A` changes, confirms the two provisional rule decisions in §3, and executes `flutter test --no-pub test/features/game/domain/` locally.
