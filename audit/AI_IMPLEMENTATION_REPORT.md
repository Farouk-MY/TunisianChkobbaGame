# AI Implementation Report — Tunisian Chkobba

## 1. Preserved On-Device ML Architecture
- Bundled neural asset preserved intact: `assets/models/chkobba_ai_v1.tflite`.
- Feature schema preserved bit-exact for 1v1: `ChkobbaFeatureEncoder.schemaVersion == 'chkobba_feature_v1'` (`float32[1, 160]`).
- Runtime integration preserved: `LiteRtModelRunner` (`flutter_litert 4.3.0`, classic `Interpreter` + `XNNPackDelegate`).
- Domain rules authority preserved: all candidate moves originate from `AiLegalMoveGenerator` and pass through `ValidateCaptureUseCase` before wrapping into `AIMove`.

## 2. Observable-Only Upgrades (`1v1` & `2v2`)
- **`PublicMatchTracker`** (`lib/features/ai/ai_engine/public_match_tracker.dart`): Computes `seenCardIds`, `seenByValue`, `opponentDroppedValues`, and `unseenPool` exclusively from the controlled seat's hand, table cards, and captured piles. Never reads `GameState.deck` or opponents' hidden hands.
- **2v2 Feature Pooling** (`lib/features/ai/ai_engine/chkobba_feature_encoder.dart`): Aggregates partner captures, score, and chkobbas into team slots when `state.isTeamMode` is true, outputting valid 160-dim finite `Float32List` inputs for the bundled `.tflite` evaluator without changing 1v1 encoding.
- **Difficulty Tier Differentiation** (`lib/features/ai/ai_engine/ai_player.dart` & `ai_tactical_evaluator.dart`):
  - `Easy`: beginner heuristics with bounded randomness.
  - `Medium`: bundled `.tflite` policy + lightweight urgency cues.
  - `Hard`: `.tflite` + strategic tactical weights (7♦ / El Haya, Bermila 7s/6s, Dinari, Chkobba safety, 2-ply lookahead).
  - `Expert`: determinized public-pool lookahead, opponent drop/suit danger inference, and an exact zero-deck 1v1 endgame solver (`_solveExact1v1Endgame`) when `deck.isEmpty`.
- **AI Personalities** (`lib/features/ai/ai_engine/ai_personality.dart`): `calm`, `competitive`, `confident`, `playful`, `respectful` — strictly bounded tie-break nudges (`<= +/-0.015`) plus reaction frequency modulation inside `AIReactionPolicy`.
