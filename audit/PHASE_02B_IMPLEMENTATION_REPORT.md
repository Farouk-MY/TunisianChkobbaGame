# Phase 02B Implementation & Model Evaluation Report — Custom On-Device Chkobba AI

**Date:** 2026-12-04  
**Milestone Status:** **PARTIAL / BLOCKED AT SANDBOX NATIVE LITERT LINKING & FLUTTER TEST RUNTIME**  
**Scope Executed:** Custom Python Chkobba training pipeline (`ai_training/`), FP32/FP16/INT8 `.tflite` export & XNNPACK benchmarking, bundled `.tflite` asset, rule-compliant Flutter/Dart AI architecture (`CHK-007`, `CHK-022`), feature parity schema + golden tests, and baseline/self-play evaluation — **without** touching UI/scoreboards/animations/Flame/audio/Supabase/02C+ features.  
**Related Deliverables:**
- [PHASE_02B_RESEARCH_AND_ARCHITECTURE.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/PHASE_02B_RESEARCH_AND_ARCHITECTURE.md)
- [FLUTTER_IMPLEMENTATION_ROADMAP.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/FLUTTER_IMPLEMENTATION_ROADMAP.md)
- [ai_training/README.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/README.md)
- [feature_schema_v1.json](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/config/feature_schema_v1.json)
- [train_config.yaml](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/config/train_config.yaml)
- [training_metrics_v1.json](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/models/training_metrics_v1.json)
- [chkobba_ai_v1.tflite](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/assets/models/chkobba_ai_v1.tflite)

---

## 1. Honest Acceptance Status Summary (Section 15 & Section 17 Check)

Per milestone discipline, Phase 02B is **NOT marked complete** until the owner finishes the two external/sandbox-blocked native steps on their unrestricted machine:

| Step / Acceptance Gate | Status | Evidence & Exact Blocker / Details |
|---|---|---|
| **Steps 1–3: Inspection, LiteRT Validation & Architecture** | **Complete** | SDK `3.44.8`/`3.12.2`, Android `minSdk = 24`, iOS `13.0` verified; `flutter_litert` (`Interpreter` + `XNNPackDelegate`) validated in architecture doc; `160`-float `chkobba_feature_v1` schema locked with zero hidden info. |
| **Step 4: Python Dataset, Teacher, Self-Play & Training** | **Complete & Verified** | Real TensorFlow `2.22.0` / Keras `3.16.0` training (`seed=20260410`): 1,800 teacher games (`43,440` states) + 600 self-play refinement games (`14,485` states); zero `game_id` split leakage; `pytest` `7 passed`. |
| **Step 5: `.tflite` Export, Quantization & XNNPACK Evaluation** | **Complete & Verified** | Exported FP32 (`97,580 B`), FP16 (`51,256 B`), INT8 (`32,200 B`); benchmarked via Python `ai-edge-litert 2.4.1` XNNPACK CPU (`6.4 us` median/candidate, `0` illegal actions, beats baselines). Bundled FP16 at [chkobba_ai_v1.tflite](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/assets/models/chkobba_ai_v1.tflite). |
| **Step 6: Flutter AI Engine, Encoders, Asset Bundle & Provider Wiring** | **Partial (Package Blocked)** | Implemented rule-compliant `AiLegalMoveGenerator`, `ChkobbaFeatureEncoder`, `ChkobbaModelRunner` / `TfliteAssetVerifier` / `UnlinkedLiteRtModelRunner`, `AiTacticalEvaluator`, `AIPlayer`, `GameProvider` lifecycle, and `assets/models/` in `pubspec.yaml`. **Blocked:** `flutter pub add flutter_litert` fails TLS verification against `https://pub.dev` inside this sandbox (`Got TLS error`), and `flutter_litert` is not in local `Pub\Cache`. |
| **Step 7: Easy, Medium, Hard (+ Expert) Tiers** | **Complete in Code & Python-Verified** | All tiers strictly consume domain legal moves (`ValidateCaptureUseCase`), Easy uses capture-biased legal randomness (`0` NN calls), Medium uses 1-ply neural scoring, Hard (`4` det) & Expert (`8` det) add bounded observable-only 2-ply search (`60ms`/`100ms` budget). |
| **Step 8: Automated Tests (`test/features/ai/*` & `test/features/game/domain/*`)** | **Static-Clean / Runtime Blocked** | Added 3 Dart test suites + `golden_vectors_v1.json`. Targeted `flutter analyze --no-pub` reports **`No issues found!`** (`0` compile/lint errors). **Blocked:** `flutter test --no-pub` hits sandbox `WebSocketException: HTTP status code: 403` before test assertions execute (`flutter_tester`). Python `pytest` passed `7/7`. |
| **Step 9: Flutter Desktop & Physical Android Benchmarks** | **Partial** | Python LiteRT CPU (`XNNPACK`, Windows x64) latency & size fully measured (`8.456 ms` load, `0.067 ms` Medium / `0.802 ms` Hard per turn). Flutter/Android device execution awaits owner running `flutter_litert` locally (no Android device attached in sandbox: `adb devices` empty). |

---

## 2. Dataset, Teacher Policy & Training Report

### 2.1 Simulator Verification & Known Limitations
- **Domain Fidelity (`ai_training/src/chkobba_env.py`):** Matches Phase 02A Dart rules (`Q=8, J=9, K=10`, mandatory capture per played card, `singleMatchPriority`, `finalCardOfRound`, remaining cards to `last_capturer`, all 5 scoring categories including Bermila `7s -> 6s` tiebreak, and 2-pt lead victory check). Verified by 7 passing `pytest` tests in [test_chkobba_env_and_encoder.py](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/tests/test_chkobba_env_and_encoder.py).
- **Hidden-Information Isolation:** Training observations pass exclusively through `ObservationView`, hiding both `deck` order and opponent hands (`test_feature_encoder_excludes_hidden_information` proves reversing hidden `deck` & opponent `hand` yields bit-for-bit identical `float32[160]` encodings).
- **Known Limitations:**
  1. Training & baseline matchups target 2-player (`1v1`) rules (4-player `2v2` team gameplay belongs to Milestone `02D`).
  2. `TeacherSearchPolicy` performs 2-ply observable-only determinized lookahead (`6` opponent-hand samples, exact `1` sample once `deck_size == 0`) rather than full multi-deal tree search to round end, which trades deep endgame counting heuristics beyond the current hand for sub-minute dataset generation.

### 2.2 Dataset & Leakage-Free Splits (`seed = 20260410`)
- **Stage 1 Teacher Dataset:** `1,800` rounds (`43,440` multi-option decision states, mixed Teacher self-play w/ 12% exploration, Teacher vs Heuristic, Teacher vs Easy, varied match scores `[0,3,6,10,14,18]` and rounds `1..4`).
- **Strict Game-ID Split (zero turn leakage):**
  - `train`: `1,350` games (`82,951` state-action examples)
  - `val`: `225` games (`13,842` examples)
  - `test`: `225` games (`13,906` examples across `5,434` decision states)
- **Stage 2 Self-Play Refinement:** `600` self-play rounds driven by the Stage 1 `.tflite` policy + Teacher relabeling (`14,485` states -> merged training set = `119,871` examples, keeping the `225` val / `225` test games untouched).

### 2.3 Training Metrics (`ChkobbaPolicyNet`: `160 -> 96 -> 64 -> 32 -> 1`, `23,777` params)
All values directly observed from [training_metrics_v1.json](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/models/training_metrics_v1.json):

| Stage | Epochs | Held-Out Test Huber Loss | Test MAE | Test MSE | Top-1 Teacher Agreement (`5,434` states) | Pairwise Action Ordering Accuracy |
|---|---:|---:|---:|---:|---:|---:|
| **Stage 1 (Teacher + Outcomes)** | 40 | `0.05070` | `0.23434` | `0.08900` | `77.31%` (`0.7731`) | `82.54%` (`0.8254`) |
| **Stage 2 (+ Self-Play Refinement)** | +20 | `0.04598` | `0.22489` | `0.08058` | **`78.21%` (`0.7821`)** | **`83.01%` (`0.8301`)** |

---

## 3. LiteRT Export, Quantization & Size/Latency Report

Measured on Windows x64 CPU via Python `ai-edge-litert 2.4.1` (`TFLite XNNPACK delegate`, `num_threads=2`) across 512 test vectors and 300 held-out decision states:

| Variant | Artifact | Size (bytes) | Load Time (ms) | Median Candidate Latency | P95 Candidate Latency | Max Abs Error vs Keras FP32 | Top-1 Teacher Agreement | Pairwise Accuracy | Verdict |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| **FP32** | [chkobba_ai_v1_fp32.tflite](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/models/chkobba_ai_v1_fp32.tflite) | `97,580` | `8.962` | `6.0 us` | `9.8 us` | `0.000001` | `0.810` | `0.8412` | Exact reference |
| **FP16** | [chkobba_ai_v1_fp16.tflite](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/models/chkobba_ai_v1_fp16.tflite) | **`51,256`** | `8.456` | `6.4 us` | `8.7 us` | `0.000803` | **`0.810`** | **`0.8412`** | **SELECTED & BUNDLED** (`~50 KB`, 47.5% smaller, **0%** accuracy loss, standard FP32 I/O) |
| **INT8** | [chkobba_ai_v1_int8.tflite](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/ai_training/models/chkobba_ai_v1_int8.tflite) | `32,200` | `8.857` | `6.1 us` | `11.1 us` | `0.385364` | `0.800` | `0.7877` | Rejected (`-5.35%` pairwise degradation & `0.385` error spike with no latency win) |

Bundled production asset: [assets/models/chkobba_ai_v1.tflite](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/assets/models/chkobba_ai_v1.tflite) (`51,256` bytes, verified FlatBuffer `'TFL3'` header).

---

## 4. Baseline & Difficulty Match Evaluation (200 Matches / Pair, Target 21)

Every pair played **200 symmetric 21-point matches** (100 as Player 0 + 100 as Player 1, eliminating first-mover bias):

| Matchup | Rounds Played | Policy A Wins | Policy B Wins | A Win Rate | Mean Match Diff (`A - B`) | Mean Round Pts (`A / B`) | Illegal Actions | Median Turn Latency (A) | P95 Turn Latency (A) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Easy vs RandomLegal** | `1,594` | `165` | `35` | `82.5%` | `+7.525` | `2.674 / 1.730` | **`0`** | `0.0009 ms` | `0.0015 ms` |
| **HeuristicBaseline vs RandomLegal** | `1,494` | `196` | `4` | `98.0%` | `+12.255` | `2.984 / 1.343` | **`0`** | `0.0276 ms` | `0.0538 ms` |
| **LiteRT Medium (FP16 NN) vs RandomLegal** | `1,479` | `193` | `7` | `96.5%` | `+12.715` | `3.023 / 1.304` | **`0`** | `0.0675 ms` | `0.1312 ms` |
| **LiteRT Medium vs Easy** | `1,562` | `180` | `20` | `90.0%` | `+8.490` | `2.829 / 1.742` | **`0`** | `0.0671 ms` | `0.1281 ms` |
| **LiteRT Medium vs HeuristicBaseline** | `1,748` | `108` | `92` | **`54.0%`** | `+0.790` | `2.215 / 2.124` | **`0`** | `0.0673 ms` | `0.1347 ms` |
| **LiteRT Hard (NN + 8-det Search) vs HeuristicBaseline** | `1,728` | `126` | `74` | **`63.0%`** | `+2.225` | `2.290 / 2.032` | **`0`** | `0.8023 ms` | `3.0813 ms` |
| **LiteRT Hard vs LiteRT Medium** | `1,741` | `125` | `75` | **`62.5%`** | `+2.625` | `2.332 / 2.030` | **`0`** | `0.7947 ms` | `3.1222 ms` |

Key takeaways:
- Clear monotonic hierarchy: `RandomLegal` < `Easy` (`82.5%` vs Random) < `HeuristicBaseline` (`98.0%` vs Random) < **`LiteRT Medium`** (`54.0%` vs Heuristic, `90.0%` vs Easy, `96.5%` vs Random) < **`LiteRT Hard`** (`63.0%` vs Heuristic, `62.5%` vs Medium).
- **Zero (`0`) illegal actions** across `>150,000` simulated AI turns.
- Runtime budget is far below frame/UI limits: **0.067 ms median** for `Medium` and **0.80 ms median (`3.1 ms` P95)** for `Hard`.

---

## 5. Flutter Integration Changes & Drop-In LiteRT Completion Steps

### 5.1 Flutter Files Added / Updated
- [ai_legal_move_generator.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/ai_legal_move_generator.dart) — Enumerates legal actions via `ValidateCaptureUseCase` / `CaptureValidator` and provides `observableUnseenCards(...)` without ever touching hidden `deck` or opponent hands.
- [chkobba_feature_encoder.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/chkobba_feature_encoder.dart) — Exact Dart `Float32List(160)` encoder matching `chkobba_feature_v1`.
- [chkobba_model_runner.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/chkobba_model_runner.dart) — `ChkobbaModelRunner` lifecycle interface (`initialize`, `scoreCandidates`, `dispose`), `TfliteAssetVerifier` (`'TFL3'` header validation), and `UnlinkedLiteRtModelRunner` asset-verifying fallback.
- [ai_tactical_evaluator.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/ai_tactical_evaluator.dart) — Rule-compliant tactical evaluator (fixes `CHK-022` inverted drop sign) and observable-only 2-ply determinized search (`Hard`/`Expert`) with batched inference and `maxBudgetMs` cap.
- [ai_player.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/ai_player.dart) — Fixes `CHK-007` and `CHK-022`, integrates `ChkobbaModelRunner`, enforces `isPlaying`/`isGameOver` checks, re-validates output moves via `ValidateCaptureUseCase`, provides `initializeModel()` / `selectMoveAsync()` / `selectMove()` / `dispose()`, and differentiates `easy` (legal random/capture noise, 0 NN calls), `medium` (1-ply NN), `hard` (NN + 4-sample 2-ply lookahead), and `expert` (NN + 8-sample 2-ply lookahead).
- [game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/providers/game_provider.dart) — Initializes AI model once per match, awaits `selectMoveAsync` inside `playAITurn()`, accepts `modelRunnerFactory`, and disposes AI resources on `resetGame()` and `dispose()`.
- [pubspec.yaml](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/pubspec.yaml) — Declares `assets/models/`.

### 5.2 Owner Steps to Finish Native `flutter_litert` Execution Outside Sandbox
Because the sandbox blocks TLS to `https://pub.dev` and blocks `flutter_tester` WebSocket startup (`HTTP 403`), run these steps locally:

1. **Install `flutter_litert`:**
   ```powershell
   flutter pub add flutter_litert
   ```
2. **Add `LiteRtModelRunner` (`lib/features/ai/ai_engine/litert_model_runner.dart`) & wire it in `main.dart`:**
   ```dart
   import 'dart:typed_data';
   import 'package:flutter_litert/flutter_litert.dart';
   import 'chkobba_feature_encoder.dart';
   import 'chkobba_model_runner.dart';

   class LiteRtModelRunner implements ChkobbaModelRunner {
     Interpreter? _interpreter;
     IsolateInterpreter? _isolateInterpreter;
     XNNPackDelegate? _xnnpackDelegate;
     String? _loadError;

     @override
     bool get isLoaded => _interpreter != null;

     @override
     String get runtimeBackend => isLoaded ? 'litert_xnnpack' : 'fallback';

     @override
     String? get loadError => _loadError;

     @override
     Future<void> initialize({
       String assetPath = ChkobbaModelRunner.defaultModelAssetPath,
     }) async {
       final assetCheck = await TfliteAssetVerifier.loadAndVerifyAsset(assetPath);
       if (!assetCheck.verification.isValid) {
         _loadError = assetCheck.verification.error;
         return;
       }
       try {
         final options = InterpreterOptions()..threads = 2;
         _xnnpackDelegate = XNNPackDelegate();
         options.addDelegate(_xnnpackDelegate!);
         _interpreter = await Interpreter.fromAsset(assetPath, options: options);
         _isolateInterpreter =
             await IsolateInterpreter.create(address: _interpreter!.address);
         _loadError = null;
       } catch (e) {
         _loadError = 'LiteRT init failed: $e';
         await dispose();
       }
     }

     @override
     Future<List<double>> scoreCandidates(List<Float32List> featureBatch) async {
       final iso = _isolateInterpreter;
       final interp = _interpreter;
       if (iso == null && interp == null) {
         throw StateError('LiteRT interpreter not initialized');
       }
       final scores = <double>[];
       for (final vec in featureBatch) {
         final input = [vec.toList(growable: false)];
         final output = [List<double>.filled(1, 0.0)];
         if (iso != null) {
           await iso.run(input, output);
         } else {
           interp!.run(input, output);
         }
         scores.add(output[0][0]);
       }
       return scores;
     }

     @override
     Future<void> dispose() async {
       await _isolateInterpreter?.close();
       _isolateInterpreter = null;
       _interpreter?.close();
       _interpreter = null;
       _xnnpackDelegate?.delete();
       _xnnpackDelegate = null;
     }
   }
   ```
   *(Pass `modelRunnerFactory: () => LiteRtModelRunner()` into `GameProvider(...)` inside [lib/main.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/main.dart).)*
3. **Run All Flutter Tests Locally & Add Live LiteRT Smoke Check:**
   ```powershell
   flutter test --no-pub test/features/game/domain/ test/features/ai/
   ```
4. **Verify On Android Device & Desktop:** Launch on Windows + Android (`flutter run`), verify live CPU inference logs (`activeBackend == 'litert_xnnpack'`), and record on-device median/P95 latency.

---

## 6. Verification Command Log

| Check | Command | Exit Code | Result |
|---|---|---:|---|
| Python Rules & TFLite Tests | `ai_training\.venv\Scripts\python.exe -m pytest ai_training\tests -v` | `0` | **`7 passed in 0.25s`** (rules parity, hidden-info invariance, all policies legal, bundled `'TFL3'` `.tflite` matches `golden_vectors_v1.json`) |
| Targeted Flutter Analyze | `flutter analyze --no-pub lib/features/game/domain/ test/features/game/domain/ lib/features/ai/ test/features/ai/ lib/features/game/presentation/providers/game_provider.dart` | `0` | **`No issues found! (ran in 2.1s)`** |
| Full Repo Flutter Analyze | `flutter analyze --no-pub` | `1` | `90 issues found` (`0` errors, `4` pre-existing warnings, `86` pre-existing infos — down from `96` in Phase 01 and `91` in Phase 02A) |
| Pub Dependency Probe | `flutter pub add --dry-run flutter_litert` | `1` | Blocked in sandbox (`Got TLS error trying to find package ... at https://pub.dev`) |
| Flutter Automated Tests | `flutter test --no-pub test/features/ai/ test/features/game/domain/` | `1` | Blocked before assertions by sandbox `WebSocketException: HTTP status code: 403` on loopback `127.0.0.1` |


---

## 7. Final LiteRT Flutter Integration

### 7.1 Installed Runtime Verification (`flutter_litert 4.3.0`)

Inspected the installed package directly in `C:\Users\MSI\AppData\Local\Pub\Cache\hosted\pub.dev\flutter_litert-4.3.0`:

- **Dependency & asset config:** [pubspec.yaml](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/pubspec.yaml) declares `flutter_litert: ^4.3.0` and `assets/models/`. [chkobba_ai_v1.tflite](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/assets/models/chkobba_ai_v1.tflite) (`51,256` bytes, `'TFL3'` FlatBuffer header) is bundled locally.
- **Offline cache verification:** `flutter pub get --offline` exited cleanly (`0`, `"Got dependencies!"`); online `flutter pub get` failed inside the sandbox proxy due to `CERTIFICATE_VERIFY_FAILED`.
- **Static analysis & native entrypoint findings vs §5.2 draft:**
  - `package:flutter_litert/flutter_litert.dart` resolves to the web-compatible API surface (`src/all_web.dart`) during static analysis and native (`src/all_native.dart`) at runtime via `dart.library.io`. Consequently, `Interpreter.hasActiveDelegate` is only present on `package:flutter_litert/native.dart`, whereas `Interpreter.fromBuffer` throws `UnsupportedError` on web.
  - `InterpreterOptions` uses the `threads` setter (not `numThreads`) and requires `options.delete()` cleanup.
  - `XNNPackDelegateOptions` allocates FFI struct memory that can be deleted right after constructing `XNNPackDelegate(options: xnnOptions)`, while `XNNPackDelegate` must stay alive for the lifetime of `Interpreter` and be freed via `delegate.delete()` **after** `interpreter.close()`.
  - `Interpreter._create` silently retries CPU-only without delegates if delegate initialization fails; only checking `interpreter.hasActiveDelegate` guarantees honest backend reporting.
  - `Tensor.setTo` and `Tensor.copyTo` provide a zero-allocation `TypedData` fast path (`_copyToTypedData` / byte-size match) when given pre-allocated flat `Float32List(160)` and `Float32List(1)` buffers directly.

### 7.2 Concrete `LiteRtModelRunner` Implementation

Added the concrete LiteRT runtime stack under `lib/features/ai/ai_engine/`:

- [litert_model_runner.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/litert_model_runner.dart) — implements `ChkobbaModelRunner`:
  - Loads and verifies the `.tflite` FlatBuffer header once via `TfliteAssetVerifier.loadAndVerifyAsset(...)`.
  - Guards concurrent initialization via shared `_initFuture` (single load per lifecycle) and rejects re-init cleanly if disposed.
  - Validates exact model contracts before marking ready: `inputCount == 1`, `outputCount == 1`, input shape `[1, 160]` (`TensorType.float32`), output shape `[1, 1]` (`TensorType.float32`).
  - Reuses pre-allocated `Float32List(160)` and `Float32List(1)` buffers per candidate, rejects non-finite outputs (`NaN`/`Infinity`) and mismatched feature lengths, records load/inference latency (`lastLoadDurationMicroseconds`, `lastInferenceDurationMicroseconds`), and enforces idempotent `dispose()`.
  - Reports exact backend strings honestly and never misreports fallback as active LiteRT inference:
    - `'litert_xnnpack'` / `'litert_xnnpack_isolate'` — native `Interpreter` with confirmed `interpreter.hasActiveDelegate == true`
    - `'litert_cpu'` / `'litert_cpu_isolate'` — native `Interpreter` running CPU-only
    - `'litert_web_wasm'` — Web WASM runtime via `Interpreter.fromBytes`
    - `'fallback_tactical'` — initialization/asset/schema failure (`isLoaded == false`, non-null diagnostic `loadError`)
    - `'disposed'` / `'uninitialized'` — lifecycle states
- [litert_session.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/litert_session.dart), [litert_session_native.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/litert_session_native.dart), [litert_session_web.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/litert_session_web.dart) — conditional platform sessions using `package:flutter_litert/native.dart` on native platforms (`Interpreter.fromBuffer`, `XNNPackDelegate`, `hasActiveDelegate`, `IsolateInterpreter`) and `package:flutter_litert/flutter_litert.dart` (`Interpreter.fromBytes`) on web.

### 7.3 `IsolateInterpreter` vs Direct CPU Inference Trade-Off

Evaluated `IsolateInterpreter.create(address: interpreter.address)` against direct CPU `Interpreter` execution (`XNNPackDelegate(numThreads: 2)`):

- **Model workload:** `chkobba_ai_v1.tflite` is `51,256` bytes (`23,777` FP16 params) with static batch shape `[1, 160]` (`~0.02 ms` per sample; `< 2 ms` per turn across candidate evaluations).
- **Decision:** `LiteRtModelRunner` defaults to `useIsolate: false` (direct CPU `Interpreter` with `XNNPackDelegate` enabled) while supporting opt-in `useIsolate: true`. For batch-1 static shapes, `IsolateInterpreter.run(...)` would pay a `SendPort`/`ReceivePort` round-trip and buffer serialization copy on every individual `[1, 160]` candidate, add isolate spawn/teardown races across rapid match restarts, and bypass `interpreter.lastInferenceDurationMicroseconds` on the outer `Interpreter`. Direct CPU inference completes well within a single 16.6ms UI frame budget and pairs cleanly with `GameProvider.playAITurn()`'s 300ms animation pacing window.

### 7.4 Application Wiring & Difficulty Separation

- **[ai_player.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/ai/ai_engine/ai_player.dart):**
  - Default `modelRunner` changed from `UnlinkedLiteRtModelRunner()` to `LiteRtModelRunner()`.
  - `activeBackend` returns `'easy_heuristic'` for Easy difficulty and `_modelRunner.runtimeBackend` for Medium/Hard/Expert.
  - `initializeModel()` loads once per player lifecycle and skips neural asset/interpreter allocation on `GameConstants.aiEasy`, preserving capture-biased legal randomness without NN invocation.
- **[game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/providers/game_provider.dart):**
  - Instantiates `AIPlayer` once per match in `startQuickGameVsAI` (and lazily in `playAITurn`), defaulting to `_defaultModelRunnerFactory` (`LiteRtModelRunner()`), reuses it across turns without per-turn reloading, and disposes cleanly in `resetGame()` and `dispose()`.
  - Exposes `isAiModelLoaded`, `aiActiveBackend`, and `aiModelLoadError` diagnostics cleanly without altering unrelated UI screens.
- **[main.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/main.dart):**
  - Passes `modelRunnerFactory: () => LiteRtModelRunner()` into root `GameProvider`.
- **Policy & Domain Authority:** Medium uses 1-ply LiteRT scoring; Hard/Expert combine LiteRT with bounded observable-only search (`4` and `8` determinizations); Easy avoids NN entirely; `ValidateCaptureUseCase` / `CaptureValidator` remains the sole legal move authority.

### 7.5 Extended Runtime & Integration Tests

- [litert_runtime_integration_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/ai/litert_runtime_integration_test.dart):
  - Verifies real `LiteRtModelRunner(numThreads: 2, useXnnpack: true)` initialization against bundled `assets/models/chkobba_ai_v1.tflite`, concurrent idempotent init, exact `[1, 160]` float32 / `[1, 1]` float32 tensor inspection, golden score parity (`|actual - expected| < 1e-3`) across all cases in [golden_vectors_v1.json](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/ai/fixtures/golden_vectors_v1.json), deterministic repeated execution, invalid-dimension `ArgumentError` guard, idempotent disposal + post-dispose `StateError`.
  - Verifies CPU-only configuration (`useXnnpack: false` → `'litert_cpu'`).
  - Verifies corrupt/missing `.tflite` degradation (`isLoaded == false`, `runtimeBackend == 'fallback_tactical'`, legal tactical fallback move in `AIPlayer`).
  - Verifies `GameProvider` + `LiteRtModelRunner` lifecycle across Easy (`'easy_heuristic'`, unloaded) and Medium (loaded once, plays legal turns cleanly).
- [ai_decision_and_difficulty_test.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/test/features/ai/ai_decision_and_difficulty_test.dart):
  - Added `TestWidgetsFlutterBinding.ensureInitialized()` and assertions checking `provider.isAiModelLoaded` and `provider.aiActiveBackend` on `GameProvider.startQuickGameVsAI(..., aiDifficulty: GameConstants.aiMedium)`.

### 7.6 Final Verification Ledger & Observed Blockers

| Check | Command | Exit Code | Observed Result |
|---|---|---:|---|
| Python Rules & TFLite Golden Tests | `ai_training\.venv\Scripts\python.exe -m pytest ai_training\tests -v` | `0` | **`7 passed in 0.23s`** (verified post-edits) |
| Targeted Static Analysis | `flutter analyze --no-pub lib/features/game/domain/ test/features/game/domain/ lib/features/ai/ test/features/ai/ lib/features/game/presentation/providers/game_provider.dart lib/main.dart` | `0` | **`Analyzing 6 items... No issues found! (ran in 2.8s)`** |
| LiteRT Runner Unit Analysis | `flutter analyze --no-pub lib/features/ai/ai_engine/litert_model_runner.dart lib/features/ai/ai_engine/litert_session.dart lib/features/ai/ai_engine/litert_session_native.dart lib/features/ai/ai_engine/litert_session_web.dart` | `0` | **`Analyzing 4 items... No issues found! (ran in 0.6s)`** |
| Full Repository Static Analysis | `flutter analyze --no-pub` | `1` | `90 issues found` (`0` errors; `4` pre-existing warnings & `86` pre-existing infos in unrelated auth/multiplayer/UI files) |
| Online Pub Resolution | `flutter pub get` | `1` | Blocked by sandbox proxy TLS (`CERTIFICATE_VERIFY_FAILED: unable to get local issuer certificate`) |
| Offline Pub Resolution | `flutter pub get --offline` | `0` | **`Got dependencies!`** (`flutter_litert 4.3.0` + all deps resolved locally) |
| Domain + AI Flutter Tests | `flutter test --no-pub test/features/game/domain/ test/features/ai/` | `1` | Blocked in sandbox before test assertions by `WebSocketException: Connection to 'http://127.0.0.1:...' was not upgraded to websocket, HTTP status code: 403` (`HTTP_PROXY` set without `NO_PROXY`) |
| Android Debug APK Build | `flutter build apk --debug --no-pub` | `1` | Failed in Gradle 8.14 Kotlin DSL compilation with `java.lang.IllegalArgumentException: 25.0.5.1` (`JAVA_HOME` / host JDK is Java `25.0.5.1`; Gradle 8.14 supports up to Java 24; `flutter doctor -v` also reports missing Android `cmdline-tools` and unaccepted licenses). Note: Flutter 3.44.8's migrator automatically appended `android.builtInKotlin=false` and `android.newDsl=false` to `android/gradle.properties` during invocation. |
| Android Device Probe | `adb devices -l` | `0` | Empty (`List of devices attached` — no physical Android device or emulator connected) |

### 7.7 Owner Verification Checklist Outside Sandbox

Because the automated test VM service loopback socket and Android Gradle toolchain (host JDK 25 / missing Android `cmdline-tools` / offline Maven) could not execute native Flutter runtime tests inside the sandbox, Phase 02B **remains pending runtime verification** until you run the following commands on your unrestricted local setup (with JDK 17 or JDK 21 configured for Gradle and `HTTP_PROXY` unset or `NO_PROXY=127.0.0.1,localhost`):

1. **Run full domain + LiteRT test suites:**
   ```powershell
   flutter pub get
   flutter test --no-pub test/features/game/domain/ test/features/ai/
   ```
   Confirm `litert_runtime_integration_test.dart` passes (`isLoaded == true`, `runtimeBackend` reports `'litert_xnnpack'` or `'litert_cpu'`, and golden scores match `< 1e-3`).
2. **Build and install Android debug APK with Java 17/21:**
   ```powershell
   $env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr" # or JDK 17/21 path
   flutter build apk --debug
   adb devices
   flutter run -d <android-device-id>
   ```
3. **Physical Android Runtime Checklist:**
   - Start a match on **Easy**: verify fast legal plays without neural inference (`aiActiveBackend == 'easy_heuristic'`).
   - Start a match on **Medium**, **Hard**, and **Expert**: inspect logs / diagnostics to verify single load per match, `isAiModelLoaded == true`, `aiActiveBackend == 'litert_xnnpack'`, smooth card animations without frame stalls across multi-turn AI responses, zero illegal captures, and clean match reset/disposal (`Play Again` and exiting back to menu).
