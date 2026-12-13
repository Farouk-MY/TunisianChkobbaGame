# Flame Engine Technical Assessment — Tunisian Chkobba Game

**Date:** 2026-12-04  
**Scope:** Milestone 02A Pre-Integration Technical Assessment (Evaluation Only — Flame is **NOT** installed in 02A)  
**Target Stack:** Flutter `3.44.8` / Dart `3.12.2` (`pubspec.yaml` SDK `>=3.0.0 <4.0.0`)

---

## 1. Executive Decision

**Decision for Milestone 02A–02D:** **Do NOT install Flame.** Keep the pure Dart domain layer engine-agnostic and stabilize gameplay rules, AI, offline interactions, scoreboard accuracy, and 2v2 teams using standard Flutter widgets and `Provider`.

**Decision for Milestone 02E (Visual & Animation Polish):** **Conditionally evaluate a scoped Flame `GameWidget` strictly for the gameplay card table canvas**, only if Flutter's native `AnimationController` + `Overlay`/`Stack` + `CustomPainter` orchestration demonstrates measurable frame-drop or complexity limits once Milestone 02C (UX/interaction correctness) and 02D (2v2 layout) are complete.

---

## 2. Current Animation & Rendering Baseline in the Repository

From `audit/PROJECT_DISCOVERY_REPORT.md` (§10, §16, §17):

- **Current Board Rendering:** `GameBoardPage` (`891` LOC) and `OnlineGamePage` (`1,010` LOC) render cards using Flutter `Stack`, `Row`, `Wrap`, `Transform`, `DragTarget`, `LongPressDraggable`, and `AnimatedContainer`.
- **Current Animation Problems Identified:**
  1. `CardDealingAnimation` (`440` LOC) is a full-screen blocking overlay using hardcoded screen pixel offsets (`72`, `82`, `52`) rather than actual card slot coordinates.
  2. Cards snap instantaneously on play, capture, opponent moves, and round-end table sweeps (no hand→table or table→pile flight trajectories).
  3. `ChkobbaPopup` (`383` LOC) uses 4 `AnimationController`s + `_ConfettiPainter`, but its trigger logic is decoupled from authoritative domain events (`CHK-012`).
  4. `GameBoardPage` and `OnlineGamePage` mix UI input state (`_selectedTableCards`), Provider state, and visual animations directly inside `StatefulWidget` `build()` methods.

Crucially, **none of the existing animation defects are caused by a lack of Flame**. They are caused by missing event-driven domain signals, missing flight-coordinate calculation (`RenderBox` / `GlobalKey` or normalized board layout), and hardcoded overlay triggers.

---

## 3. Technical Comparison: Native Flutter vs. Scoped Flame (`GameWidget`)

| Criterion | Native Flutter (`AnimationController` + `Stack` + `CustomPainter`) | Scoped Flame (`GameWidget` on Table Area Only) |
|---|---|---|
| **Dependency Footprint** | Zero new dependencies; zero risk of transitive conflicts with `supabase_flutter`, `audioplayers`, `google_sign_in` | Adds `flame` (plus `vector_math` / `ordered_set`, etc.); requires pinning stable release compatible with Dart `3.12.2` / Flutter `3.44.8` |
| **App Screens, Dialogs, Auth, Forms, RTL** | Native strength; already built in Flutter | **Unsuitable** for full app; Flame would still require Flutter overlays for menus, settings, Arabic RTL text, and dialogs |
| **Multi-Card Curved Flights & Overlapping Z-Order** | Achievable via a dedicated `FlightOverlay` (`Overlay` / `Stack` + `Tween` + `GlobalKey` slot anchors), though complex to coordinate concurrently | Native `Component` tree, `MoveAlongPathEffect` / `SequenceEffect`, `RotateEffect`, `ScaleEffect`, and automatic `priority` z-ordering handle concurrent card flights cleanly |
| **Particle Effects (Chkobba Sweeps, Sparks)** | Requires manual `CustomPainter` particle loops (already partially done in `ChkobbaPopup` and `GameEndDialog`) | Built-in `ParticleSystemComponent` (`AcceleratedParticle`, `CircleParticle`, `SpriteParticle`) at fixed-step tick |
| **Card Art & Flip Shaders** | Works with vector widgets (`PlayingCardWidget`) or SVG/PNG assets + `Matrix4.rotationY` | Works best once bespoke sprite sheets / card images are produced (replaces procedural widget cards inside the board) |
| **State Integration with `Provider`** | Direct (`Consumer` / `Selector` / event stream listeners inside Flutter widgets) | Requires an explicit adapter syncing `GameProvider` / `OnlineGameProvider` domain events into `ChkobbaFlameGame` and forwarding tap/drag intents back |
| **Testing & Maintenance Complexity** | Familiar Flutter widget & animation tests; single rendering paradigm | Introduces two rendering paradigms (Flutter widget tree + Flame game loop) and coordinate conversion between Flutter HUD and Flame `CameraComponent` |

---

## 4. Recommended Integration Boundary (If Adopted in Milestone 02E)

If Milestone 02E adopts Flame, it **must** obey strict architectural boundaries:

1. **Zero Flame in Domain or Services:** `lib/features/game/domain/`, `lib/features/ai/`, `lib/features/multiplayer/data/`, and `lib/core/services/` must **never** import `package:flame/...`.
2. **Board-Only `GameWidget`:** Flame is mounted *only* inside the card-table viewport of `GameBoardPage` / `OnlineGamePage` (or a shared `ChkobbaBoardView` widget).
3. **Flutter Owns Chrome & Overlays:** Navigation, top player HUD/timers, settings, setup bottom sheet, round-end/game-end scoreboards, reconnect banners, exit confirmations, and RTL localization remain pure Flutter widgets layered via `GameWidget.overlayBuilderMap` or surrounding `Column`/`Stack`.
4. **Domain-Event Driven Adapter:**
   - Presentation subscribes to structured domain turn events (`DealEvent`, `CardPlayedEvent`, `CaptureEvent`, `ChkobbaEvent`, `RoundEndSweepEvent`).
   - Either a Flutter `BoardAnimationController` or a `ChkobbaFlameGame` plays the visual sequence while locking interactive card inputs until the sequence settles.
5. **Pre-Installation Gate (Milestone 02E):**
   - Benchmark a native Flutter prototype of flight animations + `Matrix4` card flips first.
   - Only add `flame` if native Flutter fails smoothness/maintainability targets or when sprite-sheet card rendering + particle VFX justify it.
   - At that time, verify the latest stable `flame` release compatibility with Flutter `3.44.8` / Dart `3.12.2` before editing `pubspec.yaml`.

---

## 5. Verdict

- **Milestone 02A:** Do **not** install Flame. Focus 100% on pure Dart domain correctness and unit tests.
- **Milestone 02B–02D:** Do **not** install Flame. Fix AI legality/strategy, offline card-play UX & scoreboard accuracy, and 2v2 domain/gameplay.
- **Milestone 02E:** Revisit this assessment once bespoke card assets and event-driven gameplay hooks are ready; choose between pure Flutter animations and a board-scoped `GameWidget`.
