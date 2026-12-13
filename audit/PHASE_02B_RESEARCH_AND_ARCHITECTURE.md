# Phase 02B Research & Architecture — Custom On-Device Chkobba AI

**Date:** 2026-12-04  
**Scope:** Phase 02B Steps 1–3 Research, Compatibility Gate, Feature Representation & Model Architecture  
**Related Baseline:**
- [PROJECT_DISCOVERY_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PROJECT_DISCOVERY_REPORT.md)
- [FLAME_TECHNICAL_ASSESSMENT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/FLAME_TECHNICAL_ASSESSMENT.md)
- [FLUTTER_IMPLEMENTATION_ROADMAP.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/FLUTTER_IMPLEMENTATION_ROADMAP.md)
- [PHASE_02A_IMPLEMENTATION_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PHASE_02A_IMPLEMENTATION_REPORT.md)

---

## 1. Repository & Platform Compatibility Verification (Steps 1–2)

### 1.1 Existing Project Environment Verified
| Check Item | Verified Value in Repository | Compatibility Impact |
|---|---|---|
| **Flutter SDK** | `3.44.8` (`stable`) | Compatible with `flutter_litert` `4.x` (`>=3.10.0`). |
| **Dart SDK** | `3.12.2` (`windows_x64`) | Compatible with `flutter_litert` `4.x` (`>=3.10.0 <4.0.0`). |
| **`pubspec.yaml` SDK Floor** | `>=3.0.0 <4.0.0` (resolved lockfile dependencies run on Dart `3.12.2`) | Adding `flutter_litert: ^4.x` requires Dart `>=3.10.0 <4.0.0` on resolver (`Dart 3.12.2` passes; `sdk:` floor may stay `>=3.10.0 <4.0.0` once resolved). |
| **Android Build Config** (`android/app/build.gradle.kts`, `settings.gradle.kts`, `FlutterExtension.kt`) | AGP `8.11.1`, Kotlin `2.2.20`, Gradle `8.14`, `compileSdk = 36`, `ndkVersion = 28.2.13676358`, `minSdk = flutter.minSdkVersion` (`24`) | **Meets** `flutter_litert` `4.x` requirement (`minSdk >= 24` for `libLiteRt.so`). |
| **iOS Build Config** (`ios/Runner.xcodeproj/project.pbxproj`) | `IPHONEOS_DEPLOYMENT_TARGET = 13.0` | Compatible with LiteRT / `flutter_litert` Apple XCFrameworks. |
| **Existing Dependencies** | `provider ^6.1.5+1`, `equatable ^2.0.7`, `shared_preferences ^2.5.4`, `audioplayers ^6.5.1`, `supabase_flutter ^2.8.0`, `google_sign_in ^6.2.2` | No version conflict expected with `flutter_litert`. |
| **Domain Rule Authority** | Pure-Dart `CaptureValidator`, `ValidateCaptureUseCase`, `PlayCardUseCase`, `CalculateScoreUseCase`, `GameState` (29 Phase 02A tests verified locally by owner) | All AI candidate moves MUST come from `CaptureValidator` / `ValidateCaptureUseCase` and execute via `PlayCardUseCase`. |
| **Current AI Callers** | `GameConstants` defines `aiEasy`, `aiMedium`, `aiHard`, `aiExpert`. `GameProvider` owns `AIPlayer(difficulty:)`; `GameSetupDialog` and `SettingsPage` expose all 4 tiers. | Must preserve Easy/Medium/Hard semantics requested in Phase 02B AND keep `'expert'` working cleanly without breaking UI selectors. |

### 1.2 Inference Runtime Comparison

| Option | Format | Flutter Integration | Pros for Chkobba | Cons / Fit Assessment |
|---|---|---|---|---|
| **`flutter_litert` (Selected Primary)** | `.tflite` (LiteRT FlatBuffer) | Official Google AI Edge successor to `tflite_flutter` (`pub.dev/packages/flutter_litert`, `4.x`). Classic `Interpreter` + `XNNPackDelegate` + `IsolateInterpreter`. | Bundles native binaries for Android, iOS, Windows, macOS, Linux, Web; supports standard CPU XNNPACK out of the box without custom ops or `FlexDelegate`; ideal for tiny tabular MLPs (`<150 KB`). | Classic Interpreter GPU delegate (`GpuDelegateV2`) removed in 4.x (CPU/XNNPACK is optimal anyway for a `<25k`-param MLP). **Blocked from download in this sandbox** due to `pub.dev` TLS mismatch with local proxy CA. |
| **`executorch_flutter`** | `.pte` (ExecuTorch) | PyTorch Edge runtime via `dart:ffi` (`pub.dev/packages/executorch_flutter`). | Strong for PyTorch / Edge LLM workloads. | Extra PyTorch -> `.pte` export pipeline complexity vs. requested `.tflite` / TensorFlow Keras target; overkill for a small tabular policy MLP. |
| **`onnxruntime` / `flutter_onnxruntime`** | `.onnx` | ONNX Runtime Mobile via `dart:ffi`. | Broad ONNX op coverage. | Wrong runtime/file format for this milestone's selected LiteRT + `.tflite` deployment direction. |

### 1.3 Technology Decision & Sandbox Blocker Record
- **Decision:** Adopt `flutter_litert` using the **classic `Interpreter` API with `XNNPackDelegate` on CPU**, using pure `TFLITE_BUILTINS` ops (Dense/ReLU/Linear) exported from TensorFlow/Keras into `.tflite`. Avoid GPU delegates and `CompiledModel` initially because a ~23k-parameter MLP executes faster on CPU XNNPACK than GPU transfer overhead.
- **Sandbox Blocker Verified During Step 2:**
  - `flutter_litert` is **not** cached in `%LOCALAPPDATA%\Pub\Cache`.
  - Both `flutter pub add --dry-run flutter_litert` and `dart pub add --dry-run flutter_litert` (even with `DART_VM_OPTIONS=--root-certs-file=%SSL_CERT_FILE%`) fail TLS handshake verification against `https://pub.dev` inside this sandbox (`Got TLS error trying to find package ... at https://pub.dev`).
  - Therefore, **Python model training, baseline evaluation, `.tflite` export/quantization (`ai_training/`), bundled asset creation (`assets/models/chkobba_ai_v1.tflite`), rule-compliant Dart AI (`AIPlayer` + `ChkobbaFeatureEncoder` + `ChkobbaModelRunner` abstraction), and golden encoding parity tests** are implemented cleanly without inserting an unresolvable `package:flutter_litert` import into `lib/`. Native `flutter_litert` wiring requires the owner to resolve `flutter_litert` via `flutter pub add flutter_litert` in an unrestricted network environment.

---

## 2. Rules Engine Authority & Decision Architecture (Step 3)

The neural network **never** validates legality or selects raw card indices blindly:

1. **Legal Candidate Generation:** Shared `AiLegalMoveGenerator` queries `CaptureValidator.findSingleMatches` and `CaptureValidator.findLegalSumCombinations` (`ValidateCaptureUseCase.findPossibleCaptures`) + `GameState.isFinalMoveForCurrentPlay`:
   - Respects `GameConstants.captureMandatory` (`true`): if any hand card has a legal capture, **no drop moves are generated**.
   - Respects `GameConstants.singleMatchPriority` (`true`): if a hand card has a single-card match on the table, sum combinations for that card are excluded.
   - Respects `GameState.isFinalMoveForCurrentPlay`: Chkobba flags match exact domain rules.
2. **State + Candidate Feature Encoding (`chkobba_feature_v1`):** Produces `[N, 160]` `float32` tensor for the `N` legal candidates using **strictly observable state only** (never inspects remaining `deck` order or opponent hand cards).
3. **Inference / Evaluation:** Model scores each candidate `(s, a_i)` independently as a scalar strategic utility `float32[1, 1]` via `[1, 160]` input (no fixed action-space cap, zero dynamic-shape resize dependency for LiteRT XNNPACK / int8).
4. **Domain Validation Guard:** Before applying a selected move, `AIPlayer` + `PlayCardUseCase.execute()` re-validate ownership, table membership, mandatory capture, and single-match priority.

---

## 3. Feature Schema (`chkobba_feature_v1`, 160 Floats)

Defined machine-readably in [feature_schema_v1.json](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/config/feature_schema_v1.json):

| Range | Count | Block Name | Contents & Observable Guarantee |
|---|---:|---|---|
| `0..39` | 40 | Controlled Hand | Multi-hot over canonical deck (`suitIdx * 10 + rankIdx`; suits: `hearts, diamonds, clubs, spades`; ranks: `1..7, 11, 12, 13`). Own hand only. |
| `40..79` | 40 | Visible Table | Multi-hot of face-up cards on table. |
| `80..119` | 40 | Publicly Captured | Multi-hot of cards captured by all players this round (enables exact unseen-card counting without reading `deck` or opponent hands). |
| `120..139` | 20 | Round & Score Context | Normalized hand counts (card-back counts only), table count/sum, deck count, `is_deck_empty`, `is_final_move`, captured/diamond/7/6/`7♦`/Chkobba counts, score differential, distance to target score. |
| `140..159` | 20 | Candidate Action Features | Played card value (`Q=8, J=9, K=10`), special-card flags, seen-count ratio of `played.value`, capture type flags (`is_capture`, `is_single`, `is_sum`, `is_chkobba`), gained card/diamond/7/6/`7♦` deltas, post-action table size/sum, `post_table_sum <= 10`, exact observable unseen-card sweep risk, and category-lead flips (Carta/Dinari/Bermila). |

---

## 4. Neural Network Architecture & Difficulty Design

### 4.1 Model Architecture (`ChkobbaPolicyNet v1`)
- **Input:** `float32[1, 160]` (`chkobba_feature_v1`)
- **Backbone:**
  - `Dense(96, activation='relu', kernel_regularizer=L2(1e-4))`
  - `Dropout(0.08)` *(training only; folded out on inference export)*
  - `Dense(64, activation='relu', kernel_regularizer=L2(1e-4))`
  - `Dense(32, activation='relu', kernel_regularizer=L2(1e-4))`
  - `Dense(1, activation='linear')` -> scalar candidate utility estimate
- **Parameter Budget:** `~23,809` parameters (`~95 KB` FP32, zero custom ops, pure `TFLITE_BUILTINS`).
- **Scoring Semantics:** At decision time with `N` legal candidates, score each candidate `[1, 160] -> [1, 1]` cleanly in `<1 ms` CPU budget and pick `argmax` (with deterministic seeded tie-breaking).

### 4.2 Difficulty Differentiation (One Legal Pipeline)
- **Easy (`aiEasy`):** Enumerates all legal moves (`AiLegalMoveGenerator` — 100% obeys mandatory capture & single-match priority), prefers simple captures with controlled probabilistic noise (`epsilon`/temperature sampling over capture/drop choices) and avoids claiming neural strength it doesn't use.
- **Medium (`aiMedium`):** Uses the **trained `.tflite` neural network** directly (or validated neural runner fallback only if model loading fails) to score all legal candidates 1-ply and select the highest-scoring legal move.
- **Hard (`aiHard`) & Expert (`aiExpert`):** Uses the **trained `.tflite` neural network** combined with **bounded observable-only determinized opponent-response lookahead** (samples plausible unseen opponent hands strictly from `unseen = All40 \ (Hand U Table U Captured)`, never inspecting `deck` or true opponent hand, evaluates post-move immediate opponent best reply / Chkobba vulnerability, and respects strict per-turn budget `maxSimulations` / `timeBudgetMs`!). Expert preserves backward-compatible UI support (`GameConstants.aiExpert`) with higher determinization depth (`M=8` vs Hard `M=4`).
