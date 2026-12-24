# AI Intelligence & Context-Aware Animated Emoji Reaction Architecture

**Date:** 2026-12-13  
**Project:** `chkobba_tn` (`TunisianChkobbaGame`)  
**Scope:** Planned architecture & asset pipeline for **Phase E** (`ReactionCatalog`, `AIReactionPolicy`, Online Reactions) and **Phase G** (Strategic AI v2, Opponent Modeling, Endgame Reasoning, AI Personality & Explanations).  
**Status Notice:** This document specifies **future implementation architecture**. No AI model weights (`assets/models/chkobba_ai_v1.tflite`) or gameplay logic were changed in `Phase G0`, and no fake animation assets were bundled.

---

## 1. Existing AI Baseline to Preserve (Verified Commit `3518f5f`)

- **Rules Authority:** `AiLegalMoveGenerator` (`CaptureValidator` / `ValidateCaptureUseCase`) guarantees `100%` legal actions (mandatory capture, `singleMatchPriority`, `finalCardOfRound` Chkobba check).
- **Observable Encoder (`chkobba_feature_v1`, `160` float32 dims):** Encodes controlled hand, visible table cards, publicly captured piles, observable counts, cumulative scores, target score, and candidate action deltas with zero access to `deck` order or opponent hands.
- **LiteRT Runtime:** `LiteRtModelRunner` runs the FP16 `23,777`-param Keras MLP (`51,256` bytes) via `flutter_litert ^4.3.0` + `XNNPackDelegate` CPU, with graceful `'fallback_tactical'` degradation.

---

## 2. Planned Strategic AI Intelligence Upgrade (Phase G)

### 2.1 Current Gaps Identified in Phase A Audit
1. `Hard` (`4` det) and `Expert` (`8` det) both run 2-ply lookahead over the same objective, creating thin strategic differentiation.
2. Evaluation omits **cumulative score-gap urgency** (protecting a 19–13 lead vs taking controlled Chkobba risks when trailing 8–18).
3. No **public opponent modeling** (observing what ranks/values the opponent repeatedly avoided capturing or safely dropped earlier in the round).
4. `AiTacticalEvaluator` handles only `1v1` opponent indexing (`(pIdx + 1) % playerCount`), requiring 2v2 team awareness in Phase F/G.
5. No **hand-preservation value** (distinguishing keeping a high-leverage `7` or unique unseen rank vs sacrificing a redundant dead card).
6. No optional explainability (`AIHintExplainer`).

### 2.2 Multi-Layer Decision Pipeline (`Phase G`)
1. **Legal Candidate Generation (`AiLegalMoveGenerator`)** — Strictly `100%` legal moves from domain engine.
2. **Observable Match Context & Public Tracker (`PublicCardMemory`)** — Tracks observable seen cards (`40 - unseen`),opponent public drop ranks/suits, opponent capture style ratios (greedy vs card-protecting), cumulative point spread (`myScore - oppScore`), target proximity (`targetScore - maxScore`), and remaining cards in deal/deck. **Strict invariant:** never reads `GameState.deck` or opponent hidden hand cards.
3. **Evaluation Function & Trained Policy (`ChkobbaPolicyNet v1/v2` + `StrategicEvaluator`)**:
   - **Capture quality vs quantity:** Dynamically weights `7♦` (El Haya), `Dinari` clinch (`>=6`), `Bermila` clinch (`>=3` sevens or 7s-tied+6s), `Carta` clinch (`>=21`), stopping wasting drops once a category is already clinched/lost (`oppCaptured >= 21` drops Carta marginal weight to `0`).
   - **Table sweep prevention:** Estimates exact hypergeometric probability of leaving `tableSum <= 10` matches from `unseenPool` weighted by any publicly revealed opponent preferences.
   - **Match context urgency:** Scales risk/variance appetite dynamically from `(targetScore - myScore, targetScore - oppScore)`.
   - **Hand-card preservation:** Values retaining unpaired `7`s, `Diamonds`, and unrevealed singleton blockers unless forced or yielding a clear swing.
4. **Controlled Search & Difficulty Separation**:
   - **Easy:** 100% legal, favors immediate simple captures with higher noise, makes human-like non-optimal strategic choices cleanly.
   - **Medium:** Trained LiteRT neural scoring + light table-risk sanity filter (`1-ply`).
   - **Hard:** Trained LiteRT + tactical evaluation + bounded 2-ply determinized opponent-reply search (`determinizations: 4`, `timeBudgetMs: 60`) over plausible hands drawn strictly from `observableUnseenCards`.
   - **Expert:** Trained LiteRT + match-context/opponent-model strategic evaluation + deeper determinized ISMCTS/rollout (`determinizations: 8–12`, `timeBudgetMs: 110`). When `deckSize == 0` AND all remaining cards are strictly known (i.e., only `1` opponent exists and `unseenPool == opp.hand` is **genuinely deterministic** from public card counting), uses exact minimax search; otherwise uses determinized information-set lookahead — **never accessing hidden deck/hand data**.
5. **Domain Validation Guard (`ValidateCaptureUseCase`)** — Mandatory final check before move execution.
6. **Optional Move Hints / Explanations (`AIHintExplainer`)** — Translates top score contributors (`7♦ secured`, `Clinched Dinari`, `Blocked opponent Chkobba`, `Protected 2-pt lead`) into localized L10n keys using **only observable reasoning**.
7. **AI Personality (`AiPersonality`: `calm`, `competitive`, `confident`, `playful`, `respectful`)** — Influences **presentation & `AIReactionPolicy` style only**; never distorts capture legality or game fairness.

### 2.3 Training & Benchmarking Protocol (`ai_training/`)
- Upgrade `TeacherSearchPolicy` to `v2` (score-context + multi-step rollout teacher), expand state diversity (early/mid/end-round + close/blowout match scores), train & benchmark `v2` `.tflite` strictly on held-out seeds against `RandomLegal`, `HeuristicBaseline`, and bundled **`chkobba_ai_v1.tflite`**.
- **Rule:** Keep `chkobba_ai_v1.tflite` unless `v2` shows statistically significant win-rate gains (`> +3%` across `400+` symmetric matches), `100%` legal-action rate, `< 3ms` CPU XNNPACK per-turn latency on Android, and comparable APK footprint.

---

## 3. Animated Emoji Reaction Architecture (Phase E)

### 3.1 Selected Animation Technology: Lottie JSON (`lottie`)
- **Primary Format:** **Lottie JSON (`.lottie` / `.json` — `package:lottie`)** selected for lightweight, resolution-independent animated emojis (celebration, surprise, thinking, respect, applause, sympathy, confidence, congratulations) with transparent background and deterministic controller start/stop/disposal.
- **Rive (`.riv`) & WebP/GIF:** Do **not** bundle Rive initially unless full multi-state animated avatar characters are later introduced; animated WebP may serve as a fallback only if custom raster art requires it.
- **Compatibility Gate:** Before adding `lottie` in Phase E, verify version constraints against Dart `3.14.0` / Flutter `3.50.1` (`flutter pub add` / cache verification).
- **Zero Fake Assets Policy:** Do **not** create placeholder invalid JSONs or reference non-existent animation files in runtime code prior to asset availability.

### 3.2 External Animation Asset Import Workflow (`assets/animations/reactions/`)
Suggested catalog asset paths once supplied by owner:
- `assets/animations/reactions/celebration.lottie.json`
- `assets/animations/reactions/surprise.lottie.json`
- `assets/animations/reactions/thinking.lottie.json`
- `assets/animations/reactions/respect.lottie.json`
- `assets/animations/reactions/applause.lottie.json`
- `assets/animations/reactions/sad_but_fair.lottie.json`
- `assets/animations/reactions/confidence.lottie.json`
- `assets/animations/reactions/congratulations.lottie.json`

**Asset Authoring & Import Checklist:**
1. **Formats:** Lottie JSON (`bodymovin` / `lottie-web` schema `>= 5.7`, no unsupported expressions/3D camera layers).
2. **Export Settings:** `30` or `60 fps`, vector shapes only (no embedded large bitmaps unless compressed WebP), loop disabled by default in UI `AnimationController`.
3. **Background:** `100%` transparent alpha channel so animations overlay both Red and White table themes cleanly.
4. **Dimensions & Safe Margin:** Square `256x256` virtual canvas (`15%` inner padding to prevent particle clipping inside avatar reaction bubbles).
5. **Duration:** `900ms`–`1800ms` one-shot playback (`thinking` max `2500ms` gently bounded).
6. **File Size Budget:** `< 60 KB` per `.json` (`< 500 KB` total catalog footprint).
7. **Naming:** `<reaction_id>.lottie.json` lowercase snake_case matching `ReactionCatalog`.
8. **Licensing:** Owner-verified commercial-safe license (custom export or MIT/CC0 attribution logged in `assets/animations/reactions/LICENSES.md`).
9. **Registration:** Declare `- assets/animations/reactions/` in `pubspec.yaml`, add entry to `ReactionCatalog`, add localized `accessibilityLabel` in `app_{en,fr,aeb}.arb`.
10. **Android Verification:** Verify smooth Vulkan Impeller rendering, dark/light contrast, `MediaQuery.disableAnimations` / reduced-motion fallback static icon, and clean controller disposal on Android device.

### 3.3 Shared `ReactionCatalog` Data Contract
Used identically by **Offline Human**, **Online Players**, and **`AIReactionPolicy`**:

```dart
enum ReactionSemantic {
  celebration,
  respect,
  surprise,
  thinking,
  confidence,
  sympathy,
  playfulness,
  congratulations,
  disappointment,
  neutral,
}

enum EventImportance { low, medium, high, critical }

class ReactionDefinition {
  final String reactionId;        // Allowlisted online ID (e.g. 'respect')
  final String assetPath;         // 'assets/animations/reactions/...'
  final String fallbackEmoji;     // Accessible static fallback when reduced-motion on
  final ReactionSemantic semantic;
  final EventImportance minImportance;
  final Duration duration;
  final bool allowLoop;
  final bool allowAiUse;
  final bool allowOnlineUse;
  final Duration cooldown;
  final String accessibilityL10nKey;
}
```

### 3.4 Context-Aware `AIReactionPolicy` Rules
`AIReactionPolicy.decide(...)` takes:
- Public event (`TurnOutcome`, `roundEnd`, `gameEnd`, `comeback`), **event importance**, `aiPersonality`, `scoreDelta`, `roundNumber`, recent reaction timestamps, cooldown state, `animationsEnabled` / `reducedMotion`, and board readiness (`!isDealing && !isSessionTerminated`).

**Hard Rules:**
1. **Silence is default (`null` return):** Routine card drops or ordinary `1`-card low-value captures yield **zero reaction**.
2. **Importance mapping:**
   - *AI Chkobba (`high` / `critical` if swing/match-decisive):* `celebration` or `confidence`
   - *Human Chkobba (`high`):* `respect` or `surprise` *(never mocking!)*
   - *Human or AI `7♦` (El Haya) capture:* `confidence` / `respect` proportional to whether Dinari/round lead swung
   - *High-value multi-card capture (`>= 4` cards + score card) / comeback:* `surprise` / `applause`
   - *Round win / loss:* `celebration` / `sad_but_fair`
   - *Match win / loss:* `congratulations` (player win) or tasteful `celebration` / `respect` (AI win)
3. **Anti-spam & Non-blocking:** Per-match max frequency, per-event dedup key `(roundNumber, turnEpoch, eventType)`, global reaction cooldown (`>= 6s`–`10s` for AI), immediate cancellation on `endGameSession`, anchored strictly near the AI avatar badge (`topBar` / opponent seat) without covering table cards, obstructing drags, or pausing the turn timer.
4. **Online Security:** Server allows only `reactionId` present in `ReactionCatalog` (matching `allowOnlineUse == true`), validates participant membership & rate limit, and rejects arbitrary payloads.
