from __future__ import annotations

from dataclasses import dataclass
import random
from typing import Dict, List, Optional, Sequence, Tuple

SUITS: Tuple[str, ...] = ("hearts", "diamonds", "clubs", "spades")
RANKS: Tuple[int, ...] = (1, 2, 3, 4, 5, 6, 7, 11, 12, 13)
VALUES_BY_RANK: Dict[int, int] = {
    1: 1,
    2: 2,
    3: 3,
    4: 4,
    5: 5,
    6: 6,
    7: 7,
    11: 9,  # Jack
    12: 8,  # Queen
    13: 10,  # King
}
VALID_TARGET_SCORES: Tuple[int, ...] = (11, 21, 31)
CARDS_PER_DEAL = 3
INITIAL_TABLE_CARDS = 4
MIN_POINT_LEAD_TO_WIN = 2


@dataclass(frozen=True, order=True)
class Card:
    index: int
    rank: int
    suit: str
    value: int
    id: str

    @property
    def is_seven_of_diamonds(self) -> bool:
        return self.rank == 7 and self.suit == "diamonds"

    @property
    def is_seven(self) -> bool:
        return self.rank == 7

    @property
    def is_six(self) -> bool:
        return self.rank == 6

    @property
    def is_diamond(self) -> bool:
        return self.suit == "diamonds"


def _build_deck_lookup() -> Tuple[Tuple[Card, ...], Dict[Tuple[int, str], Card], Dict[str, Card]]:
    cards: List[Card] = []
    by_rs: Dict[Tuple[int, str], Card] = {}
    by_id: Dict[str, Card] = {}
    idx = 0
    for suit in SUITS:
        for rank in RANKS:
            cid = f"{rank}_{suit}"
            c = Card(
                index=idx,
                rank=rank,
                suit=suit,
                value=VALUES_BY_RANK[rank],
                id=cid,
            )
            cards.append(c)
            by_rs[(rank, suit)] = c
            by_id[cid] = c
            idx += 1
    return tuple(cards), by_rs, by_id


ALL_CARDS, _CARDS_BY_RS, _CARDS_BY_ID = _build_deck_lookup()


def card_from_rank_suit(rank: int, suit: str) -> Card:
    if (rank, suit) not in _CARDS_BY_RS:
        raise ValueError(f"Invalid card rank={rank}, suit={suit}")
    return _CARDS_BY_RS[(rank, suit)]


def card_from_id(card_id: str) -> Card:
    if card_id not in _CARDS_BY_ID:
        raise ValueError(f"Invalid card id={card_id}")
    return _CARDS_BY_ID[card_id]


@dataclass(frozen=True)
class LegalMove:
    played_card: Card
    captured_cards: Tuple[Card, ...]
    is_chkobba: bool

    @property
    def is_capture(self) -> bool:
        return len(self.captured_cards) > 0

    @property
    def is_single_capture(self) -> bool:
        return len(self.captured_cards) == 1

    @property
    def is_sum_capture(self) -> bool:
        return len(self.captured_cards) >= 2


def find_single_matches(played_card: Card, table_cards: Sequence[Card]) -> List[Card]:
    return [c for c in table_cards if c.value == played_card.value]


def find_sum_combinations(played_card: Card, table_cards: Sequence[Card]) -> List[Tuple[Card, ...]]:
    results: List[Tuple[Card, ...]] = []
    target = played_card.value
    n = len(table_cards)

    def dfs(start: int, current_sum: int, chosen: List[Card]) -> None:
        if current_sum == target and len(chosen) > 1:
            results.append(tuple(chosen))
            return
        if current_sum >= target or start >= n:
            return
        for i in range(start, n):
            c = table_cards[i]
            if current_sum + c.value <= target:
                chosen.append(c)
                dfs(i + 1, current_sum + c.value, chosen)
                chosen.pop()

    dfs(0, 0, [])
    return results


def enumerate_legal_moves_for_card(
    played_card: Card,
    table_cards: Sequence[Card],
    is_final_move: bool,
) -> List[LegalMove]:
    single_matches = find_single_matches(played_card, table_cards)
    if single_matches:
        is_chk = (not is_final_move) and len(table_cards) == 1
        return [LegalMove(played_card, (m,), is_chkobba=is_chk) for m in single_matches]

    sum_combos = find_sum_combinations(played_card, table_cards)
    if sum_combos:
        moves: List[LegalMove] = []
        for combo in sum_combos:
            is_chk = (not is_final_move) and len(table_cards) == len(combo) and len(table_cards) > 0
            moves.append(LegalMove(played_card, combo, is_chkobba=is_chk))
        return moves

    return [LegalMove(played_card, (), is_chkobba=False)]


def enumerate_legal_moves(
    hand: Sequence[Card],
    table_cards: Sequence[Card],
    is_final_move: bool,
) -> List[LegalMove]:
    moves: List[LegalMove] = []
    seen_keys = set()
    for played_card in hand:
        for mv in enumerate_legal_moves_for_card(played_card, table_cards, is_final_move):
            key = (mv.played_card.index, tuple(sorted(c.index for c in mv.captured_cards)))
            if key not in seen_keys:
                seen_keys.add(key)
                moves.append(mv)
    return moves


def is_valid_move(
    hand: Sequence[Card],
    table_cards: Sequence[Card],
    played_card: Card,
    selected_cards: Sequence[Card],
) -> bool:
    if played_card not in hand:
        return False
    legal = enumerate_legal_moves_for_card(played_card, table_cards, is_final_move=False)
    selected_sorted = tuple(sorted(c.index for c in selected_cards))
    return any(tuple(sorted(c.index for c in mv.captured_cards)) == selected_sorted for mv in legal)


@dataclass(frozen=True)
class ObservationView:
    """Strictly observable snapshot exposed to AI policies (zero deck/opponent-hand leakage)."""

    player_index: int
    player_count: int
    my_hand: Tuple[Card, ...]
    table_cards: Tuple[Card, ...]
    captured_by_player: Tuple[Tuple[Card, ...], ...]
    hand_sizes: Tuple[int, ...]
    deck_size: int
    is_final_move: bool
    chkobbas: Tuple[int, ...]
    scores: Tuple[int, ...]
    target_score: int
    round_number: int


@dataclass
class RoundScoreBreakdown:
    carta: int
    dinari: int
    seven_of_diamonds: int
    bermila: int
    chkobba: int

    @property
    def total(self) -> int:
        return self.carta + self.dinari + self.seven_of_diamonds + self.bermila + self.chkobba


def calculate_round_scores(
    captured_by_player: Sequence[Sequence[Card]],
    chkobbas: Sequence[int],
) -> List[RoundScoreBreakdown]:
    n = len(captured_by_player)
    carta = [0] * n
    dinari = [0] * n
    seven_d = [0] * n
    bermila = [0] * n

    # Carta (strict most captured cards)
    counts = sorted(((len(captured_by_player[i]), i) for i in range(n)), reverse=True)
    if n == 1 or counts[0][0] > counts[1][0]:
        carta[counts[0][1]] = 1

    # Dinari (strict most diamonds)
    dias = sorted(
        ((sum(1 for c in captured_by_player[i] if c.is_diamond), i) for i in range(n)),
        reverse=True,
    )
    if n == 1 or dias[0][0] > dias[1][0]:
        dinari[dias[0][1]] = 1

    # 7 of Diamonds
    for i in range(n):
        if any(c.is_seven_of_diamonds for c in captured_by_player[i]):
            seven_d[i] = 1
            break

    # Bermila (most 7s, tie-break most 6s)
    berms = sorted(
        (
            (
                sum(1 for c in captured_by_player[i] if c.is_seven),
                sum(1 for c in captured_by_player[i] if c.is_six),
                i,
            )
            for i in range(n)
        ),
        reverse=True,
    )
    if n == 1 or (berms[0][0], berms[0][1]) != (berms[1][0], berms[1][1]):
        bermila[berms[0][2]] = 1

    return [
        RoundScoreBreakdown(
            carta=carta[i],
            dinari=dinari[i],
            seven_of_diamonds=seven_d[i],
            bermila=bermila[i],
            chkobba=chkobbas[i],
        )
        for i in range(n)
    ]


def check_winner(scores: Sequence[int], target_score: int) -> Optional[int]:
    ranked = sorted(((s, i) for i, s in enumerate(scores)), reverse=True)
    if ranked[0][0] < target_score:
        return None
    if len(ranked) > 1 and ranked[0][0] - ranked[1][0] < MIN_POINT_LEAD_TO_WIN:
        return None
    return ranked[0][1]


class ChkobbaGameEnv:
    """Fast, Phase 02A-faithful Tunisian Chkobba simulator."""

    def __init__(
        self,
        player_count: int = 2,
        target_score: int = 21,
        rng: Optional[random.Random] = None,
    ) -> None:
        if player_count < 2 or player_count > 4:
            raise ValueError(f"Unsupported player_count={player_count}")
        if target_score not in VALID_TARGET_SCORES:
            raise ValueError(f"Unsupported target_score={target_score}")
        self.player_count = player_count
        self.target_score = target_score
        self.rng = rng or random.Random()
        self.phase: str = "setup"
        self.round_number: int = 1
        self.scores: List[int] = [0] * player_count
        self.hands: List[List[Card]] = [[] for _ in range(player_count)]
        self.captured: List[List[Card]] = [[] for _ in range(player_count)]
        self.chkobbas: List[int] = [0] * player_count
        self.table: List[Card] = []
        self.deck: List[Card] = []
        self.current_player: int = 0
        self.last_capturer: Optional[int] = None
        self.winner: Optional[int] = None
        self.last_round_breakdown: Optional[List[RoundScoreBreakdown]] = None

    def reset_match(self, seed: Optional[int] = None) -> ObservationView:
        if seed is not None:
            self.rng = random.Random(seed)
        self.scores = [0] * self.player_count
        self.round_number = 1
        self.winner = None
        self.last_round_breakdown = None
        return self.start_round(round_number=1)

    def start_round(self, round_number: Optional[int] = None) -> ObservationView:
        if round_number is not None:
            self.round_number = round_number
        deck = list(ALL_CARDS)
        self.rng.shuffle(deck)
        self.hands = [[] for _ in range(self.player_count)]
        self.captured = [[] for _ in range(self.player_count)]
        self.chkobbas = [0] * self.player_count
        self.last_capturer = None
        self.current_player = 0  # Matches GameState.resolveStartingPlayerIndex provisional policy

        for p in range(self.player_count):
            self.hands[p] = deck[:CARDS_PER_DEAL]
            deck = deck[CARDS_PER_DEAL:]
        self.table = deck[:INITIAL_TABLE_CARDS]
        self.deck = deck[INITIAL_TABLE_CARDS:]
        self.phase = "playing"
        return self.observe(self.current_player)

    @property
    def is_final_move_for_current_play(self) -> bool:
        if self.phase != "playing" or self.deck:
            return False
        return sum(len(h) for h in self.hands) == 1

    def observe(self, player_index: Optional[int] = None) -> ObservationView:
        idx = self.current_player if player_index is None else player_index
        return ObservationView(
            player_index=idx,
            player_count=self.player_count,
            my_hand=tuple(self.hands[idx]),
            table_cards=tuple(self.table),
            captured_by_player=tuple(tuple(pile) for pile in self.captured),
            hand_sizes=tuple(len(h) for h in self.hands),
            deck_size=len(self.deck),
            is_final_move=self.is_final_move_for_current_play,
            chkobbas=tuple(self.chkobbas),
            scores=tuple(self.scores),
            target_score=self.target_score,
            round_number=self.round_number,
        )

    def legal_moves(self, player_index: Optional[int] = None) -> List[LegalMove]:
        idx = self.current_player if player_index is None else player_index
        return enumerate_legal_moves(
            self.hands[idx],
            self.table,
            self.is_final_move_for_current_play,
        )

    def step(self, move: LegalMove) -> Tuple[str, Optional[List[RoundScoreBreakdown]]]:
        if self.phase != "playing":
            raise RuntimeError(f"Cannot step when phase={self.phase}")
        p = self.current_player
        hand = self.hands[p]
        if move.played_card not in hand:
            raise ValueError("Played card not in hand")
        if not is_valid_move(hand, self.table, move.played_card, move.captured_cards):
            raise ValueError(f"Illegal move: {move}")
        expected_chk = (
            move.is_capture
            and not self.is_final_move_for_current_play
            and len(self.table) > 0
            and len(move.captured_cards) == len(self.table)
            and {c.index for c in move.captured_cards} == {c.index for c in self.table}
        )
        if move.is_chkobba != expected_chk:
            raise ValueError("Inconsistent is_chkobba flag")

        # Execute action cleanly
        hand.remove(move.played_card)
        if move.is_capture:
            for c in move.captured_cards:
                self.table.remove(c)
            self.captured[p].append(move.played_card)
            self.captured[p].extend(move.captured_cards)
            if move.is_chkobba:
                self.chkobbas[p] += 1
            self.last_capturer = p
        else:
            self.table.append(move.played_card)

        self.current_player = (self.current_player + 1) % self.player_count

        if all(len(h) == 0 for h in self.hands):
            if not self.deck:
                return self._finish_round()
            for idx in range(self.player_count):
                self.hands[idx] = self.deck[:CARDS_PER_DEAL]
                self.deck = self.deck[CARDS_PER_DEAL:]

        return self.phase, None

    def _finish_round(self) -> Tuple[str, List[RoundScoreBreakdown]]:
        if self.last_capturer is not None and self.table:
            self.captured[self.last_capturer].extend(self.table)
            self.table = []
        breakdown = calculate_round_scores(self.captured, self.chkobbas)
        self.last_round_breakdown = breakdown
        for i in range(self.player_count):
            self.scores[i] += breakdown[i].total
        winner = check_winner(self.scores, self.target_score)
        if winner is not None:
            self.winner = winner
            self.phase = "game_end"
        else:
            self.phase = "round_end"
        return self.phase, breakdown
