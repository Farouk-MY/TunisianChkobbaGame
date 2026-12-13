from __future__ import annotations

from dataclasses import asdict, dataclass
import json
from pathlib import Path
import random
import statistics
import time
from typing import Any, Callable, Dict, List, Optional, Sequence, Tuple

import numpy as np
import yaml

from .chkobba_env import ChkobbaGameEnv, LegalMove, ObservationView, card_from_id
from .feature_encoder import FEATURE_DIM, FEATURE_SCHEMA_VERSION, encode_candidate, encode_candidates_batch
from .policies import (
    EasyLegalPolicy,
    HeuristicBaselinePolicy,
    NeuralSearchPolicy,
    PolicyProtocol,
    RandomLegalPolicy,
    ScorerModelPolicy,
    TeacherSearchPolicy,
)


@dataclass
class DecisionStateRecord:
    game_id: int
    turn_id: int
    player_index: int
    features: np.ndarray  # [K, 160]
    teacher_scores: np.ndarray  # [K]
    outcome_diff: float  # Actual round points (me - opp)
    round_pts_self: int
    round_pts_opp: int


def _load_tflite_interpreter_cls() -> Any:
    try:
        from ai_edge_litert.interpreter import Interpreter  # type: ignore

        return Interpreter
    except ImportError:
        import tensorflow as tf  # type: ignore

        return tf.lite.Interpreter


def play_teacher_dataset_games(
    num_games: int,
    seed_offset: int,
    determinizations: int,
    actor_fn: Optional[Callable[[int, ObservationView, Sequence[LegalMove]], LegalMove]] = None,
) -> List[DecisionStateRecord]:
    """Generate valid rounds, recording strictly observable state-action tensors + teacher labels."""
    rng_master = random.Random(seed_offset)
    teacher = TeacherSearchPolicy(determinizations=determinizations, seed=seed_offset + 17)
    heuristic = HeuristicBaselinePolicy()
    easy = EasyLegalPolicy(rng=random.Random(seed_offset + 31))
    records_by_game: List[DecisionStateRecord] = []

    for g_idx in range(num_games):
        game_seed = seed_offset + g_idx * 97 + 13
        env = ChkobbaGameEnv(player_count=2, target_score=21, rng=random.Random(game_seed))
        score_p0 = rng_master.choice([0, 3, 6, 10, 14, 18])
        score_p1 = rng_master.choice([0, 3, 6, 10, 14, 18])
        env.reset_match(seed=game_seed)
        env.scores = [score_p0, score_p1]
        env.round_number = rng_master.choice([1, 2, 3, 4])

        # Diverse opponent mixes to avoid overfitting only to mirror play
        mode = g_idx % 4
        pending: List[Tuple[int, int, np.ndarray, np.ndarray]] = []
        turn_id = 0

        while env.phase == "playing":
            obs = env.observe()
            p_idx = obs.player_index
            legal = env.legal_moves()

            if len(legal) > 1:
                feats = encode_candidates_batch(obs, legal)
                t_scores = np.array(teacher.score_moves(obs, legal), dtype=np.float32)
                pending.append((turn_id, p_idx, feats, t_scores))
                best_teacher_idx = int(np.argmax(t_scores))
            else:
                best_teacher_idx = 0

            if actor_fn is not None and len(legal) > 1 and mode in (0, 1):
                chosen = actor_fn(p_idx, obs, legal)
            elif mode == 0 or mode == 1:
                # Teacher play with 12% exploration epsilon for broader state coverage
                if len(legal) > 1 and rng_master.random() < 0.12:
                    chosen = rng_master.choice(legal)
                else:
                    chosen = legal[best_teacher_idx]
            elif mode == 2:
                chosen = legal[best_teacher_idx] if p_idx == 0 else heuristic.select_move(obs, legal)
            else:
                chosen = legal[best_teacher_idx] if p_idx == 0 else easy.select_move(obs, legal)

            env.step(chosen)
            turn_id += 1

        bd = env.last_round_breakdown
        assert bd is not None
        pts0, pts1 = bd[0].total, bd[1].total

        for t_id, p_idx, feats, t_scores in pending:
            diff = float(pts0 - pts1) if p_idx == 0 else float(pts1 - pts0)
            my_pts = pts0 if p_idx == 0 else pts1
            opp_pts = pts1 if p_idx == 0 else pts0
            records_by_game.append(
                DecisionStateRecord(
                    game_id=seed_offset + g_idx,
                    turn_id=t_id,
                    player_index=p_idx,
                    features=feats,
                    teacher_scores=t_scores,
                    outcome_diff=diff,
                    round_pts_self=my_pts,
                    round_pts_opp=opp_pts,
                )
            )

    return records_by_game


def build_split_arrays(
    records: List[DecisionStateRecord],
    train_ratio: float,
    val_ratio: float,
    outcome_blend_weight: float,
    seed: int,
) -> Dict[str, Any]:
    """Split strictly by game_id (zero turn-level leakage between splits)."""
    game_ids = sorted({r.game_id for r in records})
    rng = random.Random(seed)
    rng.shuffle(game_ids)

    n_games = len(game_ids)
    n_train = int(n_games * train_ratio)
    n_val = int(n_games * val_ratio)
    train_ids = set(game_ids[:n_train])
    val_ids = set(game_ids[n_train : n_train + n_val])
    test_ids = set(game_ids[n_train + n_val :])

    assert len(train_ids & val_ids) == 0
    assert len(train_ids & test_ids) == 0
    assert len(val_ids & test_ids) == 0

    def pack(split_ids: set[int]) -> Dict[str, Any]:
        xs: List[np.ndarray] = []
        ys: List[np.ndarray] = []
        grouped: List[Tuple[np.ndarray, np.ndarray]] = []
        for r in records:
            if r.game_id not in split_ids:
                continue
            # Preserve exact relative margins across candidate moves via teacher Q,
            # grounded gently toward realized round outcome differential.
            scaled_outcome = float(np.tanh(r.outcome_diff / 3.5))
            target = (1.0 - outcome_blend_weight) * r.teacher_scores + outcome_blend_weight * (
                r.teacher_scores - float(np.mean(r.teacher_scores)) + scaled_outcome
            )
            xs.append(r.features)
            ys.append(target.astype(np.float32))
            grouped.append((r.features, r.teacher_scores))
        if not xs:
            return {
                "x": np.zeros((0, FEATURE_DIM), dtype=np.float32),
                "y": np.zeros((0,), dtype=np.float32),
                "grouped": [],
            }
        return {
            "x": np.concatenate(xs, axis=0).astype(np.float32),
            "y": np.concatenate(ys, axis=0).astype(np.float32),
            "grouped": grouped,
        }

    return {
        "train": pack(train_ids),
        "val": pack(val_ids),
        "test": pack(test_ids),
        "game_counts": {
            "total": n_games,
            "train": len(train_ids),
            "val": len(val_ids),
            "test": len(test_ids),
        },
    }


def build_keras_model(cfg: Dict[str, Any]) -> Any:
    import tensorflow as tf  # type: ignore

    m_cfg = cfg["model"]
    t_cfg = cfg["training"]
    reg = tf.keras.regularizers.l2(float(m_cfg["l2_weight_decay"]))

    inputs = tf.keras.Input(shape=(int(m_cfg["input_dim"]),), dtype=tf.float32, name="state_action")
    x = inputs
    for idx, width in enumerate(m_cfg["hidden_layers"]):
        x = tf.keras.layers.Dense(
            int(width),
            activation=m_cfg["activation"],
            kernel_regularizer=reg,
            name=f"dense_{idx}",
        )(x)
        dropout_rate = float(m_cfg.get("dropout", 0.0))
        if dropout_rate > 0 and idx < len(m_cfg["hidden_layers"]) - 1:
            x = tf.keras.layers.Dropout(dropout_rate, name=f"dropout_{idx}")(x)
    outputs = tf.keras.layers.Dense(1, activation=m_cfg["output_activation"], name="utility")(x)

    model = tf.keras.Model(inputs=inputs, outputs=outputs, name="chkobba_policy_net")
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=float(t_cfg["learning_rate"])),
        loss=tf.keras.losses.Huber(delta=0.5),
        metrics=["mae", "mse"],
    )
    return model


def evaluate_ranking_metrics(
    predict_fn: Callable[[np.ndarray], np.ndarray],
    grouped: List[Tuple[np.ndarray, np.ndarray]],
) -> Dict[str, float]:
    if not grouped:
        return {"top1_teacher_agreement": 0.0, "pairwise_accuracy": 0.0, "decision_states": 0}
    top1_hits = 0
    pair_hits = 0
    pair_total = 0

    for feats, t_scores in grouped:
        preds = predict_fn(feats).reshape(-1)
        if int(np.argmax(preds)) == int(np.argmax(t_scores)):
            top1_hits += 1
        k = len(t_scores)
        for i in range(k):
            for j in range(i + 1, k):
                if abs(float(t_scores[i] - t_scores[j])) < 1e-4:
                    continue
                pair_total += 1
                if (t_scores[i] > t_scores[j] and preds[i] > preds[j]) or (
                    t_scores[j] > t_scores[i] and preds[j] > preds[i]
                ):
                    pair_hits += 1

    return {
        "decision_states": len(grouped),
        "top1_teacher_agreement": round(top1_hits / len(grouped), 4),
        "pairwise_accuracy": round(pair_hits / max(1, pair_total), 4),
    }


class TFLiteRunner:
    """Thread-local Python LiteRT / TFLite CPU runner with XNNPACK support."""

    def __init__(self, model_path: Optional[Path] = None, model_bytes: Optional[bytes] = None) -> None:
        interp_cls = _load_tflite_interpreter_cls()
        load_start = time.perf_counter()
        if model_bytes is not None:
            self.interpreter = interp_cls(model_content=model_bytes, num_threads=2)
        elif model_path is not None:
            self.interpreter = interp_cls(model_path=str(model_path), num_threads=2)
        else:
            raise ValueError("Provide either model_path or model_bytes")
        self.interpreter.allocate_tensors()
        self.load_ms = (time.perf_counter() - load_start) * 1000.0
        self.input_details = self.interpreter.get_input_details()
        self.output_details = self.interpreter.get_output_details()
        self.input_index = self.input_details[0]["index"]
        self.output_index = self.output_details[0]["index"]
        self.input_dtype = self.input_details[0]["dtype"]
        self.input_quant = self.input_details[0].get("quantization", (0.0, 0))
        self.output_quant = self.output_details[0].get("quantization", (0.0, 0))

    def predict_one(self, vec: np.ndarray) -> float:
        x = vec.reshape(1, FEATURE_DIM)
        if self.input_dtype == np.int8:
            scale, zero = self.input_quant
            q = np.clip(np.round(x / scale + zero), -128, 127).astype(np.int8)
            self.interpreter.set_tensor(self.input_index, q)
        else:
            self.interpreter.set_tensor(self.input_index, x.astype(np.float32))
        self.interpreter.invoke()
        out = self.interpreter.get_tensor(self.output_index)
        if self.output_details[0]["dtype"] == np.int8:
            scale, zero = self.output_quant
            return float((out[0][0].astype(np.float32) - zero) * scale)
        return float(out[0][0])

    def predict_batch(self, mat: np.ndarray) -> np.ndarray:
        return np.array([self.predict_one(mat[i]) for i in range(mat.shape[0])], dtype=np.float32)


def convert_keras_fp32_bytes(keras_model: Any) -> bytes:
    import tensorflow as tf  # type: ignore

    conv = tf.lite.TFLiteConverter.from_keras_model(keras_model)
    return bytes(conv.convert())


def export_tflite_variants(
    keras_model: Any,
    rep_x: np.ndarray,
    models_dir: Path,
) -> Dict[str, Path]:
    import tensorflow as tf  # type: ignore

    models_dir.mkdir(parents=True, exist_ok=True)
    exported: Dict[str, Path] = {}

    # 1. Float32
    fp32_path = models_dir / "chkobba_ai_v1_fp32.tflite"
    fp32_path.write_bytes(convert_keras_fp32_bytes(keras_model))
    exported["fp32"] = fp32_path

    # 2. Float16 weight quantization (preserves FP32 input/output tensors)
    conv_fp16 = tf.lite.TFLiteConverter.from_keras_model(keras_model)
    conv_fp16.optimizations = [tf.lite.Optimize.DEFAULT]
    conv_fp16.target_spec.supported_types = [tf.float16]
    fp16_path = models_dir / "chkobba_ai_v1_fp16.tflite"
    fp16_path.write_bytes(conv_fp16.convert())
    exported["fp16"] = fp16_path

    # 3. Full Integer INT8 calibrated on validation representative samples
    def representative_dataset() -> Any:
        for i in range(min(len(rep_x), 1024)):
            yield [rep_x[i : i + 1].astype(np.float32)]

    conv_int8 = tf.lite.TFLiteConverter.from_keras_model(keras_model)
    conv_int8.optimizations = [tf.lite.Optimize.DEFAULT]
    conv_int8.representative_dataset = representative_dataset
    conv_int8.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS_INT8]
    int8_path = models_dir / "chkobba_ai_v1_int8.tflite"
    int8_path.write_bytes(conv_int8.convert())
    exported["int8"] = int8_path

    return exported


def benchmark_tflite_variants(
    keras_model: Any,
    variants: Dict[str, Path],
    test_data: Dict[str, Any],
) -> Dict[str, Any]:
    test_x = test_data["x"][:512]
    keras_preds = keras_model.predict(test_x, verbose=0).reshape(-1)

    results: Dict[str, Any] = {}
    for name, path in variants.items():
        runner = TFLiteRunner(path)
        latencies_us: List[float] = []
        tflite_preds: List[float] = []

        # Warmup
        for i in range(min(20, len(test_x))):
            _ = runner.predict_one(test_x[i])

        for i in range(len(test_x)):
            t0 = time.perf_counter()
            val = runner.predict_one(test_x[i])
            latencies_us.append((time.perf_counter() - t0) * 1e6)
            tflite_preds.append(val)

        arr_preds = np.array(tflite_preds, dtype=np.float32)
        abs_diff = np.abs(arr_preds - keras_preds)
        sorted_lat = sorted(latencies_us)
        p95_idx = min(len(sorted_lat) - 1, int(0.95 * len(sorted_lat)))

        rank_metrics = evaluate_ranking_metrics(
            runner.predict_batch, test_data["grouped"][:300]
        )

        results[name] = {
            "path": str(path),
            "size_bytes": path.stat().st_size,
            "load_ms": round(runner.load_ms, 3),
            "median_latency_us": round(statistics.median(sorted_lat), 2),
            "p95_latency_us": round(sorted_lat[p95_idx], 2),
            "max_abs_diff_vs_keras": round(float(np.max(abs_diff)), 6),
            "mean_abs_diff_vs_keras": round(float(np.mean(abs_diff)), 6),
            "input_dtype": str(runner.input_dtype),
            **rank_metrics,
        }
    return results


def play_matchup_series(
    policy_a: PolicyProtocol,
    policy_b: PolicyProtocol,
    num_matches: int = 200,
    target_score: int = 21,
    seed_base: int = 50000,
) -> Dict[str, Any]:
    """Play symmetric matches (half with A as Player 0, half with B as Player 0)."""
    wins_a = 0
    wins_b = 0
    rounds_played = 0
    round_pts_a_total = 0
    round_pts_b_total = 0
    score_diffs_a: List[int] = []
    chkobbas_a = 0
    chkobbas_b = 0
    seven_d_a = 0
    seven_d_b = 0
    carta_a = 0
    dinari_a = 0
    bermila_a = 0
    illegal_actions = 0
    turns_a = 0
    latencies_a_ms: List[float] = []

    for m_idx in range(num_matches):
        swap = m_idx >= (num_matches // 2)
        env = ChkobbaGameEnv(
            player_count=2,
            target_score=target_score,
            rng=random.Random(seed_base + m_idx * 131),
        )
        env.reset_match(seed=seed_base + m_idx * 131)

        round_no = 1
        while env.winner is None and round_no <= 20:
            if round_no > 1:
                env.start_round(round_number=round_no)

            while env.phase == "playing":
                obs = env.observe()
                legal = env.legal_moves()
                p_idx = obs.player_index
                is_a_turn = (p_idx == 1) if swap else (p_idx == 0)

                if is_a_turn:
                    t0 = time.perf_counter()
                    mv = policy_a.select_move(obs, legal)
                    latencies_a_ms.append((time.perf_counter() - t0) * 1000.0)
                    turns_a += 1
                else:
                    mv = policy_b.select_move(obs, legal)

                if mv not in legal:
                    illegal_actions += 1
                    mv = legal[0]
                env.step(mv)

            bd = env.last_round_breakdown
            if bd is not None:
                rounds_played += 1
                a_idx, b_idx = (1, 0) if swap else (0, 1)
                round_pts_a_total += bd[a_idx].total
                round_pts_b_total += bd[b_idx].total
                chkobbas_a += bd[a_idx].chkobba
                chkobbas_b += bd[b_idx].chkobba
                seven_d_a += bd[a_idx].seven_of_diamonds
                seven_d_b += bd[b_idx].seven_of_diamonds
                carta_a += bd[a_idx].carta
                dinari_a += bd[a_idx].dinari
                bermila_a += bd[a_idx].bermila
            round_no += 1

        a_idx, b_idx = (1, 0) if swap else (0, 1)
        if env.winner == a_idx:
            wins_a += 1
        elif env.winner == b_idx:
            wins_b += 1
        elif env.scores[a_idx] > env.scores[b_idx]:
            wins_a += 1
        else:
            wins_b += 1
        score_diffs_a.append(env.scores[a_idx] - env.scores[b_idx])

    sorted_lat = sorted(latencies_a_ms) if latencies_a_ms else [0.0]
    p95_idx = min(len(sorted_lat) - 1, int(0.95 * len(sorted_lat)))
    denom_rounds = max(1, rounds_played)
    return {
        "matches": num_matches,
        "rounds_played": rounds_played,
        "a_wins": wins_a,
        "b_wins": wins_b,
        "a_win_rate": round(wins_a / num_matches, 4),
        "mean_score_diff_a_minus_b": round(sum(score_diffs_a) / num_matches, 3),
        "mean_round_pts_a": round(round_pts_a_total / denom_rounds, 3),
        "mean_round_pts_b": round(round_pts_b_total / denom_rounds, 3),
        "chkobbas_per_round_a": round(chkobbas_a / denom_rounds, 3),
        "chkobbas_per_round_b": round(chkobbas_b / denom_rounds, 3),
        "seven_diamonds_round_rate_a": round(seven_d_a / denom_rounds, 3),
        "carta_round_rate_a": round(carta_a / denom_rounds, 3),
        "dinari_round_rate_a": round(dinari_a / denom_rounds, 3),
        "bermila_round_rate_a": round(bermila_a / denom_rounds, 3),
        "illegal_actions": illegal_actions,
        "turns_a": turns_a,
        "median_turn_latency_a_ms": round(statistics.median(sorted_lat), 4),
        "p95_turn_latency_a_ms": round(sorted_lat[p95_idx], 4),
    }


def generate_golden_vectors(
    tflite_path: Path,
    output_json: Path,
) -> Dict[str, Any]:
    """Generate deterministic golden state->feature[160]->TFLite output fixtures shared with Dart."""
    runner = TFLiteRunner(tflite_path)
    cases_spec = [
        {
            "name": "single_match_priority_vs_sum",
            "hand": [(7, "hearts"), (4, "clubs"), (13, "spades")],
            "table": [(7, "clubs"), (4, "diamonds"), (3, "spades"), (2, "hearts")],
            "my_captured": [(1, "diamonds"), (2, "clubs")],
            "opp_captured": [(6, "hearts"), (12, "spades")],
            "opp_hand_size": 3,
            "deck_size": 24,
            "is_final_move": False,
            "my_chkobbas": 0,
            "opp_chkobbas": 0,
            "my_score": 5,
            "opp_score": 4,
            "target_score": 21,
            "round_number": 2,
        },
        {
            "name": "sum_capture_no_single",
            "hand": [(13, "diamonds"), (2, "spades")],
            "table": [(4, "hearts"), (6, "clubs"), (3, "diamonds"), (5, "spades")],
            "my_captured": [(7, "diamonds"), (7, "hearts"), (1, "hearts"), (2, "clubs")],
            "opp_captured": [(7, "clubs"), (6, "spades"), (11, "diamonds"), (12, "hearts")],
            "opp_hand_size": 2,
            "deck_size": 12,
            "is_final_move": False,
            "my_chkobbas": 1,
            "opp_chkobbas": 0,
            "my_score": 11,
            "opp_score": 9,
            "target_score": 21,
            "round_number": 3,
        },
        {
            "name": "chkobba_sweep_non_final",
            "hand": [(11, "hearts"), (1, "spades")],
            "table": [(6, "diamonds"), (3, "clubs")],
            "my_captured": [(5, "hearts"), (5, "diamonds")],
            "opp_captured": [(4, "spades"), (4, "clubs")],
            "opp_hand_size": 2,
            "deck_size": 6,
            "is_final_move": False,
            "my_chkobbas": 0,
            "opp_chkobbas": 1,
            "my_score": 8,
            "opp_score": 12,
            "target_score": 31,
            "round_number": 2,
        },
        {
            "name": "final_card_no_chkobba",
            "hand": [(6, "spades")],
            "table": [(6, "hearts")],
            "my_captured": [
                (7, "spades"),
                (7, "clubs"),
                (12, "diamonds"),
                (11, "diamonds"),
            ],
            "opp_captured": [
                (7, "diamonds"),
                (13, "diamonds"),
                (5, "hearts"),
                (5, "clubs"),
            ],
            "opp_hand_size": 0,
            "deck_size": 0,
            "is_final_move": True,
            "my_chkobbas": 0,
            "opp_chkobbas": 0,
            "my_score": 14,
            "opp_score": 15,
            "target_score": 21,
            "round_number": 4,
        },
        {
            "name": "drop_only_with_unseen_context",
            "hand": [(12, "clubs"), (5, "diamonds")],
            "table": [(3, "hearts"), (4, "spades")],
            "my_captured": [(12, "hearts"), (12, "diamonds"), (12, "spades")],
            "opp_captured": [(1, "clubs"), (11, "clubs")],
            "opp_hand_size": 3,
            "deck_size": 18,
            "is_final_move": False,
            "my_chkobbas": 0,
            "opp_chkobbas": 0,
            "my_score": 0,
            "opp_score": 0,
            "target_score": 11,
            "round_number": 1,
        },
    ]

    from .chkobba_env import card_from_rank_suit, enumerate_legal_moves

    golden_cases: List[Dict[str, Any]] = []
    for spec in cases_spec:
        hand = tuple(card_from_rank_suit(r, s) for r, s in spec["hand"])
        table = tuple(card_from_rank_suit(r, s) for r, s in spec["table"])
        my_cap = tuple(card_from_rank_suit(r, s) for r, s in spec["my_captured"])
        opp_cap = tuple(card_from_rank_suit(r, s) for r, s in spec["opp_captured"])

        obs = ObservationView(
            player_index=0,
            player_count=2,
            my_hand=hand,
            table_cards=table,
            captured_by_player=(my_cap, opp_cap),
            hand_sizes=(len(hand), spec["opp_hand_size"]),
            deck_size=spec["deck_size"],
            is_final_move=spec["is_final_move"],
            chkobbas=(spec["my_chkobbas"], spec["opp_chkobbas"]),
            scores=(spec["my_score"], spec["opp_score"]),
            target_score=spec["target_score"],
            round_number=spec["round_number"],
        )
        legal = enumerate_legal_moves(hand, table, spec["is_final_move"])
        candidates_out: List[Dict[str, Any]] = []
        for mv in legal:
            vec = encode_candidate(obs, mv)
            score = runner.predict_one(vec)
            candidates_out.append(
                {
                    "played_card": mv.played_card.id,
                    "captured_cards": [c.id for c in mv.captured_cards],
                    "is_chkobba": mv.is_chkobba,
                    "features": [round(float(v), 7) for v in vec],
                    "tflite_score": round(float(score), 7),
                }
            )
        golden_cases.append(
            {
                "name": spec["name"],
                "state": {
                    "hand": [c.id for c in hand],
                    "table": [c.id for c in table],
                    "my_captured": [c.id for c in my_cap],
                    "opp_captured": [c.id for c in opp_cap],
                    "opp_hand_size": spec["opp_hand_size"],
                    "deck_size": spec["deck_size"],
                    "is_final_move": spec["is_final_move"],
                    "my_chkobbas": spec["my_chkobbas"],
                    "opp_chkobbas": spec["opp_chkobbas"],
                    "my_score": spec["my_score"],
                    "opp_score": spec["opp_score"],
                    "target_score": spec["target_score"],
                    "round_number": spec["round_number"],
                },
                "candidates": candidates_out,
            }
        )

    payload = {
        "schema_version": FEATURE_SCHEMA_VERSION,
        "feature_dim": FEATURE_DIM,
        "model_file": tflite_path.name,
        "cases": golden_cases,
    }
    output_json.parent.mkdir(parents=True, exist_ok=True)
    output_json.write_text(json.dumps(payload, indent=2), encoding="utf-8")
    return payload
