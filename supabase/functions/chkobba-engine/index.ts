import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

interface Card {
  rank: number;
  suit: string;
  id: string;
}

interface PlayerState {
  id: string;
  name: string;
  type: "human" | "online";
  hand: Card[];
  capturedCards: Card[];
  chkobbas: number;
  score: number;
  avatarUrl: string | null;
  isCurrentTurn: boolean;
  aiDifficulty: string | null;
}

interface TeamState {
  id: string;
  name: string;
  players: PlayerState[];
  capturedCards: Card[];
  score: number;
  chkobbas: number;
}

interface CaptureRecord {
  playedCard: Card;
  capturedCards: Card[];
  playerId: string;
  timestamp: string;
  isChkobba: boolean;
}

interface FullGameState {
  gameId: string;
  phase: "setup" | "dealing" | "playing" | "roundEnd" | "gameEnd";
  players: PlayerState[];
  teams: TeamState[];
  currentPlayerIndex: number;
  tableCards: Card[];
  deck: Card[];
  captureHistory: CaptureRecord[];
  lastCapturerPlayerId: string | null;
  targetScore: number;
  roundNumber: number;
  isFinalMove: boolean;
  winnerPlayerId: string | null;
  winnerTeamId: string | null;
  startTime: string;
  lastActionTime: string;
}

const SUITS = ["hearts", "diamonds", "clubs", "spades"];
const RANKS = [1, 2, 3, 4, 5, 6, 7, 11, 12, 13];
const TURN_SECONDS = 35;

function cardValue(rank: number): number {
  if (rank === 12) return 8; // Queen (Moujira)
  if (rank === 11) return 9; // Jack (Kawel)
  if (rank === 13) return 10; // King (Ray)
  return rank;
}

function createShuffledDeck(): Card[] {
  const deck: Card[] = [];
  for (const suit of SUITS) {
    for (const rank of RANKS) {
      deck.push({ rank, suit, id: `${rank}_${suit}` });
    }
  }
  const rand = new Uint32Array(deck.length);
  crypto.getRandomValues(rand);
  for (let i = deck.length - 1; i > 0; i--) {
    const j = rand[i] % (i + 1);
    const tmp = deck[i];
    deck[i] = deck[j];
    deck[j] = tmp;
  }
  return deck;
}

function findSumCombos(playedVal: number, table: Card[]): Card[][] {
  const results: Card[][] = [];
  function backtrack(start: number, curSum: number, chosen: Card[]) {
    if (curSum === playedVal && chosen.length >= 2) {
      results.push([...chosen]);
      return;
    }
    if (curSum > playedVal) return;
    for (let i = start; i < table.length; i++) {
      const val = cardValue(table[i].rank);
      if (curSum + val <= playedVal) {
        chosen.push(table[i]);
        backtrack(i + 1, curSum + val, chosen);
        chosen.pop();
      }
    }
  }
  backtrack(0, 0, []);
  return results;
}

function findBestCapture(played: Card, table: Card[]): Card[] {
  const pVal = cardValue(played.rank);
  const singleMatches = table.filter((c) => cardValue(c.rank) === pVal);
  if (singleMatches.length > 0) {
    const sorted = [...singleMatches].sort((a, b) => {
      const a7d = a.rank === 7 && a.suit === "diamonds" ? 1 : 0;
      const b7d = b.rank === 7 && b.suit === "diamonds" ? 1 : 0;
      if (a7d !== b7d) return b7d - a7d;
      const a7 = a.rank === 7 ? 1 : 0;
      const b7 = b.rank === 7 ? 1 : 0;
      if (a7 !== b7) return b7 - a7;
      const ad = a.suit === "diamonds" ? 1 : 0;
      const bd = b.suit === "diamonds" ? 1 : 0;
      return bd - ad;
    });
    return [sorted[0]];
  }
  const combos = findSumCombos(pVal, table);
  if (combos.length === 0) return [];
  combos.sort((a, b) => b.length - a.length);
  return combos[0];
}

function isValidCapture(
  playedCard: Card,
  selectedCards: Card[],
  tableCards: Card[],
  playerHand: Card[],
): boolean {
  if (!playerHand.some((c) => c.id === playedCard.id)) return false;

  const seen = new Set<string>();
  for (const c of selectedCards) {
    if (seen.has(c.id)) return false;
    seen.add(c.id);
    if (!tableCards.some((tc) => tc.id === c.id)) return false;
  }

  const pVal = cardValue(playedCard.rank);
  const singleMatches = tableCards.filter((c) => cardValue(c.rank) === pVal);
  const combos = singleMatches.length > 0 ? [] : findSumCombos(pVal, tableCards);
  const hasLegalCapture = singleMatches.length > 0 || combos.length > 0;

  if (selectedCards.length === 0) {
    return !hasLegalCapture;
  }

  if (singleMatches.length > 0) {
    return (
      selectedCards.length === 1 &&
      cardValue(selectedCards[0].rank) === pVal
    );
  }

  if (selectedCards.length < 2) return false;
  const sum = selectedCards.reduce((acc, c) => acc + cardValue(c.rank), 0);
  return sum === pVal;
}

function computeIsFinalMove(state: FullGameState): boolean {
  if (state.phase !== "playing" || state.deck.length > 0) return false;
  const remaining = state.players.reduce((s, p) => s + p.hand.length, 0);
  return remaining === 1;
}

function syncTeams(state: FullGameState): TeamState[] {
  if (state.teams.length !== 2) return state.teams;
  return state.teams.map((t) => {
    const members = t.players.map(
      (m) => state.players.find((p) => p.id === m.id) ?? m,
    );
    const capturedCards = members.flatMap((m) => m.capturedCards);
    const chkobbas = members.reduce((s, m) => s + m.chkobbas, 0);
    return { ...t, players: members, capturedCards, chkobbas };
  });
}

function scoreSides(
  sides: { id: string; capturedCards: Card[]; chkobbas: number; score: number }[],
): Record<string, { carta: number; dinari: number; haya: number; bermila: number; chkobba: number; total: number }> {
  const res: Record<string, { carta: number; dinari: number; haya: number; bermila: number; chkobba: number; total: number }> = {};
  for (const s of sides) {
    res[s.id] = {
      carta: 0,
      dinari: 0,
      haya: 0,
      bermila: 0,
      chkobba: s.chkobbas,
      total: s.chkobbas,
    };
  }
  const byCards = [...sides].sort((a, b) => b.capturedCards.length - a.capturedCards.length);
  if (byCards.length >= 2 && byCards[0].capturedCards.length > byCards[1].capturedCards.length) {
    res[byCards[0].id].carta = 1;
    res[byCards[0].id].total += 1;
  }
  const dias = (c: Card[]) => c.filter((x) => x.suit === "diamonds").length;
  const byDia = [...sides].sort((a, b) => dias(b.capturedCards) - dias(a.capturedCards));
  if (byDia.length >= 2 && dias(byDia[0].capturedCards) > dias(byDia[1].capturedCards)) {
    res[byDia[0].id].dinari = 1;
    res[byDia[0].id].total += 1;
  }
  for (const s of sides) {
    if (s.capturedCards.some((c) => c.rank === 7 && c.suit === "diamonds")) {
      res[s.id].haya = 1;
      res[s.id].total += 1;
      break;
    }
  }
  const sevens = (c: Card[]) => c.filter((x) => x.rank === 7).length;
  const sixes = (c: Card[]) => c.filter((x) => x.rank === 6).length;
  const byBermila = [...sides].sort((a, b) => {
    const d7 = sevens(b.capturedCards) - sevens(a.capturedCards);
    if (d7 !== 0) return d7;
    return sixes(b.capturedCards) - sixes(a.capturedCards);
  });
  if (
    byBermila.length >= 2 &&
    (sevens(byBermila[0].capturedCards) > sevens(byBermila[1].capturedCards) ||
      (sevens(byBermila[0].capturedCards) === sevens(byBermila[1].capturedCards) &&
        sixes(byBermila[0].capturedCards) > sixes(byBermila[1].capturedCards)))
  ) {
    res[byBermila[0].id].bermila = 1;
    res[byBermila[0].id].total += 1;
  }
  return res;
}

function checkWinnerId(
  sides: { id: string; score: number }[],
  targetScore: number,
): string | null {
  const sorted = [...sides].sort((a, b) => b.score - a.score);
  const leader = sorted[0];
  if (!leader || leader.score < targetScore) return null;
  if (sorted.length > 1 && leader.score - sorted[1].score < 2) return null;
  return leader.id;
}

function dealInitial(state: FullGameState): FullGameState {
  const deck = [...state.deck];
  const players = state.players.map((p) => ({
    ...p,
    hand: deck.splice(0, 3),
    capturedCards: [],
    chkobbas: 0,
    isCurrentTurn: p.id === state.players[state.currentPlayerIndex].id,
  }));
  const tableCards = deck.splice(0, 4);
  const next: FullGameState = {
    ...state,
    phase: "playing",
    players,
    tableCards,
    deck,
    captureHistory: [],
    lastCapturerPlayerId: null,
    lastActionTime: new Date().toISOString(),
  };
  next.teams = syncTeams(next);
  next.isFinalMove = computeIsFinalMove(next);
  return next;
}

function applyPlayMove(
  state: FullGameState,
  playerId: string,
  playedCard: Card,
  selectedCards: Card[],
): FullGameState {
  const actor = state.players[state.currentPlayerIndex];
  if (!actor || actor.id !== playerId) {
    throw new Error("NOT_YOUR_TURN");
  }
  if (state.phase !== "playing") {
    throw new Error("NOT_PLAYING_PHASE");
  }
  if (!isValidCapture(playedCard, selectedCards, state.tableCards, actor.hand)) {
    throw new Error("INVALID_CAPTURE");
  }

  const isFinal = computeIsFinalMove(state);
  const isCapture = selectedCards.length > 0;
  const isChkobba =
    isCapture && !isFinal && selectedCards.length === state.tableCards.length;

  const selectedIds = new Set(selectedCards.map((c) => c.id));
  const nextTable = isCapture
    ? state.tableCards.filter((c) => !selectedIds.has(c.id))
    : [...state.tableCards, playedCard];

  const nowIso = new Date().toISOString();
  const captureRec: CaptureRecord = {
    playedCard,
    capturedCards: selectedCards,
    playerId,
    timestamp: nowIso,
    isChkobba,
  };

  let players = state.players.map((p, idx) => {
    if (idx !== state.currentPlayerIndex) return { ...p, isCurrentTurn: false };
    return {
      ...p,
      hand: p.hand.filter((c) => c.id !== playedCard.id),
      capturedCards: isCapture
        ? [...p.capturedCards, playedCard, ...selectedCards]
        : p.capturedCards,
      chkobbas: p.chkobbas + (isChkobba ? 1 : 0),
      isCurrentTurn: false,
    };
  });

  const nextIdx = (state.currentPlayerIndex + 1) % players.length;
  players[nextIdx] = { ...players[nextIdx], isCurrentTurn: true };

  let next: FullGameState = {
    ...state,
    players,
    currentPlayerIndex: nextIdx,
    tableCards: nextTable,
    captureHistory: [...state.captureHistory, captureRec],
    lastCapturerPlayerId: isCapture ? playerId : state.lastCapturerPlayerId,
    lastActionTime: nowIso,
  };
  next.teams = syncTeams(next);

  const allEmpty = next.players.every((p) => p.hand.length === 0);
  if (allEmpty) {
    if (next.deck.length >= next.players.length * 3) {
      const remDeck = [...next.deck];
      next.players = next.players.map((p) => ({
        ...p,
        hand: remDeck.splice(0, 3),
      }));
      next.deck = remDeck;
      next.teams = syncTeams(next);
    } else {
      // Round ends: remaining table cards go to last capturer
      if (next.lastCapturerPlayerId && next.tableCards.length > 0) {
        next.players = next.players.map((p) =>
          p.id === next.lastCapturerPlayerId
            ? { ...p, capturedCards: [...p.capturedCards, ...next.tableCards] }
            : p,
        );
      }
      next.tableCards = [];
      next.phase = "roundEnd";
      next.teams = syncTeams(next);

      if (next.teams.length === 2) {
        const teamScores = scoreSides(next.teams);
        next.teams = next.teams.map((t) => ({
          ...t,
          score: t.score + teamScores[t.id].total,
        }));
        next.players = next.players.map((p) => {
          const team = next.teams.find((t) => t.players.some((m) => m.id === p.id));
          return { ...p, score: team ? team.score : p.score };
        });
        const winTeamId = checkWinnerId(next.teams, next.targetScore);
        if (winTeamId) {
          const winTeam = next.teams.find((t) => t.id === winTeamId)!;
          next.phase = "gameEnd";
          next.winnerTeamId = winTeamId;
          next.winnerPlayerId = winTeam.players[0].id;
        }
      } else {
        const pScores = scoreSides(next.players);
        next.players = next.players.map((p) => ({
          ...p,
          score: p.score + pScores[p.id].total,
        }));
        const winPid = checkWinnerId(next.players, next.targetScore);
        if (winPid) {
          next.phase = "gameEnd";
          next.winnerPlayerId = winPid;
        }
      }
    }
  }

  next.isFinalMove = computeIsFinalMove(next);
  return next;
}

function projectStateForPlayer(state: FullGameState, playerId: string) {
  const hiddenCard = { rank: 0, suit: "hidden", id: "hidden" };
  return {
    ...state,
    deckCount: state.deck.length,
    deck: state.deck.map(() => hiddenCard),
    players: state.players.map((p) => ({
      ...p,
      hand: p.id === playerId ? p.hand : p.hand.map(() => hiddenCard),
    })),
    teams: state.teams.map((t) => ({
      ...t,
      players: t.players.map((p) => ({
        ...p,
        hand: p.id === playerId ? p.hand : p.hand.map(() => hiddenCard),
      })),
    })),
  };
}

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    },
  });
}

function randomMatchCode(): string {
  const chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const bytes = new Uint8Array(6);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (b) => chars[b % chars.length]).join("");
}

async function persistViews(
  admin: ReturnType<typeof createClient>,
  matchId: string,
  state: FullGameState,
  version: number,
  deadlineIso: string | null,
) {
  await admin.from("match_private_state").upsert({
    match_id: matchId,
    full_state: state,
    state_version: version,
    updated_at: new Date().toISOString(),
  });

  const viewRows = state.players.map((p) => ({
    match_id: matchId,
    player_id: p.id,
    state_version: version,
    projected_state: {
      ...projectStateForPlayer(state, p.id),
      stateVersion: version,
      turnDeadlineAt: deadlineIso,
    },
    updated_at: new Date().toISOString(),
  }));

  await admin.from("match_player_views").upsert(viewRows);
}

async function finalizeMatchAuthoritatively(
  admin: ReturnType<typeof createClient>,
  matchId: string,
  state: FullGameState,
  winnerPlayerId: string | null,
  winningTeamIndex: number | null,
  outcomeOverride?: "win_forfeit",
) {
  const nowIso = new Date().toISOString();
  const hostScore =
    state.teams.length === 2 ? state.teams[0].score : state.players[0].score;
  const guestScore =
    state.teams.length === 2 ? state.teams[1].score : state.players[1].score;

  await admin
    .from("matches")
    .update({
      status: "finished",
      winner_id: winnerPlayerId,
      winning_team: winningTeamIndex,
      host_score: hostScore,
      guest_score: guestScore,
      finished_at: nowIso,
      settled_at: nowIso,
      turn_deadline_at: null,
    })
    .eq("id", matchId);

  await admin.rpc("internal_settle_match_escrow", {
    p_match_id: matchId,
    p_winning_team: winningTeamIndex,
  });

  // Update authoritative ELO (1v1 & 2v2 team averages) and career results
  const { data: parts } = await admin
    .from("match_participants")
    .select("player_id, team_index")
    .eq("match_id", matchId);

  const participantList = parts ?? [];
  const profileIds = participantList.map((p) => p.player_id as string);
  const { data: profiles } = await admin
    .from("profiles")
    .select("id, elo_rating, games_played, games_won, total_chkobbas, highest_score")
    .in("id", profileIds);

  const profMap = new Map<string, any>();
  for (const pr of profiles ?? []) profMap.set(pr.id, pr);

  const team0EloAvg =
    participantList
      .filter((p) => p.team_index === 0)
      .reduce((s, p) => s + (profMap.get(p.player_id)?.elo_rating ?? 1000), 0) /
    Math.max(1, participantList.filter((p) => p.team_index === 0).length);
  const team1EloAvg =
    participantList
      .filter((p) => p.team_index === 1)
      .reduce((s, p) => s + (profMap.get(p.player_id)?.elo_rating ?? 1000), 0) /
    Math.max(1, participantList.filter((p) => p.team_index === 1).length);

  const mode = state.teams.length === 2 ? "2v2" : "1v1";
  const sideScores =
    state.teams.length === 2
      ? scoreSides(state.teams)
      : scoreSides(state.players);
  const durationSec = Math.max(
    1,
    Math.round((Date.now() - Date.parse(state.startTime)) / 1000),
  );

  for (const part of participantList) {
    const pid = part.player_id as string;
    const teamIdx = part.team_index as number;
    const won = winningTeamIndex === teamIdx;
    const mySideScore = teamIdx === 0 ? hostScore : guestScore;
    const oppSideScore = teamIdx === 0 ? guestScore : hostScore;
    const pr = profMap.get(pid);
    const pObj = state.players.find((x) => x.id === pid);

    if (pr && winningTeamIndex !== null) {
      const myElo = pr.elo_rating ?? 1000;
      const oppElo = teamIdx === 0 ? team1EloAvg : team0EloAvg;
      const expected = 1.0 / (1.0 + Math.pow(10, (oppElo - myElo) / 400.0));
      const newElo = Math.max(
        100,
        Math.min(9999, Math.round(myElo + 32 * ((won ? 1 : 0) - expected))),
      );
      await admin
        .from("profiles")
        .update({
          elo_rating: newElo,
          games_played: (pr.games_played ?? 0) + 1,
          games_won: (pr.games_won ?? 0) + (won ? 1 : 0),
          total_chkobbas: (pr.total_chkobbas ?? 0) + (pObj?.chkobbas ?? 0),
          highest_score: Math.max(pr.highest_score ?? 0, mySideScore),
        })
        .eq("id", pid);
    }

    const sideKey = state.teams.length === 2 ? state.teams[teamIdx].id : pid;
    const breakdown = sideScores[sideKey] ?? {
      carta: 0,
      dinari: 0,
      haya: 0,
      bermila: 0,
      chkobba: 0,
    };

    await admin.from("player_match_results").upsert(
      {
        match_id: matchId,
        player_id: pid,
        source: "online_authoritative",
        mode,
        ai_difficulty: null,
        outcome:
          winningTeamIndex === null
            ? "draw"
            : won
              ? "win"
              : outcomeOverride === "win_forfeit"
                ? "abandoned"
                : "loss",
        player_score: mySideScore,
        opponent_score: oppSideScore,
        target_score: state.targetScore,
        rounds_played: state.roundNumber,
        cards_captured: pObj?.capturedCards.length ?? 0,
        chkobbas: pObj?.chkobbas ?? 0,
        has_el_haya: pObj?.capturedCards.some((c) => c.rank === 7 && c.suit === "diamonds") ?? false,
        carta_points: breakdown.carta,
        dinari_points: breakdown.dinari,
        el_haya_points: breakdown.haya,
        bermila_points: breakdown.bermila,
        highest_round_score: mySideScore,
        duration_seconds: durationSec,
        played_at: nowIso,
      },
      { onConflict: "match_id,player_id" },
    );
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return jsonResponse({ ok: true });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    const authHeader = req.headers.get("Authorization") ?? "";
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: userRes, error: authErr } = await userClient.auth.getUser();
    if (authErr || !userRes?.user) {
      return jsonResponse({ error: "Not authenticated" }, 401);
    }
    const uid = userRes.user.id;
    const admin = createClient(supabaseUrl, serviceRoleKey);

    const body = await req.json();
    const action = body.action as string;

    if (action === "create_match") {
      const mode = body.mode === "2v2" ? "2v2" : "1v1";
      const targetScore = [11, 21, 31].includes(body.targetScore)
        ? body.targetScore
        : 21;
      const stakeCoins = [0, 10, 25, 50, 100].includes(body.stakeCoins)
        ? body.stakeCoins
        : 0;
      const isPrivate = Boolean(body.isPrivate);

      const { data: prof } = await admin
        .from("profiles")
        .select("id, display_name, avatar_url")
        .eq("id", uid)
        .single();
      const hostName = prof?.display_name ?? "Joueur";
      const hostAvatar = prof?.avatar_url ?? null;

      let matchCode = randomMatchCode();
      for (let i = 0; i < 6; i++) {
        const { data: ex } = await admin
          .from("matches")
          .select("id")
          .eq("match_code", matchCode)
          .maybeSingle();
        if (!ex) break;
        matchCode = randomMatchCode();
      }

      const { data: created, error: cErr } = await admin
        .from("matches")
        .insert({
          match_code: matchCode,
          host_id: uid,
          host_name: hostName,
          host_avatar: hostAvatar,
          status: "waiting",
          target_score: targetScore,
          mode,
          stake_coins: stakeCoins,
          is_private: isPrivate,
        })
        .select()
        .single();
      if (cErr || !created) {
        return jsonResponse({ error: cErr?.message ?? "CREATE_FAILED" }, 400);
      }

      const { error: resErr } = await admin.rpc("internal_reserve_match_stake", {
        p_match_id: created.id,
        p_player_id: uid,
        p_amount: stakeCoins,
      });
      if (resErr) {
        await admin.from("matches").delete().eq("id", created.id);
        return jsonResponse({ error: resErr.message }, 400);
      }

      await admin.from("match_participants").insert({
        match_id: created.id,
        player_id: uid,
        seat_index: 0,
        team_index: 0,
        display_name: hostName,
        avatar_url: hostAvatar,
      });

      return jsonResponse({ match: created });
    }

    if (action === "join_match" || action === "quick_match") {
      let matchRow: any = null;
      if (action === "quick_match") {
        const mode = body.mode === "2v2" ? "2v2" : "1v1";
        const stakeCoins = [0, 10, 25, 50, 100].includes(body.stakeCoins)
          ? body.stakeCoins
          : 0;
        const { data: waiting } = await admin
          .from("matches")
          .select("*")
          .eq("status", "waiting")
          .eq("is_private", false)
          .eq("mode", mode)
          .eq("stake_coins", stakeCoins)
          .neq("host_id", uid)
          .order("created_at", { ascending: true })
          .limit(5);
        for (const cand of waiting ?? []) {
          const { data: blk } = await admin
            .from("user_blocks")
            .select("blocker_id")
            .or(
              `and(blocker_id.eq.${uid},blocked_id.eq.${cand.host_id}),and(blocker_id.eq.${cand.host_id},blocked_id.eq.${uid})`,
            )
            .maybeSingle();
          if (!blk) {
            matchRow = cand;
            break;
          }
        }
        if (!matchRow) {
          return await (async () => {
            const targetScore = [11, 21, 31].includes(body.targetScore)
              ? body.targetScore
              : 21;
            const { data: prof } = await admin
              .from("profiles")
              .select("display_name, avatar_url")
              .eq("id", uid)
              .single();
            const hostName = prof?.display_name ?? "Joueur";
            const hostAvatar = prof?.avatar_url ?? null;
            const code = randomMatchCode();
            const { data: created, error: cErr } = await admin
              .from("matches")
              .insert({
                match_code: code,
                host_id: uid,
                host_name: hostName,
                host_avatar: hostAvatar,
                status: "waiting",
                target_score: targetScore,
                mode,
                stake_coins: stakeCoins,
                is_private: false,
              })
              .select()
              .single();
            if (cErr) return jsonResponse({ error: cErr.message }, 400);
            const { error: resErr } = await admin.rpc(
              "internal_reserve_match_stake",
              { p_match_id: created.id, p_player_id: uid, p_amount: stakeCoins },
            );
            if (resErr) {
              await admin.from("matches").delete().eq("id", created.id);
              return jsonResponse({ error: resErr.message }, 400);
            }
            await admin.from("match_participants").insert({
              match_id: created.id,
              player_id: uid,
              seat_index: 0,
              team_index: 0,
              display_name: hostName,
              avatar_url: hostAvatar,
            });
            return jsonResponse({ match: created });
          })();
        }
      } else {
        const query = admin.from("matches").select("*");
        if (body.matchId) {
          query.eq("id", body.matchId);
        } else if (body.matchCode) {
          query.eq("match_code", String(body.matchCode).toUpperCase().trim());
        } else {
          return jsonResponse({ error: "Missing matchId or matchCode" }, 400);
        }
        const { data } = await query.maybeSingle();
        matchRow = data;
      }

      if (!matchRow || matchRow.status !== "waiting") {
        return jsonResponse({ error: "MATCH_NOT_FOUND_OR_STARTED" }, 404);
      }

      const { data: existingParts } = await admin
        .from("match_participants")
        .select("*")
        .eq("match_id", matchRow.id)
        .order("seat_index", { ascending: true });

      const parts = existingParts ?? [];
      if (parts.some((p) => p.player_id === uid)) {
        return jsonResponse({ match: matchRow });
      }

      const maxSeats = matchRow.mode === "2v2" ? 4 : 2;
      if (parts.length >= maxSeats) {
        return jsonResponse({ error: "MATCH_FULL" }, 409);
      }

      // Enforce block check against all current participants
      for (const p of parts) {
        const { data: blk } = await admin
          .from("user_blocks")
          .select("blocker_id")
          .or(
            `and(blocker_id.eq.${uid},blocked_id.eq.${p.player_id}),and(blocker_id.eq.${p.player_id},blocked_id.eq.${uid})`,
          )
          .maybeSingle();
        if (blk) {
          return jsonResponse({ error: "BLOCKED_PARTICIPANT" }, 403);
        }
      }

      const { error: stakeErr } = await admin.rpc("internal_reserve_match_stake", {
        p_match_id: matchRow.id,
        p_player_id: uid,
        p_amount: matchRow.stake_coins ?? 0,
      });
      if (stakeErr) {
        return jsonResponse({ error: stakeErr.message }, 400);
      }

      const { data: prof } = await admin
        .from("profiles")
        .select("display_name, avatar_url")
        .eq("id", uid)
        .single();
      const seatIndex = parts.length;
      const teamIndex = matchRow.mode === "2v2" ? seatIndex % 2 : seatIndex;
      const guestName = prof?.display_name ?? "Joueur";
      const guestAvatar = prof?.avatar_url ?? null;

      await admin.from("match_participants").insert({
        match_id: matchRow.id,
        player_id: uid,
        seat_index: seatIndex,
        team_index: teamIndex,
        display_name: guestName,
        avatar_url: guestAvatar,
      });

      const allParts = [
        ...parts,
        {
          match_id: matchRow.id,
          player_id: uid,
          seat_index: seatIndex,
          team_index: teamIndex,
          display_name: guestName,
          avatar_url: guestAvatar,
        },
      ];

      if (allParts.length === maxSeats) {
        // Initialize authoritative server match state & masked player views!
        const nowIso = new Date().toISOString();
        const deadlineIso = new Date(
          Date.now() + TURN_SECONDS * 1000,
        ).toISOString();
        const players: PlayerState[] = allParts.map((pt, i) => ({
          id: pt.player_id,
          name: pt.display_name,
          type: "online",
          hand: [],
          capturedCards: [],
          chkobbas: 0,
          score: 0,
          avatarUrl: pt.avatar_url,
          isCurrentTurn: i === 0,
          aiDifficulty: null,
        }));

        const teams: TeamState[] =
          matchRow.mode === "2v2"
            ? [
                {
                  id: "team_0",
                  name: players[0].name,
                  players: [players[0], players[2]],
                  capturedCards: [],
                  score: 0,
                  chkobbas: 0,
                },
                {
                  id: "team_1",
                  name: players[1].name,
                  players: [players[1], players[3]],
                  capturedCards: [],
                  score: 0,
                  chkobbas: 0,
                },
              ]
            : [];

        const initial = dealInitial({
          gameId: matchRow.id,
          phase: "setup",
          players,
          teams,
          currentPlayerIndex: 0,
          tableCards: [],
          deck: createShuffledDeck(),
          captureHistory: [],
          lastCapturerPlayerId: null,
          targetScore: matchRow.target_score,
          roundNumber: 1,
          isFinalMove: false,
          winnerPlayerId: null,
          winnerTeamId: null,
          startTime: nowIso,
          lastActionTime: nowIso,
        });

        await admin
          .from("matches")
          .update({
            status: "playing",
            guest_id: allParts[1].player_id,
            guest_name: allParts[1].display_name,
            guest_avatar: allParts[1].avatar_url,
            state_version: 1,
            turn_deadline_at: deadlineIso,
          })
          .eq("id", matchRow.id);

        await persistViews(admin, matchRow.id, initial, 1, deadlineIso);
        const { data: updatedMatch } = await admin
          .from("matches")
          .select("*")
          .eq("id", matchRow.id)
          .single();

        return jsonResponse({
          match: updatedMatch,
          projectedState: {
            ...projectStateForPlayer(initial, uid),
            stateVersion: 1,
            turnDeadlineAt: deadlineIso,
          },
        });
      }

      return jsonResponse({ match: matchRow });
    }

    const matchId = body.matchId as string;
    if (!matchId) {
      return jsonResponse({ error: "Missing matchId" }, 400);
    }

    const { data: matchRow } = await admin
      .from("matches")
      .select("*")
      .eq("id", matchId)
      .maybeSingle();
    if (!matchRow) {
      return jsonResponse({ error: "MATCH_NOT_FOUND" }, 404);
    }

    const { data: callerPart } = await admin
      .from("match_participants")
      .select("*")
      .eq("match_id", matchId)
      .eq("player_id", uid)
      .maybeSingle();
    if (!callerPart) {
      return jsonResponse({ error: "NOT_PARTICIPANT" }, 403);
    }

    if (action === "get_state") {
      const { data: view } = await admin
        .from("match_player_views")
        .select("*")
        .eq("match_id", matchId)
        .eq("player_id", uid)
        .maybeSingle();
      return jsonResponse({
        match: matchRow,
        projectedState: view?.projected_state ?? null,
        stateVersion: view?.state_version ?? matchRow.state_version,
      });
    }

    if (action === "cancel_match") {
      if (matchRow.status !== "waiting" || matchRow.host_id !== uid) {
        return jsonResponse({ error: "CANNOT_CANCEL" }, 400);
      }
      await admin
        .from("matches")
        .update({ status: "cancelled", finished_at: new Date().toISOString() })
        .eq("id", matchId);
      await admin.rpc("internal_refund_match_escrow", {
        p_match_id: matchId,
        p_tx_type: "match_cancel_refund",
      });
      return jsonResponse({ ok: true });
    }

    if (action === "play_card") {
      const actionId = String(body.actionId ?? "");
      if (!actionId) return jsonResponse({ error: "MISSING_ACTION_ID" }, 400);

      const { data: existingAct } = await admin
        .from("match_actions")
        .select("id")
        .eq("match_id", matchId)
        .eq("action_id", actionId)
        .maybeSingle();
      if (existingAct) {
        const { data: view } = await admin
          .from("match_player_views")
          .select("projected_state")
          .eq("match_id", matchId)
          .eq("player_id", uid)
          .single();
        return jsonResponse({ idempotent: true, projectedState: view?.projected_state });
      }

      const expectedVersion = Number(body.expectedVersion ?? matchRow.state_version);
      if (expectedVersion !== matchRow.state_version) {
        const { data: view } = await admin
          .from("match_player_views")
          .select("projected_state")
          .eq("match_id", matchId)
          .eq("player_id", uid)
          .single();
        return jsonResponse(
          { error: "STALE_VERSION", projectedState: view?.projected_state },
          409,
        );
      }

      const { data: priv } = await admin
        .from("match_private_state")
        .select("*")
        .eq("match_id", matchId)
        .single();
      const state = priv.full_state as FullGameState;
      const actor = state.players[state.currentPlayerIndex];
      const playedId = String(body.playedCardId ?? "");
      const playedCard = actor.hand.find((c) => c.id === playedId);
      if (!playedCard) {
        return jsonResponse({ error: "CARD_NOT_IN_HAND" }, 400);
      }

      const selectedIds = new Set<string>(
        Array.isArray(body.selectedCardIds) ? body.selectedCardIds : [],
      );
      const selectedCards = state.tableCards.filter((c) => selectedIds.has(c.id));

      let nextState: FullGameState;
      try {
        nextState = applyPlayMove(state, uid, playedCard, selectedCards);
      } catch (moveErr: any) {
        const { data: view } = await admin
          .from("match_player_views")
          .select("projected_state")
          .eq("match_id", matchId)
          .eq("player_id", uid)
          .single();
        return jsonResponse(
          { error: moveErr.message, projectedState: view?.projected_state },
          400,
        );
      }

      const nextVersion = matchRow.state_version + 1;
      const deadlineIso =
        nextState.phase === "playing"
          ? new Date(Date.now() + TURN_SECONDS * 1000).toISOString()
          : null;

      await admin.from("match_actions").insert({
        match_id: matchId,
        player_id: uid,
        action_id: actionId,
        action_type: "play_card",
        payload: { playedCardId: playedId, selectedCardIds: Array.from(selectedIds) },
        applied_version: nextVersion,
      });

      await admin
        .from("matches")
        .update({
          state_version: nextVersion,
          turn_deadline_at: deadlineIso,
          consecutive_timeouts: 0,
        })
        .eq("id", matchId);

      await persistViews(admin, matchId, nextState, nextVersion, deadlineIso);

      if (nextState.phase === "gameEnd") {
        let winTeamIdx: number | null = null;
        if (nextState.teams.length === 2 && nextState.winnerTeamId) {
          winTeamIdx = nextState.teams[0].id === nextState.winnerTeamId ? 0 : 1;
        } else if (nextState.winnerPlayerId) {
          winTeamIdx =
            nextState.players[0].id === nextState.winnerPlayerId ? 0 : 1;
        }
        await finalizeMatchAuthoritatively(
          admin,
          matchId,
          nextState,
          nextState.winnerPlayerId,
          winTeamIdx,
        );
      }

      return jsonResponse({
        projectedState: {
          ...projectStateForPlayer(nextState, uid),
          stateVersion: nextVersion,
          turnDeadlineAt: deadlineIso,
        },
      });
    }

    if (action === "start_next_round") {
      const { data: priv } = await admin
        .from("match_private_state")
        .select("*")
        .eq("match_id", matchId)
        .single();
      const state = priv.full_state as FullGameState;
      if (state.phase !== "roundEnd") {
        return jsonResponse({ error: "NOT_ROUND_END" }, 409);
      }

      const nextRound = dealInitial({
        ...state,
        phase: "dealing",
        roundNumber: state.roundNumber + 1,
        currentPlayerIndex: 0,
        deck: createShuffledDeck(),
        tableCards: [],
        captureHistory: [],
        lastCapturerPlayerId: null,
        isFinalMove: false,
      });
      const nextVersion = matchRow.state_version + 1;
      const deadlineIso = new Date(
        Date.now() + TURN_SECONDS * 1000,
      ).toISOString();

      await admin
        .from("matches")
        .update({ state_version: nextVersion, turn_deadline_at: deadlineIso })
        .eq("id", matchId);
      await persistViews(admin, matchId, nextRound, nextVersion, deadlineIso);
      return jsonResponse({
        projectedState: {
          ...projectStateForPlayer(nextRound, uid),
          stateVersion: nextVersion,
          turnDeadlineAt: deadlineIso,
        },
      });
    }

    if (action === "check_timeout") {
      if (matchRow.status !== "playing" || !matchRow.turn_deadline_at) {
        return jsonResponse({ timedOut: false });
      }
      if (Date.now() < Date.parse(matchRow.turn_deadline_at)) {
        return jsonResponse({ timedOut: false });
      }

      const { data: priv } = await admin
        .from("match_private_state")
        .select("*")
        .eq("match_id", matchId)
        .single();
      const state = priv.full_state as FullGameState;
      if (state.phase !== "playing") return jsonResponse({ timedOut: false });

      const timedOutActor = state.players[state.currentPlayerIndex];
      const nextTimeouts = (matchRow.consecutive_timeouts ?? 0) + 1;

      if (nextTimeouts >= 3) {
        const opp = state.players.find((p) => p.id !== timedOutActor.id)!;
        const winTeamIdx = state.teams.length === 2
          ? (state.teams[0].players.some((m) => m.id === opp.id) ? 0 : 1)
          : (state.players[0].id === opp.id ? 0 : 1);
        const ended: FullGameState = {
          ...state,
          phase: "gameEnd",
          winnerPlayerId: opp.id,
          winnerTeamId: state.teams.length === 2 ? state.teams[winTeamIdx].id : null,
        };
        const nextVersion = matchRow.state_version + 1;
        await admin.from("matches").update({ state_version: nextVersion }).eq("id", matchId);
        await persistViews(admin, matchId, ended, nextVersion, null);
        await finalizeMatchAuthoritatively(admin, matchId, ended, opp.id, winTeamIdx, "win_forfeit");
        return jsonResponse({ timedOut: true, forfeitedBy: timedOutActor.id });
      }

      // Legal server auto-play (respecting mandatory capture!)
      const chosenCard = [...timedOutActor.hand].sort(
        (a, b) => cardValue(a.rank) - cardValue(b.rank),
      )[0];
      const autoCaptured = findBestCapture(chosenCard, state.tableCards);
      const nextState = applyPlayMove(state, timedOutActor.id, chosenCard, autoCaptured);
      const nextVersion = matchRow.state_version + 1;
      const deadlineIso =
        nextState.phase === "playing"
          ? new Date(Date.now() + TURN_SECONDS * 1000).toISOString()
          : null;

      await admin
        .from("matches")
        .update({
          state_version: nextVersion,
          turn_deadline_at: deadlineIso,
          consecutive_timeouts: nextTimeouts,
        })
        .eq("id", matchId);
      await persistViews(admin, matchId, nextState, nextVersion, deadlineIso);

      if (nextState.phase === "gameEnd") {
        const winTeamIdx = nextState.teams.length === 2 && nextState.winnerTeamId
          ? (nextState.teams[0].id === nextState.winnerTeamId ? 0 : 1)
          : (nextState.players[0].id === nextState.winnerPlayerId ? 0 : 1);
        await finalizeMatchAuthoritatively(admin, matchId, nextState, nextState.winnerPlayerId, winTeamIdx);
      }

      return jsonResponse({
        timedOut: true,
        projectedState: {
          ...projectStateForPlayer(nextState, uid),
          stateVersion: nextVersion,
          turnDeadlineAt: deadlineIso,
        },
      });
    }

    if (action === "forfeit_match") {
      if (matchRow.status === "finished" || matchRow.status === "cancelled") {
        return jsonResponse({ ok: true });
      }
      const { data: priv } = await admin
        .from("match_private_state")
        .select("*")
        .eq("match_id", matchId)
        .maybeSingle();
      if (!priv) {
        await admin.from("matches").update({ status: "cancelled" }).eq("id", matchId);
        await admin.rpc("internal_refund_match_escrow", {
          p_match_id: matchId,
          p_tx_type: "match_cancel_refund",
        });
        return jsonResponse({ ok: true });
      }
      const state = priv.full_state as FullGameState;
      const callerTeamIdx = state.teams.length === 2
        ? (state.teams[0].players.some((m) => m.id === uid) ? 0 : 1)
        : (state.players[0].id === uid ? 0 : 1);
      const winTeamIdx = callerTeamIdx === 0 ? 1 : 0;
      const winnerPlayer = state.teams.length === 2
        ? state.teams[winTeamIdx].players[0]
        : state.players.find((p) => p.id !== uid)!;
      const ended: FullGameState = {
        ...state,
        phase: "gameEnd",
        winnerPlayerId: winnerPlayer.id,
        winnerTeamId: state.teams.length === 2 ? state.teams[winTeamIdx].id : null,
      };
      const nextVersion = matchRow.state_version + 1;
      await admin.from("matches").update({ state_version: nextVersion }).eq("id", matchId);
      await persistViews(admin, matchId, ended, nextVersion, null);
      await finalizeMatchAuthoritatively(admin, matchId, ended, winnerPlayer.id, winTeamIdx, "win_forfeit");
      return jsonResponse({ ok: true, winnerPlayerId: winnerPlayer.id });
    }

    if (action === "request_rematch") {
      const accept = body.accept !== false;
      await admin
        .from("match_participants")
        .update({ rematch_accepted: accept })
        .eq("match_id", matchId)
        .eq("player_id", uid);

      if (!accept) {
        await admin
          .from("match_participants")
          .update({ rematch_accepted: false })
          .eq("match_id", matchId);
        return jsonResponse({ status: "declined" });
      }

      const { data: parts } = await admin
        .from("match_participants")
        .select("*")
        .eq("match_id", matchId)
        .order("seat_index", { ascending: true });

      const allParts = parts ?? [];
      if (allParts.length === 0 || !allParts.every((p) => p.rematch_accepted)) {
        return jsonResponse({ status: "pending" });
      }

      // Check if rematch child match already exists (idempotent guard)
      const { data: existingChild } = await admin
        .from("matches")
        .select("*")
        .eq("parent_match_id", matchId)
        .maybeSingle();
      if (existingChild) {
        return jsonResponse({ status: "created", match: existingChild });
      }

      const stake = matchRow.stake_coins ?? 0;
      const newCode = randomMatchCode();
      const { data: childMatch, error: childErr } = await admin
        .from("matches")
        .insert({
          match_code: newCode,
          host_id: allParts[0].player_id,
          host_name: allParts[0].display_name,
          host_avatar: allParts[0].avatar_url,
          guest_id: allParts[1]?.player_id ?? null,
          guest_name: allParts[1]?.display_name ?? null,
          guest_avatar: allParts[1]?.avatar_url ?? null,
          status: "playing",
          target_score: matchRow.target_score,
          mode: matchRow.mode,
          stake_coins: stake,
          is_private: matchRow.is_private,
          parent_match_id: matchId,
          state_version: 1,
        })
        .select()
        .single();
      if (childErr || !childMatch) {
        return jsonResponse({ error: childErr?.message ?? "REMATCH_FAILED" }, 400);
      }

      for (const p of allParts) {
        const { error: resErr } = await admin.rpc("internal_reserve_match_stake", {
          p_match_id: childMatch.id,
          p_player_id: p.player_id,
          p_amount: stake,
        });
        if (resErr) {
          await admin.rpc("internal_refund_match_escrow", {
            p_match_id: childMatch.id,
            p_tx_type: "match_cancel_refund",
          });
          await admin.from("matches").delete().eq("id", childMatch.id);
          return jsonResponse({ error: resErr.message }, 400);
        }
        await admin.from("match_participants").insert({
          match_id: childMatch.id,
          player_id: p.player_id,
          seat_index: p.seat_index,
          team_index: p.team_index,
          display_name: p.display_name,
          avatar_url: p.avatar_url,
        });
      }

      const nowIso = new Date().toISOString();
      const deadlineIso = new Date(
        Date.now() + TURN_SECONDS * 1000,
      ).toISOString();
      const players: PlayerState[] = allParts.map((pt, i) => ({
        id: pt.player_id,
        name: pt.display_name,
        type: "online",
        hand: [],
        capturedCards: [],
        chkobbas: 0,
        score: 0,
        avatarUrl: pt.avatar_url,
        isCurrentTurn: i === 0,
        aiDifficulty: null,
      }));
      const teams: TeamState[] =
        childMatch.mode === "2v2"
          ? [
              {
                id: "team_0",
                name: players[0].name,
                players: [players[0], players[2]],
                capturedCards: [],
                score: 0,
                chkobbas: 0,
              },
              {
                id: "team_1",
                name: players[1].name,
                players: [players[1], players[3]],
                capturedCards: [],
                score: 0,
                chkobbas: 0,
              },
            ]
          : [];

      const initial = dealInitial({
        gameId: childMatch.id,
        phase: "setup",
        players,
        teams,
        currentPlayerIndex: 0,
        tableCards: [],
        deck: createShuffledDeck(),
        captureHistory: [],
        lastCapturerPlayerId: null,
        targetScore: childMatch.target_score,
        roundNumber: 1,
        isFinalMove: false,
        winnerPlayerId: null,
        winnerTeamId: null,
        startTime: nowIso,
        lastActionTime: nowIso,
      });

      await admin
        .from("matches")
        .update({ turn_deadline_at: deadlineIso })
        .eq("id", childMatch.id);
      await persistViews(admin, childMatch.id, initial, 1, deadlineIso);

      return jsonResponse({ status: "created", match: childMatch });
    }

    return jsonResponse({ error: `Unknown action: ${action}` }, 400);
  } catch (err) {
    return jsonResponse({ error: String(err) }, 500);
  }
});
