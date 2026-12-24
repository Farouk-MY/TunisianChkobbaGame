-- Migration 003: Server-Authoritative Multiplayer, Hidden Card Protection & 2v2 Teams

-- 1. Friend codes & presence on profiles + column tamper protection
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS friend_code TEXT,
  ADD COLUMN IF NOT EXISTS last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now();

CREATE OR REPLACE FUNCTION public.generate_friend_code()
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  chars TEXT := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  code TEXT;
  i INT;
BEGIN
  LOOP
    code := 'CHK-';
    FOR i IN 1..5 LOOP
      code := code || substr(chars, 1 + floor(random() * length(chars))::INT, 1);
    END LOOP;
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.profiles WHERE friend_code = code);
  END LOOP;
  RETURN code;
END;
$$;

UPDATE public.profiles
SET friend_code = public.generate_friend_code()
WHERE friend_code IS NULL;

ALTER TABLE public.profiles
  ALTER COLUMN friend_code SET NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'profiles_friend_code_key'
  ) THEN
    ALTER TABLE public.profiles ADD CONSTRAINT profiles_friend_code_key UNIQUE (friend_code);
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.assign_profile_friend_code()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.friend_code IS NULL OR length(trim(NEW.friend_code)) = 0 THEN
    NEW.friend_code := public.generate_friend_code();
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_profiles_assign_friend_code ON public.profiles;
CREATE TRIGGER trg_profiles_assign_friend_code
  BEFORE INSERT ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.assign_profile_friend_code();

-- Block authenticated clients from directly altering ELO, stats, or friend_code
CREATE OR REPLACE FUNCTION public.protect_profile_authoritative_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  jwt_role TEXT := COALESCE(current_setting('request.jwt.claim.role', true), '');
  trusted TEXT := COALESCE(current_setting('app.trusted_rpc', true), 'false');
BEGIN
  IF jwt_role = 'authenticated' AND trusted <> 'true' THEN
    NEW.elo_rating := OLD.elo_rating;
    NEW.games_played := OLD.games_played;
    NEW.games_won := OLD.games_won;
    NEW.total_chkobbas := OLD.total_chkobbas;
    NEW.highest_score := OLD.highest_score;
    NEW.friend_code := OLD.friend_code;
  END IF;
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_columns ON public.profiles;
CREATE TRIGGER trg_protect_profile_columns
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_authoritative_columns();

-- 2. Extend public.matches for 1v1/2v2, stakes, state versioning & timeouts
ALTER TABLE public.matches
  ADD COLUMN IF NOT EXISTS mode TEXT NOT NULL DEFAULT '1v1',
  ADD COLUMN IF NOT EXISTS stake_coins INT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS is_private BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS state_version INT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS turn_deadline_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS winning_team INT,
  ADD COLUMN IF NOT EXISTS settled_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS consecutive_timeouts INT NOT NULL DEFAULT 0;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'matches_mode_check') THEN
    ALTER TABLE public.matches ADD CONSTRAINT matches_mode_check CHECK (mode IN ('1v1', '2v2'));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'matches_stake_check') THEN
    ALTER TABLE public.matches ADD CONSTRAINT matches_stake_check CHECK (stake_coins IN (0, 10, 25, 50, 100));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'matches_target_score_check') THEN
    ALTER TABLE public.matches ADD CONSTRAINT matches_target_score_check CHECK (target_score IN (11, 21, 31));
  END IF;
END $$;

-- 3. Match Participants (supports 1v1 seats 0..1 and 2v2 seats 0..3 alternating teams)
CREATE TABLE IF NOT EXISTS public.match_participants (
  match_id UUID NOT NULL REFERENCES public.matches(id) ON DELETE CASCADE,
  player_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  seat_index INT NOT NULL CHECK (seat_index BETWEEN 0 AND 3),
  team_index INT NOT NULL CHECK (team_index IN (0, 1)),
  display_name TEXT NOT NULL DEFAULT 'Joueur',
  avatar_url TEXT,
  rematch_accepted BOOLEAN NOT NULL DEFAULT false,
  is_connected BOOLEAN NOT NULL DEFAULT true,
  last_heartbeat_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  joined_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (match_id, player_id),
  UNIQUE (match_id, seat_index)
);

CREATE INDEX IF NOT EXISTS idx_match_participants_player
  ON public.match_participants(player_id, match_id);

-- 4. Server-only private state (deck order & all real hands) — ZERO client policies!
CREATE TABLE IF NOT EXISTS public.match_private_state (
  match_id UUID PRIMARY KEY REFERENCES public.matches(id) ON DELETE CASCADE,
  full_state JSONB NOT NULL,
  state_version INT NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 5. Player-scoped masked state projections (Realtime pushes ONLY caller's own row)
CREATE TABLE IF NOT EXISTS public.match_player_views (
  match_id UUID NOT NULL REFERENCES public.matches(id) ON DELETE CASCADE,
  player_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  state_version INT NOT NULL DEFAULT 1,
  projected_state JSONB NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (match_id, player_id)
);

-- 6. Idempotent match action audit log
CREATE TABLE IF NOT EXISTS public.match_actions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id UUID NOT NULL REFERENCES public.matches(id) ON DELETE CASCADE,
  player_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  action_id TEXT NOT NULL,
  action_type TEXT NOT NULL,
  payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  applied_version INT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (match_id, action_id)
);

CREATE INDEX IF NOT EXISTS idx_match_actions_match_created
  ON public.match_actions(match_id, created_at DESC);

-- 7. Strict RLS Policies
ALTER TABLE public.match_participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.match_private_state ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.match_player_views ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.match_actions ENABLE ROW LEVEL SECURITY;

-- Tighten matches policies: drop permissive legacy ones
DROP POLICY IF EXISTS "Matches are viewable by everyone" ON public.matches;
DROP POLICY IF EXISTS "Authenticated users can create matches" ON public.matches;
DROP POLICY IF EXISTS "Match participants can update" ON public.matches;

CREATE POLICY "Participants or public waiting rooms viewable"
  ON public.matches FOR SELECT
  USING (
    (status = 'waiting' AND is_private = false AND auth.uid() IS NOT NULL)
    OR host_id = auth.uid()
    OR guest_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.match_participants mp
      WHERE mp.match_id = matches.id AND mp.player_id = auth.uid()
    )
  );

-- Direct client INSERT/UPDATE/DELETE on public.matches is denied; Edge Functions & RPCs manage lifecycle.

-- match_participants: readable by participants of the same match (or public waiting rooms)
DROP POLICY IF EXISTS "Participants can view match seats" ON public.match_participants;
CREATE POLICY "Participants can view match seats"
  ON public.match_participants FOR SELECT
  USING (
    player_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.matches m
      WHERE m.id = match_participants.match_id
        AND (
          m.host_id = auth.uid()
          OR m.guest_id = auth.uid()
          OR (m.status = 'waiting' AND m.is_private = false)
        )
    )
    OR EXISTS (
      SELECT 1 FROM public.match_participants self_mp
      WHERE self_mp.match_id = match_participants.match_id
        AND self_mp.player_id = auth.uid()
    )
  );

-- match_private_state has RLS enabled and ZERO client policies (service_role only).

-- match_player_views: caller sees ONLY their own masked hand & public state
DROP POLICY IF EXISTS "Players view only their own projected state" ON public.match_player_views;
CREATE POLICY "Players view only their own projected state"
  ON public.match_player_views FOR SELECT
  USING (auth.uid() = player_id);

-- match_actions: participants can read actions for their own matches
DROP POLICY IF EXISTS "Participants view match actions" ON public.match_actions;
CREATE POLICY "Participants view match actions"
  ON public.match_actions FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.match_participants mp
      WHERE mp.match_id = match_actions.match_id AND mp.player_id = auth.uid()
    )
  );

-- 8. Heartbeat RPC
CREATE OR REPLACE FUNCTION public.rpc_heartbeat_match(p_match_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  UPDATE public.match_participants
  SET is_connected = true,
      last_heartbeat_at = now()
  WHERE match_id = p_match_id AND player_id = auth.uid();

  UPDATE public.profiles
  SET last_seen_at = now()
  WHERE id = auth.uid();
END;
$$;

-- Add Realtime support for projected views and match participants
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'match_player_views'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.match_player_views;
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'match_participants'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.match_participants;
  END IF;
END $$;
