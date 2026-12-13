# Chkobba AI Training Pipeline (`ai_training/`)

Reproducible Python training, baseline evaluation, `.tflite` (LiteRT) quantization/export, and cross-language golden test generation for **Chkobba TN** (`chkobba_feature_v1`).

---

## Directory Structure

- `config/feature_schema_v1.json` — Canonical 160-float observable state + candidate action feature schema (`chkobba_feature_v1`).
- `config/train_config.yaml` — Deterministic seed, dataset counts, network hyperparameters, export targets, and evaluation settings.
- `src/chkobba_env.py` — Pure Python Chkobba rules engine & simulator mirroring Phase 02A Dart rules (`Q=8`, `J=9`, `K=10`, mandatory capture, `singleMatchPriority`, `finalCardOfRound`, 5-category scoring incl. Bermila 7s->6s tiebreak, 2-pt win lead) with strict `ObservationView` isolation.
- `src/feature_encoder.py` — Deterministic `float32[160]` encoder matching Dart `ChkobbaFeatureEncoder`.
- `src/policies.py` — Legal baselines (`RandomLegalPolicy`, `EasyLegalPolicy`, `HeuristicBaselinePolicy`), 2-ply observable-only determinized `TeacherSearchPolicy`, `ScorerModelPolicy` (Medium), and `NeuralSearchPolicy` (Hard/Expert).
- `src/train_pipeline.py` — Leakage-free `game_id` dataset splitting, Stage-1 & Stage-2 self-play training, FP32/FP16/INT8 `.tflite` export, XNNPACK benchmarking, symmetric head-to-head match simulation, and golden fixture exporter.
- `scripts/run_all.py` — End-to-end reproducible runner.
- `tests/test_chkobba_env_and_encoder.py` — Pytest suite validating rules parity, hidden-information invariance, and 100% policy legality.
- `models/` — Exported `.tflite` variants, `golden_vectors_v1.json`, and `training_metrics_v1.json`.

---

## Reproducible Usage (Python 3.13)

```powershell
# 1. Create virtual environment & install pinned requirements
C:\Users\MSI\AppData\Local\Programs\Python\Python313\python.exe -m venv ai_training\.venv
ai_training\.venv\Scripts\python.exe -m pip install -r ai_training\requirements.txt

# 2. Run rules & hidden-information parity tests
ai_training\.venv\Scripts\python.exe -m pytest ai_training\tests -v

# 3. Train, self-play refine, export FP32/FP16/INT8 .tflite, benchmark, and export golden vectors
ai_training\.venv\Scripts\python.exe ai_training\scripts\run_all.py
```

Running `scripts/run_all.py` deterministically updates:
- `ai_training/models/chkobba_ai_v1_{fp32,fp16,int8}.tflite`
- `ai_training/models/chkobba_ai_v1.tflite` & `assets/models/chkobba_ai_v1.tflite`
- `ai_training/models/golden_vectors_v1.json` & `test/features/ai/fixtures/golden_vectors_v1.json`
- `ai_training/models/training_metrics_v1.json`
