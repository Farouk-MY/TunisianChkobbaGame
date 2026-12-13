from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import numpy as np

from src.chkobba_env import (
    ALL_CARDS,
    ChkobbaGameEnv,
    LegalMove,
    calculate_round_scores,
    card_from_rank_suit,
    check_winner,
    enumerate_legal_moves,
    enumerate_legal_moves_for_card,
    is_valid_move,
)
from src.feature_encoder import FEATURE_DIM, encode_candidate
from src.policies import (
    EasyLegalPolicy,
    HeuristicBaselinePolicy,
    RandomLegalPolicy,
    TeacherSearchPolicy,
)
from src.train_pipeline import TFLiteRunner


def test_full_deck_and_values() -> None:
    assert len(ALL_CARDS) == 40
    assert len({c.index for c in ALL_CARDS}) == 40
    assert card_from_rank_suit(1, "hearts").value == 1
    assert card_from_rank_suit(12, "diamonds").value == 8  # Queen=8
    assert card_from_rank_suit(11, "spades").value == 9  # Jack=9
    assert card_from_rank_suit(13, "clubs").value == 10  # King=10


def test_single_match_priority_and_mandatory_capture() -> None:
    seven_h = card_from_rank_suit(7, "hearts")
    seven_c = card_from_rank_suit(7, "clubs")
    four_d = card_from_rank_suit(4, "diamonds")
    three_s = card_from_rank_suit(3, "spades")
    table = [seven_c, four_d, three_s]

    moves = enumerate_legal_moves_for_card(seven_h, table, is_final_move=False)
    assert len(moves) == 1
    assert moves[0].captured_cards == (seven_c,)

    assert is_valid_move([seven_h], table, seven_h, [seven_c]) is True
    assert is_valid_move([seven_h], table, seven_h, [four_d, three_s]) is False
    assert is_valid_move([seven_h], table, seven_h, []) is False


def test_final_card_chkobba_rule_and_card_conservation() -> None:
    env = ChkobbaGameEnv(player_count=2, target_score=21)
    policy = HeuristicBaselinePolicy()
    env.reset_match(seed=99)

    turns = 0
    seen_final_deal_nonfinal = False
    seen_last_card_final = False

    while env.phase == "playing":
        obs = env.observe()
        legal = env.legal_moves()
        assert len(legal) > 0
        if env.deck:
            assert env.is_final_move_for_current_play is False
        else:
            remaining_in_hands = sum(len(h) for h in env.hands)
            if remaining_in_hands > 1:
                seen_final_deal_nonfinal = True
                assert obs.is_final_move is False
            else:
                seen_last_card_final = True
                assert obs.is_final_move is True

        mv = policy.select_move(obs, legal)
        env.step(mv)
        turns += 1

        all_cards = (
            list(env.deck)
            + list(env.table)
            + list(env.hands[0])
            + list(env.hands[1])
            + list(env.captured[0])
            + list(env.captured[1])
        )
        assert len(all_cards) == 40
        assert len({c.index for c in all_cards}) == 40

    assert turns == 36
    assert seen_final_deal_nonfinal is True
    assert seen_last_card_final is True
    assert len(env.captured[0]) + len(env.captured[1]) == 40


def test_bermila_and_victory_lead() -> None:
    p0 = [card_from_rank_suit(7, "hearts"), card_from_rank_suit(7, "clubs"), card_from_rank_suit(6, "spades"), card_from_rank_suit(6, "clubs")]
    p1 = [card_from_rank_suit(7, "spades"), card_from_rank_suit(7, "diamonds"), card_from_rank_suit(6, "hearts")]
    bd = calculate_round_scores([p0, p1], [0, 0])
    assert bd[0].bermila == 1  # 7s tied 2-2, 6s won 2-1
    assert bd[1].bermila == 0
    assert bd[1].seven_of_diamonds == 1

    assert check_winner([21, 20], 21) is None
    assert check_winner([21, 19], 21) == 0


def test_feature_encoder_excludes_hidden_information() -> None:
    env_a = ChkobbaGameEnv(player_count=2, target_score=21)
    env_b = ChkobbaGameEnv(player_count=2, target_score=21)
    env_a.reset_match(seed=777)
    env_b.reset_match(seed=777)

    # Reverse hidden deck AND shuffle hidden opponent hand in env_b!
    env_b.deck.reverse()
    env_b.hands[1].reverse()

    obs_a = env_a.observe(0)
    obs_b = env_b.observe(0)
    legal_a = env_a.legal_moves(0)
    legal_b = env_b.legal_moves(0)

    assert legal_a == legal_b
    for mv_a, mv_b in zip(legal_a, legal_b):
        vec_a = encode_candidate(obs_a, mv_a)
        vec_b = encode_candidate(obs_b, mv_b)
        assert vec_a.shape == (FEATURE_DIM,)
        assert vec_a.dtype == np.float32
        assert np.array_equal(vec_a, vec_b)


def test_all_python_policies_remain_100_percent_legal() -> None:
    policies = [
        RandomLegalPolicy(),
        EasyLegalPolicy(),
        HeuristicBaselinePolicy(),
        TeacherSearchPolicy(determinizations=2, seed=55),
    ]
    for policy in policies:
        env = ChkobbaGameEnv(player_count=2, target_score=21)
        env.reset_match(seed=101)
        while env.phase == "playing":
            obs = env.observe()
            legal = enumerate_legal_moves(obs.my_hand, obs.table_cards, obs.is_final_move)
            chosen = policy.select_move(obs, legal)
            assert chosen in legal
            env.step(chosen)


def test_bundled_tflite_asset_loads_and_matches_golden_vectors() -> None:
    import json

    repo_root = Path(__file__).resolve().parents[2]
    tflite_path = repo_root / "assets" / "models" / "chkobba_ai_v1.tflite"
    golden_path = repo_root / "test" / "features" / "ai" / "fixtures" / "golden_vectors_v1.json"

    assert tflite_path.is_file()
    raw = tflite_path.read_bytes()
    assert raw[4:8] == b"TFL3"
    assert 10_000 < len(raw) < 200_000

    runner = TFLiteRunner(tflite_path)
    golden = json.loads(golden_path.read_text(encoding="utf-8"))
    for case in golden["cases"]:
        for cand in case["candidates"]:
            vec = np.array(cand["features"], dtype=np.float32)
            pred = runner.predict_one(vec)
            assert np.isfinite(pred)
            assert abs(pred - cand["tflite_score"]) < 1e-5
