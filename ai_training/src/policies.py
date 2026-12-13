from __future__ import annotations

import math
import random
from typing import Callable, List, Optional, Protocol, Sequence, Tuple

import numpy as np

from .chkobba_env import (
    ALL_CARDS,
    Card,
    LegalMove,
    ObservationView,
    calculate_round_scores,
    enumerate_legal_moves,
)
from .feature_encoder import encode_candidates_batch


def _unseen_cards(obs: ObservationView) -> Tuple[List[Card], dict[int, int]]:
    seen_indices = {c.index for c in obs.my_hand} | {c.index for c in obs.table_cards}
    seen_by_val = {v: 0 for v in range(1, 11)}
    for c in obs.my_hand:
        seen_by_val[c.value] += 1
    for c in obs.table_cards:
        seen_by_val[c.value] += 1
    for pile in obs.captured_by_player:
        for c in pile:
            seen_indices.add(c.index)
            seen_by_val[c.value] += 1
    unseen = [c for c in ALL_CARDS if c.index not in seen_indices]
    return unseen, seen_by_val


def _prob_opponent_sweeps(unseen_total: int, unseen_matching: int, opp_hand_size: int) -> float:
    if opp_hand_size <= 0 or unseen_matching <= 0 or unseen_total <= 0:
        return 0.0
    if unseen_matching > unseen_total:
        unseen_matching = unseen_total
    if opp_hand_size > unseen_total - unseen_matching:
        return 1.0
    no_hit = math.comb(unseen_total - unseen_matching, opp_hand_size) / math.comb(
        unseen_total, opp_hand_size
    )
    return max(0.0, min(1.0, 1.0 - no_hit))


def round_equity(
    my_captured: Sequence[Card],
    opp_captured: Sequence[Card],
    my_chkobbas: int,
    opp_chkobbas: int,
    table_cards: Sequence[Card],
    unseen_cards: Sequence[Card],
) -> float:
    """Continuous estimate of expected (my_round_points - opp_round_points)."""
    eq = float(my_chkobbas - opp_chkobbas)

    # 1. 7 of Diamonds (El Haya)
    if any(c.is_seven_of_diamonds for c in my_captured):
        eq += 1.0
    elif any(c.is_seven_of_diamonds for c in opp_captured):
        eq -= 1.0

    # 2. Carta (21 cards guarantees win, 20-20 is 0 pts)
    mc = len(my_captured)
    oc = len(opp_captured)
    rem_cards = len(table_cards) + len(unseen_cards)
    if mc >= 21:
        eq += 1.0
    elif oc >= 21:
        eq -= 1.0
    else:
        eq += math.tanh((mc - oc) / max(3.0, rem_cards * 0.35))

    # 3. Dinari (6 diamonds guarantees win, >5 wins unless 5-5 tie)
    md = sum(1 for c in my_captured if c.is_diamond)
    od = sum(1 for c in opp_captured if c.is_diamond)
    rem_d = sum(1 for c in table_cards if c.is_diamond) + sum(
        1 for c in unseen_cards if c.is_diamond
    )
    if md >= 6:
        eq += 1.0
    elif od >= 6:
        eq -= 1.0
    else:
        eq += math.tanh((md - od) / max(1.5, rem_d * 0.55))

    # 4. Bermila (most 7s, tiebreak most 6s)
    m7 = sum(1 for c in my_captured if c.is_seven)
    o7 = sum(1 for c in opp_captured if c.is_seven)
    m6 = sum(1 for c in my_captured if c.is_six)
    o6 = sum(1 for c in opp_captured if c.is_six)
    if m7 >= 3 or (m7 == 2 and o7 == 2 and m6 >= 3):
        eq += 1.0
    elif o7 >= 3 or (o7 == 2 and m7 == 2 and o6 >= 3):
        eq -= 1.0
    else:
        berm_diff = (m7 - o7) * 1.4 + (m6 - o6) * 0.35
        eq += math.tanh(berm_diff / 1.8)

    return eq


def tactical_score_move(
    obs: ObservationView,
    move: LegalMove,
) -> float:
    """1-ply domain-aware heuristic value for move in obs (observable-only)."""
    p = obs.player_index
    opp_idx = (p + 1) % obs.player_count
    my_pile = list(obs.captured_by_player[p])
    opp_pile = list(obs.captured_by_player[opp_idx])
    my_chk = obs.chkobbas[p]
    opp_chk = obs.chkobbas[opp_idx]

    unseen, seen_by_val = _unseen_cards(obs)
    unseen_total = len(unseen)

    played = move.played_card
    captured = move.captured_cards
    captured_ids = {c.index for c in captured}
    post_table = [c for c in obs.table_cards if c.index not in captured_ids]

    if move.is_capture:
        my_pile.append(played)
        my_pile.extend(captured)
        if move.is_chkobba:
            my_chk += 1
    else:
        post_table.append(played)

    base_eq = round_equity(my_pile, opp_pile, my_chk, opp_chk, post_table, unseen)

    # Risk of allowing immediate opponent Chkobba on next turn
    post_sum = sum(c.value for c in post_table)
    opp_hand_n = obs.hand_sizes[opp_idx]
    rem_hands_after = sum(obs.hand_sizes) - 1
    next_opp_is_final = obs.deck_size == 0 and rem_hands_after == 1

    risk_penalty = 0.0
    if post_table and 1 <= post_sum <= 10 and opp_hand_n > 0 and unseen_total > 0:
        unseen_match = max(0, 4 - seen_by_val[post_sum])
        p_sweep = _prob_opponent_sweeps(unseen_total, unseen_match, opp_hand_n)
        sweep_card_bonus = 0.16 * len(post_table)
        if any(c.is_seven_of_diamonds for c in post_table):
            sweep_card_bonus += 0.90
        sweep_card_bonus += 0.18 * sum(1 for c in post_table if c.is_diamond)
        sweep_card_bonus += 0.28 * sum(1 for c in post_table if c.is_seven)
        chk_risk = 0.0 if next_opp_is_final else 0.95
        risk_penalty = p_sweep * (chk_risk + sweep_card_bonus)

    # Slight bonus for retaining protective matching pairs or shedding dead/safe values when dropping
    tactical_adj = 0.0
    if not move.is_capture:
        if any(c.index != played.index and c.value == played.value for c in obs.my_hand):
            tactical_adj -= 0.04  # Slightly prefer breaking unsafe singles, wait: holding pairs prevents opponent match
        if played.is_seven_of_diamonds:
            tactical_adj -= 0.85  # Exposing 7D onto table is catastrophic
        elif played.is_seven:
            tactical_adj -= 0.25
        elif played.is_diamond:
            tactical_adj -= 0.12
        # Reward if card value already widely seen (safe dump)
        tactical_adj += 0.04 * seen_by_val[played.value]
        # Reward keeping table sum above 10 so opponent cannot Chkobba cleanly
        if post_sum > 10:
            tactical_adj += 0.08
    else:
        # Reward capturing high-leverage cards cleanly & reducing opp capture odds
        if any(c.is_seven_of_diamonds for c in [played, *captured]):
            tactical_adj += 0.25

    return base_eq - risk_penalty + tactical_adj


class PolicyProtocol(Protocol):
    def select_move(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> LegalMove:
        ...


class RandomLegalPolicy:
    def __init__(self, rng: Optional[random.Random] = None) -> None:
        self.rng = rng or random.Random(42)

    def select_move(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> LegalMove:
        return self.rng.choice(list(legal_moves))


class EasyLegalPolicy:
    """Rule-compliant Easy policy: prefers basic captures with controlled randomness."""

    def __init__(self, rng: Optional[random.Random] = None, capture_noise: float = 0.45) -> None:
        self.rng = rng or random.Random(42)
        self.capture_noise = capture_noise

    def select_move(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> LegalMove:
        moves = list(legal_moves)
        if len(moves) == 1:
            return moves[0]
        # Note: legal_moves obeys mandatory capture per playedCard; Easy prefers captures over drops when available.
        captures = [m for m in moves if m.is_capture]
        if captures and self.rng.random() < (1.0 - self.capture_noise * 0.5):
            return self.rng.choice(captures)
        return self.rng.choice(moves)


class HeuristicBaselinePolicy:
    """Rule-compliant deterministic tactical baseline (no hidden-info leakage)."""

    def select_move(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> LegalMove:
        return max(legal_moves, key=lambda m: tactical_score_move(obs, m))


class TeacherSearchPolicy:
    """
    Search-enhanced teacher policy using observable-only 2-ply determinized lookahead.

    Produces normalized dense action-value scores Q(s, a) across all legal actions.
    """

    def __init__(self, determinizations: int = 6, seed: int = 1234) -> None:
        self.determinizations = determinizations
        self.rng = random.Random(seed)

    def score_moves(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> List[float]:
        moves = list(legal_moves)
        if not moves:
            return []
        if len(moves) == 1:
            return [tactical_score_move(obs, moves[0])]

        p = obs.player_index
        opp_idx = (p + 1) % obs.player_count
        opp_hand_size = obs.hand_sizes[opp_idx]
        unseen_pool, _ = _unseen_cards(obs)

        # If opponent has no cards left in hand right now, 1-ply tactical evaluation is exact up to next deal
        if opp_hand_size <= 0 or len(unseen_pool) < opp_hand_size:
            return [tactical_score_move(obs, m) for m in moves]

        # When deck is empty and total unseen cards == opp_hand_size, the opponent hand is deterministic!
        exact_known_endgame = obs.deck_size == 0 and len(unseen_pool) == opp_hand_size
        n_det = 1 if exact_known_endgame else min(self.determinizations, 8)
        sampled_opp_hands: List[List[Card]] = []
        if exact_known_endgame:
            sampled_opp_hands.append(list(unseen_pool))
        else:
            for _ in range(n_det):
                sampled_opp_hands.append(self.rng.sample(unseen_pool, opp_hand_size))

        rem_hands_after_my_play = sum(obs.hand_sizes) - 1
        opp_is_final = obs.deck_size == 0 and rem_hands_after_my_play == 1

        q_values: List[float] = []
        for mv in moves:
            immediate_val = tactical_score_move(obs, mv)

            # Simulate post-move state
            my_pile_after = list(obs.captured_by_player[p])
            my_chk_after = obs.chkobbas[p]
            captured_ids = {c.index for c in mv.captured_cards}
            table_after = [c for c in obs.table_cards if c.index not in captured_ids]
            if mv.is_capture:
                my_pile_after.append(mv.played_card)
                my_pile_after.extend(mv.captured_cards)
                if mv.is_chkobba:
                    my_chk_after += 1
            else:
                table_after.append(mv.played_card)

            my_hand_after = tuple(c for c in obs.my_hand if c.index != mv.played_card.index)

            reply_equities: List[float] = []
            for opp_hand in sampled_opp_hands:
                opp_moves = enumerate_legal_moves(
                    opp_hand,
                    table_after,
                    is_final_move=opp_is_final,
                )
                opp_obs = ObservationView(
                    player_index=opp_idx,
                    player_count=obs.player_count,
                    my_hand=tuple(opp_hand),
                    table_cards=tuple(table_after),
                    captured_by_player=tuple(
                        tuple(my_pile_after) if i == p else obs.captured_by_player[i]
                        for i in range(obs.player_count)
                    ),
                    hand_sizes=tuple(
                        len(my_hand_after) if i == p else obs.hand_sizes[i]
                        for i in range(obs.player_count)
                    ),
                    deck_size=obs.deck_size,
                    is_final_move=opp_is_final,
                    chkobbas=tuple(
                        my_chk_after if i == p else obs.chkobbas[i]
                        for i in range(obs.player_count)
                    ),
                    scores=obs.scores,
                    target_score=obs.target_score,
                    round_number=obs.round_number,
                )
                # Opponent selects their best tactical response
                best_opp_mv = max(opp_moves, key=lambda om: tactical_score_move(opp_obs, om))

                opp_pile_2 = list(obs.captured_by_player[opp_idx])
                opp_chk_2 = obs.chkobbas[opp_idx]
                c2_ids = {c.index for c in best_opp_mv.captured_cards}
                table_2 = [c for c in table_after if c.index not in c2_ids]
                if best_opp_mv.is_capture:
                    opp_pile_2.append(best_opp_mv.played_card)
                    opp_pile_2.extend(best_opp_mv.captured_cards)
                    if best_opp_mv.is_chkobba:
                        opp_chk_2 += 1
                else:
                    table_2.append(best_opp_mv.played_card)

                # Remaining unseen after opp reveals best_opp_mv.played_card
                rem_unseen = [c for c in unseen_pool if c.index != best_opp_mv.played_card.index]

                # Exact round end scoring if that was literally the final card of round
                if obs.deck_size == 0 and rem_hands_after_my_play == 1:
                    last_cap = opp_idx if best_opp_mv.is_capture else (p if mv.is_capture else None)
                    p0_final = list(my_pile_after)
                    p1_final = list(opp_pile_2)
                    if last_cap == p:
                        p0_final.extend(table_2)
                    elif last_cap == opp_idx:
                        p1_final.extend(table_2)
                    bd = calculate_round_scores([p0_final, p1_final], [my_chk_after, opp_chk_2])
                    val_2 = float(bd[0].total - bd[1].total)
                else:
                    # Evaluate my equity minus immediate risk from my remaining hand state
                    val_2 = round_equity(
                        my_pile_after,
                        opp_pile_2,
                        my_chk_after,
                        opp_chk_2,
                        table_2,
                        rem_unseen,
                    )
                    # Add mild follow-up capture bonus if our remaining hand matches new table_2
                    if my_hand_after and table_2:
                        followup = enumerate_legal_moves(
                            my_hand_after, table_2, is_final_move=False
                        )
                        if any(fm.is_capture for fm in followup):
                            val_2 += 0.14
                        if any(fm.is_chkobba for fm in followup):
                            val_2 += 0.35

                reply_equities.append(val_2)

            mean_2ply = sum(reply_equities) / len(reply_equities)
            # Combine 1-ply risk awareness + 2-ply opponent-response equity
            q_values.append(0.35 * immediate_val + 0.65 * mean_2ply)

        return q_values

    def select_move(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> LegalMove:
        scores = self.score_moves(obs, legal_moves)
        best_idx = max(range(len(legal_moves)), key=lambda i: scores[i])
        return legal_moves[best_idx]


class ScorerModelPolicy:
    """Medium difficulty: scores all legal candidates using trained neural model (1-ply)."""

    def __init__(self, predict_fn: Callable[[np.ndarray], np.ndarray]) -> None:
        self.predict_fn = predict_fn

    def score_moves(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> List[float]:
        x = encode_candidates_batch(obs, list(legal_moves))
        preds = self.predict_fn(x).reshape(-1)
        return [float(v) for v in preds]

    def select_move(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> LegalMove:
        if len(legal_moves) == 1:
            return legal_moves[0]
        scores = self.score_moves(obs, legal_moves)
        best_idx = max(range(len(legal_moves)), key=lambda i: scores[i])
        return legal_moves[best_idx]


class NeuralSearchPolicy:
    """Hard/Expert difficulty: trained NN + bounded observable-only 2-ply lookahead."""

    def __init__(
        self,
        predict_fn: Callable[[np.ndarray], np.ndarray],
        determinizations: int = 4,
        seed: int = 2026,
    ) -> None:
        self.predict_fn = predict_fn
        self.determinizations = determinizations
        self.rng = random.Random(seed)

    def score_moves(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> List[float]:
        moves = list(legal_moves)
        if len(moves) == 1:
            return [0.0]

        base_x = encode_candidates_batch(obs, moves)
        nn_prior = self.predict_fn(base_x).reshape(-1)

        p = obs.player_index
        opp_idx = (p + 1) % obs.player_count
        opp_hand_size = obs.hand_sizes[opp_idx]
        unseen_pool, _ = _unseen_cards(obs)

        if opp_hand_size <= 0 or len(unseen_pool) < opp_hand_size:
            return [float(v) for v in nn_prior]

        exact_known = obs.deck_size == 0 and len(unseen_pool) == opp_hand_size
        n_det = 1 if exact_known else min(self.determinizations, 8)
        samples = (
            [list(unseen_pool)]
            if exact_known
            else [self.rng.sample(unseen_pool, opp_hand_size) for _ in range(n_det)]
        )

        rem_hands_after = sum(obs.hand_sizes) - 1
        opp_is_final = obs.deck_size == 0 and rem_hands_after == 1

        combined_scores: List[float] = []
        for idx, mv in enumerate(moves):
            my_pile_after = list(obs.captured_by_player[p])
            my_chk_after = obs.chkobbas[p]
            captured_ids = {c.index for c in mv.captured_cards}
            table_after = [c for c in obs.table_cards if c.index not in captured_ids]
            if mv.is_capture:
                my_pile_after.append(mv.played_card)
                my_pile_after.extend(mv.captured_cards)
                if mv.is_chkobba:
                    my_chk_after += 1
            else:
                table_after.append(mv.played_card)

            my_hand_after = tuple(c for c in obs.my_hand if c.index != mv.played_card.index)

            opp_penalties: List[float] = []
            for opp_hand in samples:
                opp_moves = enumerate_legal_moves(
                    opp_hand,
                    table_after,
                    is_final_move=opp_is_final,
                )
                opp_obs = ObservationView(
                    player_index=opp_idx,
                    player_count=obs.player_count,
                    my_hand=tuple(opp_hand),
                    table_cards=tuple(table_after),
                    captured_by_player=tuple(
                        tuple(my_pile_after) if i == p else obs.captured_by_player[i]
                        for i in range(obs.player_count)
                    ),
                    hand_sizes=tuple(
                        len(my_hand_after) if i == p else obs.hand_sizes[i]
                        for i in range(obs.player_count)
                    ),
                    deck_size=obs.deck_size,
                    is_final_move=opp_is_final,
                    chkobbas=tuple(
                        my_chk_after if i == p else obs.chkobbas[i]
                        for i in range(obs.player_count)
                    ),
                    scores=obs.scores,
                    target_score=obs.target_score,
                    round_number=obs.round_number,
                )
                opp_x = encode_candidates_batch(opp_obs, opp_moves)
                opp_vals = self.predict_fn(opp_x).reshape(-1)
                best_opp_score = float(np.max(opp_vals))
                opp_penalties.append(-best_opp_score)

            avg_reply_val = sum(opp_penalties) / len(opp_penalties)
            combined_scores.append(0.55 * float(nn_prior[idx]) + 0.45 * avg_reply_val)

        return combined_scores

    def select_move(self, obs: ObservationView, legal_moves: Sequence[LegalMove]) -> LegalMove:
        scores = self.score_moves(obs, legal_moves)
        best_idx = max(range(len(legal_moves)), key=lambda i: scores[i])
        return legal_moves[best_idx]
