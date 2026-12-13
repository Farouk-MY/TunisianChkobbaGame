from __future__ import annotations

import json
from pathlib import Path
import shutil
import sys
import time
from typing import Any, Dict

import numpy as np
import yaml

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from src.policies import (
    EasyLegalPolicy,
    HeuristicBaselinePolicy,
    NeuralSearchPolicy,
    RandomLegalPolicy,
    ScorerModelPolicy,
    TeacherSearchPolicy,
)
from src.train_pipeline import (
    TFLiteRunner,
    benchmark_tflite_variants,
    build_keras_model,
    build_split_arrays,
    convert_keras_fp32_bytes,
    evaluate_ranking_metrics,
    export_tflite_variants,
    generate_golden_vectors,
    play_matchup_series,
    play_teacher_dataset_games,
)


def main() -> None:
    import tensorflow as tf  # type: ignore

    cfg_path = ROOT / "config" / "train_config.yaml"
    cfg: Dict[str, Any] = yaml.safe_load(cfg_path.read_text(encoding="utf-8"))
    seed = int(cfg["seed"])
    tf.keras.utils.set_random_seed(seed)
    np.random.seed(seed)

    d_cfg = cfg["dataset"]
    t_cfg = cfg["training"]
    e_cfg = cfg["evaluation"]

    t_all_start = time.perf_counter()
    print("=== Stage 1: Generating Teacher Dataset ===", flush=True)
    t0 = time.perf_counter()
    teacher_records = play_teacher_dataset_games(
        num_games=int(d_cfg["teacher_games"]),
        seed_offset=seed,
        determinizations=int(d_cfg["teacher_determinizations"]),
    )
    gen1_sec = time.perf_counter() - t0
    print(f"Generated {len(teacher_records)} decision states in {gen1_sec:.2f}s", flush=True)

    splits = build_split_arrays(
        teacher_records,
        train_ratio=float(d_cfg["train_game_ratio"]),
        val_ratio=float(d_cfg["val_game_ratio"]),
        outcome_blend_weight=float(d_cfg["outcome_blend_weight"]),
        seed=seed,
    )
    print(
        f"Splits (games): {splits['game_counts']} | "
        f"Examples: train={len(splits['train']['x'])}, val={len(splits['val']['x'])}, test={len(splits['test']['x'])}",
        flush=True,
    )

    print("=== Stage 1 Training ===", flush=True)
    model = build_keras_model(cfg)
    callbacks = [
        tf.keras.callbacks.EarlyStopping(
            monitor="val_loss",
            patience=int(t_cfg["early_stopping_patience"]),
            restore_best_weights=True,
        ),
        tf.keras.callbacks.ReduceLROnPlateau(
            monitor="val_loss",
            factor=0.5,
            patience=int(t_cfg["lr_reduce_patience"]),
            min_lr=1e-5,
        ),
    ]
    hist1 = model.fit(
        splits["train"]["x"],
        splits["train"]["y"],
        validation_data=(splits["val"]["x"], splits["val"]["y"]),
        epochs=int(t_cfg["epochs"]),
        batch_size=int(t_cfg["batch_size"]),
        callbacks=callbacks,
        verbose=2,
    )

    stage1_test_eval = model.evaluate(splits["test"]["x"], splits["test"]["y"], verbose=0)
    stage1_rank = evaluate_ranking_metrics(
        lambda x: model.predict(x, verbose=0),
        splits["test"]["grouped"],
    )
    print(f"Stage 1 Test Metrics: loss/mae/mse={stage1_test_eval}, rank={stage1_rank}", flush=True)

    print("=== Stage 2: Self-Play Refinement Dataset ===", flush=True)
    stage1_runner = TFLiteRunner(model_bytes=convert_keras_fp32_bytes(model))
    stage1_policy = ScorerModelPolicy(stage1_runner.predict_batch)
    t_sp = time.perf_counter()
    sp_records = play_teacher_dataset_games(
        num_games=int(d_cfg["self_play_games"]),
        seed_offset=seed + 900000,
        determinizations=int(d_cfg["teacher_determinizations"]),
        actor_fn=lambda p_idx, obs, legal: stage1_policy.select_move(obs, legal),
    )
    print(f"Generated {len(sp_records)} self-play decision states in {time.perf_counter() - t_sp:.2f}s", flush=True)

    sp_packed = build_split_arrays(
        sp_records,
        train_ratio=1.0,
        val_ratio=0.0,
        outcome_blend_weight=float(d_cfg["outcome_blend_weight"]),
        seed=seed + 1,
    )["train"]

    merged_train_x = np.concatenate([splits["train"]["x"], sp_packed["x"]], axis=0)
    merged_train_y = np.concatenate([splits["train"]["y"], sp_packed["y"]], axis=0)
    perm = np.random.default_rng(seed + 2).permutation(len(merged_train_x))
    merged_train_x = merged_train_x[perm]
    merged_train_y = merged_train_y[perm]

    # Fine-tune cleanly on merged teacher + self-play data, keeping exact same held-out val/test sets
    model_final = build_keras_model(cfg)
    model_final.set_weights(model.get_weights())
    model_final.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=float(t_cfg["learning_rate"]) * 0.6),
        loss=tf.keras.losses.Huber(delta=0.5),
        metrics=["mae", "mse"],
    )
    hist2 = model_final.fit(
        merged_train_x,
        merged_train_y,
        validation_data=(splits["val"]["x"], splits["val"]["y"]),
        epochs=max(12, int(t_cfg["epochs"]) // 2),
        batch_size=int(t_cfg["batch_size"]),
        callbacks=callbacks,
        verbose=2,
    )

    ckpt_dir = ROOT / "checkpoints"
    ckpt_dir.mkdir(parents=True, exist_ok=True)
    model_final.save(ckpt_dir / "chkobba_ai_v1.keras")

    final_test_eval = model_final.evaluate(splits["test"]["x"], splits["test"]["y"], verbose=0)
    final_rank = evaluate_ranking_metrics(
        lambda x: model_final.predict(x, verbose=0),
        splits["test"]["grouped"],
    )
    print(f"Stage 2 Final Test Metrics: loss/mae/mse={final_test_eval}, rank={final_rank}", flush=True)

    print("=== Stage 3: TFLite Export & Quantization Benchmark ===", flush=True)
    models_dir = ROOT / "models"
    variants = export_tflite_variants(model_final, splits["val"]["x"], models_dir)
    quant_bench = benchmark_tflite_variants(model_final, variants, splits["test"])
    print(json.dumps(quant_bench, indent=2), flush=True)

    # Select FP16 vs FP32 vs INT8 automatically based on minimal agreement degradation (<0.5%) and numerical stability
    fp32_agree = quant_bench["fp32"]["top1_teacher_agreement"]
    chosen_key = "fp32"
    for cand in ("int8", "fp16"):
        if (
            quant_bench[cand]["top1_teacher_agreement"] >= fp32_agree - 0.005
            and quant_bench[cand]["max_abs_diff_vs_keras"] < 0.05
        ):
            chosen_key = cand
            break

    chosen_path = Path(quant_bench[chosen_key]["path"])
    bundled_asset = (ROOT / cfg["export"]["bundled_asset_path"]).resolve()
    bundled_asset.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(chosen_path, bundled_asset)
    stable_export = models_dir / "chkobba_ai_v1.tflite"
    shutil.copy2(chosen_path, stable_export)
    print(f"Selected bundled TFLite variant: {chosen_key} ({chosen_path.stat().st_size} bytes) -> {bundled_asset}", flush=True)

    print("=== Stage 4: Head-to-Head Match Evaluation ===", flush=True)
    n_matches = int(e_cfg["benchmark_matches_per_pair"])
    target_score = int(e_cfg["target_score"])
    hard_det = int(e_cfg["hard_determinizations"])

    runner = TFLiteRunner(bundled_asset)
    rand_p = RandomLegalPolicy(rng=None)
    easy_p = EasyLegalPolicy()
    heur_p = HeuristicBaselinePolicy()
    nn_medium = ScorerModelPolicy(runner.predict_batch)
    nn_hard = NeuralSearchPolicy(runner.predict_batch, determinizations=hard_det)

    matchups = {
        "Easy_vs_Random": play_matchup_series(easy_p, rand_p, n_matches, target_score, seed + 10000),
        "Heuristic_vs_Random": play_matchup_series(heur_p, rand_p, n_matches, target_score, seed + 20000),
        "LiteRT_Medium_vs_Random": play_matchup_series(nn_medium, rand_p, n_matches, target_score, seed + 30000),
        "LiteRT_Medium_vs_Easy": play_matchup_series(nn_medium, easy_p, n_matches, target_score, seed + 40000),
        "LiteRT_Medium_vs_Heuristic": play_matchup_series(nn_medium, heur_p, n_matches, target_score, seed + 50000),
        "LiteRT_Hard_vs_Heuristic": play_matchup_series(nn_hard, heur_p, n_matches, target_score, seed + 60000),
        "LiteRT_Hard_vs_LiteRT_Medium": play_matchup_series(nn_hard, nn_medium, n_matches, target_score, seed + 70000),
    }
    print(json.dumps(matchups, indent=2), flush=True)

    golden_out = models_dir / "golden_vectors_v1.json"
    generate_golden_vectors(bundled_asset, golden_out)
    # Also place a test copy under Flutter test fixtures so Flutter tests don't depend on ../ai_training relative path outside package
    flutter_golden = ROOT.parent / "test" / "features" / "ai" / "fixtures" / "golden_vectors_v1.json"
    flutter_golden.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(golden_out, flutter_golden)

    summary = {
        "seed": seed,
        "elapsed_total_sec": round(time.perf_counter() - t_all_start, 2),
        "dataset": {
            "teacher_decision_states": len(teacher_records),
            "self_play_decision_states": len(sp_records),
            "splits_games": splits["game_counts"],
            "examples": {
                "train_stage1": int(len(splits["train"]["x"])),
                "train_stage2_merged": int(len(merged_train_x)),
                "val": int(len(splits["val"]["x"])),
                "test": int(len(splits["test"]["x"])),
            },
        },
        "keras_model": {
            "params": int(model_final.count_params()),
            "architecture": cfg["model"]["hidden_layers"],
            "stage1_epochs_ran": len(hist1.history["loss"]),
            "stage2_epochs_ran": len(hist2.history["loss"]),
            "stage1_test": {
                "huber_loss": round(float(stage1_test_eval[0]), 5),
                "mae": round(float(stage1_test_eval[1]), 5),
                "mse": round(float(stage1_test_eval[2]), 5),
                **stage1_rank,
            },
            "stage2_test": {
                "huber_loss": round(float(final_test_eval[0]), 5),
                "mae": round(float(final_test_eval[1]), 5),
                "mse": round(float(final_test_eval[2]), 5),
                **final_rank,
            },
        },
        "quantization_benchmark": quant_bench,
        "selected_tflite_variant": chosen_key,
        "bundled_asset": str(bundled_asset),
        "matchups": matchups,
    }
    report_json = ROOT / "models" / "training_metrics_v1.json"
    report_json.write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"Saved full metrics report to {report_json}", flush=True)


if __name__ == "__main__":
    main()
