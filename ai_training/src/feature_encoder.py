from __future__ import annotations

import numpy as np

from .chkobba_env import Card, LegalMove, ObservationView, VALUES_BY_RANK

FEATURE_SCHEMA_VERSION = "chkobba_feature_v1"
FEATURE_DIM = 160


def _clamp(value: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, value))


def encode_candidate(obs: ObservationView, move: LegalMove) -> np.ndarray:
    """
    Encode an observable Chkobba state + single legal candidate move into float32[160].

    Matches config/feature_schema_v1.json bit-for-bit with Dart ChkobbaFeatureEncoder.
    Strictly uses only observable fields from ObservationView (never deck or opponent hands).
    """
    features = np.zeros(FEATURE_DIM, dtype=np.float32)

    # 0..39: Controlled player hand multi-hot
    for card in obs.my_hand:
        features[card.index] = 1.0

    # 40..79: Visible table cards multi-hot
    for card in obs.table_cards:
        features[40 + card.index] = 1.0

    # 80..119: Publicly captured cards multi-hot (all players)
    all_captured_indices = set()
    for pile in obs.captured_by_player:
        for card in pile:
            features[80 + card.index] = 1.0
            all_captured_indices.add(card.index)

    # Aggregate opponent statistics (1v1 exact; multi-player uses max rival)
    p_idx = obs.player_index
    next_opp_idx = (p_idx + 1) % obs.player_count
    opp_indices = [i for i in range(obs.player_count) if i != p_idx]

    my_pile = obs.captured_by_player[p_idx]
    my_captured = len(my_pile)
    my_diamonds = sum(1 for c in my_pile if c.is_diamond)
    my_sevens = sum(1 for c in my_pile if c.is_seven)
    my_sixes = sum(1 for c in my_pile if c.is_six)
    my_has_7d = any(c.is_seven_of_diamonds for c in my_pile)

    opp_max_captured = max(len(obs.captured_by_player[i]) for i in opp_indices)
    opp_max_diamonds = max(sum(1 for c in obs.captured_by_player[i] if c.is_diamond) for i in opp_indices)
    opp_max_sevens = max(sum(1 for c in obs.captured_by_player[i] if c.is_seven) for i in opp_indices)
    opp_max_sixes = max(sum(1 for c in obs.captured_by_player[i] if c.is_six) for i in opp_indices)
    opp_has_7d = any(
        any(c.is_seven_of_diamonds for c in obs.captured_by_player[i])
        for i in opp_indices
    )
    opp_max_chkobbas = max(obs.chkobbas[i] for i in opp_indices)
    opp_max_score = max(obs.scores[i] for i in opp_indices)

    table_sum = sum(c.value for c in obs.table_cards)

    # 120..139: Observable game context (20 dims)
    features[120] = len(obs.my_hand) / 3.0
    features[121] = obs.hand_sizes[next_opp_idx] / 3.0
    features[122] = min(len(obs.table_cards), 12) / 12.0
    features[123] = min(obs.deck_size, 30) / 30.0
    features[124] = 1.0 if obs.deck_size == 0 else 0.0
    features[125] = 1.0 if obs.is_final_move else 0.0
    features[126] = my_captured / 40.0
    features[127] = opp_max_captured / 40.0
    features[128] = my_diamonds / 10.0
    features[129] = opp_max_diamonds / 10.0
    features[130] = my_sevens / 4.0
    features[131] = opp_max_sevens / 4.0
    features[132] = my_sixes / 4.0
    features[133] = opp_max_sixes / 4.0
    features[134] = 1.0 if my_has_7d else (-1.0 if opp_has_7d else 0.0)
    features[135] = min(obs.chkobbas[p_idx], 5) / 5.0
    features[136] = min(opp_max_chkobbas, 5) / 5.0
    features[137] = _clamp((obs.scores[p_idx] - opp_max_score) / 21.0, -1.0, 1.0)
    features[138] = _clamp((obs.target_score - max(obs.scores[p_idx], opp_max_score)) / 31.0, 0.0, 1.0)
    features[139] = min(table_sum, 30) / 30.0

    # Seen-card value histogram strictly from observable sets:
    # my_hand U table_cards U all captured piles
    seen_indices = (
        {c.index for c in obs.my_hand}
        | {c.index for c in obs.table_cards}
        | all_captured_indices
    )
    seen_by_value = {v: 0 for v in range(1, 11)}
    for card in obs.my_hand:
        seen_by_value[card.value] += 1
    for card in obs.table_cards:
        seen_by_value[card.value] += 1
    for pile in obs.captured_by_player:
        for card in pile:
            seen_by_value[card.value] += 1

    unseen_total = 40 - len(seen_indices)

    played = move.played_card
    captured = move.captured_cards
    is_capture = len(captured) > 0
    gained = (played, *captured) if is_capture else ()
    captured_idx_set = {c.index for c in captured}
    post_table = [c for c in obs.table_cards if c.index not in captured_idx_set]
    if not is_capture:
        post_table.append(played)
    post_table_sum = sum(c.value for c in post_table)

    gained_diamonds = sum(1 for c in gained if c.is_diamond)
    gained_sevens = sum(1 for c in gained if c.is_seven)
    gained_sixes = sum(1 for c in gained if c.is_six)
    gained_7d = any(c.is_seven_of_diamonds for c in gained)

    # Immediate Chkobba sweep risk after our move from observable unseen value counts
    if len(post_table) > 0 and 1 <= post_table_sum <= 10 and obs.hand_sizes[next_opp_idx] > 0 and unseen_total > 0:
        unseen_matching = max(0, 4 - seen_by_value[post_table_sum])
        sweep_risk = unseen_matching / unseen_total
    else:
        sweep_risk = 0.0

    # Category-lead flips (Carta, Dinari, Bermila)
    carta_flip = 1.0 if (is_capture and my_captured <= opp_max_captured and my_captured + len(gained) > opp_max_captured) else 0.0
    dinari_flip = 1.0 if (is_capture and my_diamonds <= opp_max_diamonds and my_diamonds + gained_diamonds > opp_max_diamonds) else 0.0
    bermila_before = my_sevens > opp_max_sevens or (my_sevens == opp_max_sevens and my_sixes > opp_max_sixes)
    after_7s = my_sevens + gained_sevens
    after_6s = my_sixes + gained_sixes
    bermila_after = after_7s > opp_max_sevens or (after_7s == opp_max_sevens and after_6s > opp_max_sixes)
    bermila_flip = 1.0 if (is_capture and not bermila_before and bermila_after) else 0.0
    lead_flip_score = (carta_flip + dinari_flip + bermila_flip) / 3.0

    # 140..159: Candidate action + immediate observable consequences (20 dims)
    features[140] = played.value / 10.0
    features[141] = 1.0 if played.is_diamond else 0.0
    features[142] = 1.0 if played.is_seven else 0.0
    features[143] = 1.0 if played.is_six else 0.0
    features[144] = 1.0 if played.is_seven_of_diamonds else 0.0
    features[145] = seen_by_value[played.value] / 4.0
    features[146] = 1.0 if is_capture else 0.0
    features[147] = 1.0 if len(captured) == 1 else 0.0
    features[148] = 1.0 if len(captured) >= 2 else 0.0
    features[149] = 1.0 if move.is_chkobba else 0.0
    features[150] = min(len(gained), 10) / 10.0
    features[151] = min(gained_diamonds, 6) / 6.0
    features[152] = gained_sevens / 4.0
    features[153] = gained_sixes / 4.0
    features[154] = 1.0 if gained_7d else 0.0
    features[155] = min(len(post_table), 12) / 12.0
    features[156] = 1.0 if (len(post_table) > 0 and 1 <= post_table_sum <= 10) else 0.0
    features[157] = min(post_table_sum, 30) / 30.0
    features[158] = float(sweep_risk)
    features[159] = float(lead_flip_score)

    return features


def encode_candidates_batch(obs: ObservationView, moves: list[LegalMove]) -> np.ndarray:
    if not moves:
        return np.zeros((0, FEATURE_DIM), dtype=np.float32)
    return np.stack([encode_candidate(obs, m) for m in moves], axis=0).astype(np.float32)
