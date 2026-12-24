-- Migration 006: Authoritative & Offline-Synced Player Statistics with Idempotency

CREATE TABLE IF NOT EXISTS public.player_match_results (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id TEXT NOT NULL,
  player_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  source TEXT NOT NULL CHECK (source IN ('online_authoritative', 'offline_synced', 'offline_migrated')),
  mode TEXT NOT NULL DEFAULT '1v1' CHECK (mode IN ('1v1', '2v2')),
  ai_difficulty TEXT,
  outcome TEXT NOT NULL CHECK (outcome IN ('win', 'loss', 'draw', 'abandoned')),
  player_score INT NOT NULL DEFAULT 0,
  opponent_score INT NOT NULL DEFAULT 0,
  target_score INT NOT NULL DEFAULT 21,
  rounds_played INT NOT NULL DEFAULT 0,
  cards_captured INT NOT NULL DEFAULT 0,
  chkobbas INT NOT NULL DEFAULT 0,
  has_el_haya BOOLEAN NOT NULL DEFAULT false,
  carta_points INT NOT NULL DEFAULT 0,
  dinari_points INT NOT NULL DEFAULT 0,
  el_haya_points INT NOT NULL DEFAULT 0,
  bermila_points INT NOT NULL DEFAULT 0,
  highest_round_score INT NOT NULL DEFAULT 0,
  duration_seconds INT NOT NULL DEFAULT 0,
  played_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (match_id, player_id)
);

CREATE INDEX IF NOT EXISTS idx_player_match_results_player_played
  ON public.player_match_results(player_id, played_at DESC);

CREATE TABLE IF NOT EXISTS public.player_statistics (
  player_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  matches_played INT NOT NULL DEFAULT 0,
  wins INT NOT NULL DEFAULT 0,
  losses INT NOT NULL DEFAULT 0,
  draws INT NOT NULL DEFAULT 0,
  abandoned INT NOT NULL DEFAULT 0,
  total_rounds INT NOT NULL DEFAULT 0,
  total_cards_captured INT NOT NULL DEFAULT 0,
  total_chkobbas INT NOT NULL DEFAULT 0,
  el_haya_count INT NOT NULL DEFAULT 0,
  carta_points INT NOT NULL DEFAULT 0,
  dinari_points INT NOT NULL DEFAULT 0,
  bermila_points INT NOT NULL DEFAULT 0,
  highest_match_score INT NOT NULL DEFAULT 0,
  highest_round_score INT NOT NULL DEFAULT 0,
  current_win_streak INT NOT NULL DEFAULT 0,
  best_win_streak INT NOT NULL DEFAULT 0,
  total_play_time_seconds INT NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Trigger updating career aggregate summary deterministically on each unique match result
CREATE OR REPLACE FUNCTION public.recompute_player_statistics(p_player_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rec RECORD;
  v_played INT := 0;
  v_wins INT := 0;
  v_losses INT := 0;
  v_draws INT := 0;
  v_abandoned INT := 0;
  v_rounds INT := 0;
  v_cards INT := 0;
  v_chk INT := 0;
  v_haya INT := 0;
  v_carta INT := 0;
  v_dinari INT := 0;
  v_bermila INT := 0;
  v_max_match INT := 0;
  v_max_round INT := 0;
  v_cur_streak INT := 0;
  v_best_streak INT := 0;
  v_duration INT := 0;
BEGIN
  FOR v_rec IN
    SELECT * FROM public.player_match_results
    WHERE player_id = p_player_id
    ORDER BY played_at ASC, id ASC
  LOOP
    v_played := v_played + 1;
    IF v_rec.outcome = 'win' THEN
      v_wins := v_wins + 1;
      v_cur_streak := v_cur_streak + 1;
      IF v_cur_streak > v_best_streak THEN
        v_best_streak := v_cur_streak;
      END IF;
    ELSE
      v_cur_streak := 0;
      IF v_rec.outcome = 'loss' THEN v_losses := v_losses + 1; END IF;
      IF v_rec.outcome = 'draw' THEN v_draws := v_draws + 1; END IF;
      IF v_rec.outcome = 'abandoned' THEN v_abandoned := v_abandoned + 1; END IF;
    END IF;
    v_rounds := v_rounds + v_rec.rounds_played;
    v_cards := v_cards + v_rec.cards_captured;
    v_chk := v_chk + v_rec.chkobbas;
    IF v_rec.has_el_haya OR v_rec.el_haya_points > 0 THEN v_haya := v_haya + 1; END IF;
    v_carta := v_carta + v_rec.carta_points;
    v_dinari := v_dinari + v_rec.dinari_points;
    v_bermila := v_bermila + v_rec.bermila_points;
    IF v_rec.player_score > v_max_match THEN v_max_match := v_rec.player_score; END IF;
    IF v_rec.highest_round_score > v_max_round THEN v_max_round := v_rec.highest_round_score; END IF;
    v_duration := v_duration + v_rec.duration_seconds;
  END LOOP;

  INSERT INTO public.player_statistics (
    player_id, matches_played, wins, losses, draws, abandoned,
    total_rounds, total_cards_captured, total_chkobbas, el_haya_count,
    carta_points, dinari_points, bermila_points,
    highest_match_score, highest_round_score,
    current_win_streak, best_win_streak, total_play_time_seconds, updated_at
  )
  VALUES (
    p_player_id, v_played, v_wins, v_losses, v_draws, v_abandoned,
    v_rounds, v_cards, v_chk, v_haya,
    v_carta, v_dinari, v_bermila,
    v_max_match, v_max_round,
    v_cur_streak, v_best_streak, v_duration, now()
  )
  ON CONFLICT (player_id) DO UPDATE SET
    matches_played = EXCLUDED.matches_played,
    wins = EXCLUDED.wins,
    losses = EXCLUDED.losses,
    draws = EXCLUDED.draws,
    abandoned = EXCLUDED.abandoned,
    total_rounds = EXCLUDED.total_rounds,
    total_cards_captured = EXCLUDED.total_cards_captured,
    total_chkobbas = EXCLUDED.total_chkobbas,
    el_haya_count = EXCLUDED.el_haya_count,
    carta_points = EXCLUDED.carta_points,
    dinari_points = EXCLUDED.dinari_points,
    bermila_points = EXCLUDED.bermila_points,
    highest_match_score = EXCLUDED.highest_match_score,
    highest_round_score = EXCLUDED.highest_round_score,
    current_win_streak = EXCLUDED.current_win_streak,
    best_win_streak = EXCLUDED.best_win_streak,
    total_play_time_seconds = EXCLUDED.total_play_time_seconds,
    updated_at = now();
END;
$$;

CREATE OR REPLACE FUNCTION public.trg_sync_player_statistics()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM public.recompute_player_statistics(NEW.player_id);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_player_match_result_saved ON public.player_match_results;
CREATE TRIGGER on_player_match_result_saved
  AFTER INSERT ON public.player_match_results
  FOR EACH ROW EXECUTE FUNCTION public.trg_sync_player_statistics();

-- Offline history sync RPC: strictly restricted to offline sources; never modifies ELO or wallet.
CREATE OR REPLACE FUNCTION public.rpc_sync_offline_match_result(
  p_match_id TEXT,
  p_source TEXT,
  p_mode TEXT,
  p_ai_difficulty TEXT,
  p_outcome TEXT,
  p_player_score INT,
  p_opponent_score INT,
  p_rounds_played INT,
  p_cards_captured INT,
  p_chkobbas INT,
  p_has_el_haya BOOLEAN,
  p_carta_points INT,
  p_dinari_points INT,
  p_el_haya_points INT,
  p_bermila_points INT,
  p_highest_round_score INT,
  p_duration_seconds INT,
  p_played_at TIMESTAMPTZ
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_src TEXT;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  v_src := CASE WHEN p_source = 'offline_migrated' THEN 'offline_migrated' ELSE 'offline_synced' END;

  INSERT INTO public.player_match_results (
    match_id, player_id, source, mode, ai_difficulty, outcome,
    player_score, opponent_score, rounds_played, cards_captured,
    chkobbas, has_el_haya, carta_points, dinari_points, el_haya_points,
    bermila_points, highest_round_score, duration_seconds, played_at
  )
  VALUES (
    p_match_id, v_uid, v_src,
    CASE WHEN p_mode = '2v2' THEN '2v2' ELSE '1v1' END,
    p_ai_difficulty,
    CASE WHEN p_outcome IN ('win','loss','draw','abandoned') THEN p_outcome ELSE 'loss' END,
    GREATEST(0, COALESCE(p_player_score, 0)),
    GREATEST(0, COALESCE(p_opponent_score, 0)),
    GREATEST(0, COALESCE(p_rounds_played, 0)),
    GREATEST(0, COALESCE(p_cards_captured, 0)),
    GREATEST(0, COALESCE(p_chkobbas, 0)),
    COALESCE(p_has_el_haya, false),
    GREATEST(0, COALESCE(p_carta_points, 0)),
    GREATEST(0, COALESCE(p_dinari_points, 0)),
    GREATEST(0, COALESCE(p_el_haya_points, 0)),
    GREATEST(0, COALESCE(p_bermila_points, 0)),
    GREATEST(0, COALESCE(p_highest_round_score, 0)),
    GREATEST(0, COALESCE(p_duration_seconds, 0)),
    COALESCE(p_played_at, now())
  )
  ON CONFLICT (match_id, player_id) DO NOTHING;
END;
$$;

ALTER TABLE public.player_match_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_statistics ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users view own match results" ON public.player_match_results;
CREATE POLICY "Users view own match results"
  ON public.player_match_results FOR SELECT
  USING (auth.uid() = player_id);

DROP POLICY IF EXISTS "Users view player career statistics" ON public.player_statistics;
CREATE POLICY "Users view player career statistics"
  ON public.player_statistics FOR SELECT
  USING (auth.uid() IS NOT NULL);
