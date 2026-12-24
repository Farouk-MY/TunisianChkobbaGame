-- Migration 004: Non-Gambling Virtual Coin Economy (Wallets, Append-Only Ledger & Escrow)

-- 1. Backend-configurable economy parameters
CREATE TABLE IF NOT EXISTS public.economy_config (
  key TEXT PRIMARY KEY,
  int_value INT NOT NULL,
  description TEXT
);

INSERT INTO public.economy_config (key, int_value, description)
VALUES
  ('starter_coins', 100, 'Initial non-transferable virtual coins granted once on wallet creation'),
  ('daily_reward_coins', 20, 'Daily virtual reward amount granted once per UTC calendar day')
ON CONFLICT (key) DO NOTHING;

-- 2. Player virtual wallets
CREATE TABLE IF NOT EXISTS public.wallets (
  user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  total_coins INT NOT NULL DEFAULT 100 CHECK (total_coins >= 0),
  reserved_coins INT NOT NULL DEFAULT 0 CHECK (reserved_coins >= 0 AND reserved_coins <= total_coins),
  last_daily_claim_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 3. Append-only idempotent coin ledger
CREATE TABLE IF NOT EXISTS public.wallet_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  match_id UUID REFERENCES public.matches(id) ON DELETE SET NULL,
  tx_type TEXT NOT NULL CHECK (
    tx_type IN (
      'starter_bonus',
      'daily_reward',
      'stake_reserve',
      'stake_release',
      'match_win_payout',
      'match_draw_refund',
      'match_cancel_refund'
    )
  ),
  amount INT NOT NULL,
  balance_before INT NOT NULL,
  balance_after INT NOT NULL,
  reserved_before INT NOT NULL,
  reserved_after INT NOT NULL,
  idempotency_key TEXT NOT NULL UNIQUE,
  status TEXT NOT NULL DEFAULT 'completed',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_wallet_transactions_user_created
  ON public.wallet_transactions(user_id, created_at DESC);

-- 4. Atomic per-match stake escrow table
CREATE TABLE IF NOT EXISTS public.match_escrows (
  match_id UUID NOT NULL REFERENCES public.matches(id) ON DELETE CASCADE,
  player_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  amount INT NOT NULL CHECK (amount >= 0),
  status TEXT NOT NULL DEFAULT 'reserved' CHECK (status IN ('reserved', 'settled', 'refunded')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (match_id, player_id)
);

-- 5. RLS: Read own only, ZERO direct client mutations
ALTER TABLE public.economy_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.match_escrows ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Economy config readable by authenticated" ON public.economy_config;
CREATE POLICY "Economy config readable by authenticated"
  ON public.economy_config FOR SELECT
  USING (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS "Users read own wallet" ON public.wallets;
CREATE POLICY "Users read own wallet"
  ON public.wallets FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users read own wallet ledger" ON public.wallet_transactions;
CREATE POLICY "Users read own wallet ledger"
  ON public.wallet_transactions FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users read own match escrows" ON public.match_escrows;
CREATE POLICY "Users read own match escrows"
  ON public.match_escrows FOR SELECT
  USING (auth.uid() = player_id);

-- 6. Wallet initialization helper + trigger on profile creation
CREATE OR REPLACE FUNCTION public.internal_ensure_wallet(p_user_id UUID)
RETURNS public.wallets
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_starter INT := 100;
  v_wallet public.wallets%ROWTYPE;
BEGIN
  SELECT int_value INTO v_starter
  FROM public.economy_config
  WHERE key = 'starter_coins';
  v_starter := COALESCE(v_starter, 100);

  INSERT INTO public.wallets (user_id, total_coins, reserved_coins)
  VALUES (p_user_id, v_starter, 0)
  ON CONFLICT (user_id) DO NOTHING;

  INSERT INTO public.wallet_transactions (
    user_id, tx_type, amount,
    balance_before, balance_after,
    reserved_before, reserved_after,
    idempotency_key
  )
  VALUES (
    p_user_id, 'starter_bonus', v_starter,
    0, v_starter, 0, 0,
    'starter:' || p_user_id::TEXT
  )
  ON CONFLICT (idempotency_key) DO NOTHING;

  SELECT * INTO v_wallet FROM public.wallets WHERE user_id = p_user_id;
  RETURN v_wallet;
END;
$$;

CREATE OR REPLACE FUNCTION public.trg_init_wallet_for_profile()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM public.internal_ensure_wallet(NEW.id);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_profile_created_init_wallet ON public.profiles;
CREATE TRIGGER on_profile_created_init_wallet
  AFTER INSERT ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_init_wallet_for_profile();

-- Backfill wallets for any existing profiles safely
SELECT public.internal_ensure_wallet(id) FROM public.profiles;

-- 7. Client-callable Wallet & Daily Reward RPCs (server-timestamp enforced)
CREATE OR REPLACE FUNCTION public.rpc_get_or_init_wallet()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_wallet public.wallets%ROWTYPE;
  v_daily INT := 20;
  v_eligible BOOLEAN;
  v_next_claim TIMESTAMPTZ;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  v_wallet := public.internal_ensure_wallet(v_uid);
  SELECT int_value INTO v_daily FROM public.economy_config WHERE key = 'daily_reward_coins';
  v_daily := COALESCE(v_daily, 20);

  v_eligible := v_wallet.last_daily_claim_at IS NULL
    OR (v_wallet.last_daily_claim_at AT TIME ZONE 'UTC')::DATE < (now() AT TIME ZONE 'UTC')::DATE;

  IF v_eligible THEN
    v_next_claim := now();
  ELSE
    v_next_claim := date_trunc('day', now() AT TIME ZONE 'UTC') + interval '1 day';
  END IF;

  RETURN jsonb_build_object(
    'user_id', v_wallet.user_id,
    'total_coins', v_wallet.total_coins,
    'reserved_coins', v_wallet.reserved_coins,
    'available_coins', (v_wallet.total_coins - v_wallet.reserved_coins),
    'daily_reward_amount', v_daily,
    'can_claim_daily', v_eligible,
    'last_daily_claim_at', v_wallet.last_daily_claim_at,
    'next_daily_claim_at', v_next_claim
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_claim_daily_reward(p_idempotency_key TEXT DEFAULT NULL)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_wallet public.wallets%ROWTYPE;
  v_daily INT := 20;
  v_today DATE := (now() AT TIME ZONE 'UTC')::DATE;
  v_idem TEXT;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  PERFORM public.internal_ensure_wallet(v_uid);

  SELECT * INTO v_wallet
  FROM public.wallets
  WHERE user_id = v_uid
  FOR UPDATE;

  IF v_wallet.last_daily_claim_at IS NOT NULL
     AND (v_wallet.last_daily_claim_at AT TIME ZONE 'UTC')::DATE >= v_today THEN
    RETURN jsonb_build_object(
      'claimed', false,
      'already_claimed', true,
      'wallet', public.rpc_get_or_init_wallet()
    );
  END IF;

  SELECT int_value INTO v_daily FROM public.economy_config WHERE key = 'daily_reward_coins';
  v_daily := COALESCE(v_daily, 20);
  v_idem := COALESCE(p_idempotency_key, 'daily:' || v_uid::TEXT || ':' || v_today::TEXT);

  UPDATE public.wallets
  SET total_coins = total_coins + v_daily,
      last_daily_claim_at = now(),
      updated_at = now()
  WHERE user_id = v_uid;

  INSERT INTO public.wallet_transactions (
    user_id, tx_type, amount,
    balance_before, balance_after,
    reserved_before, reserved_after,
    idempotency_key
  )
  VALUES (
    v_uid, 'daily_reward', v_daily,
    v_wallet.total_coins, v_wallet.total_coins + v_daily,
    v_wallet.reserved_coins, v_wallet.reserved_coins,
    v_idem
  )
  ON CONFLICT (idempotency_key) DO NOTHING;

  RETURN jsonb_build_object(
    'claimed', true,
    'reward_amount', v_daily,
    'wallet', public.rpc_get_or_init_wallet()
  );
END;
$$;

-- 8. Server-only Atomic Escrow Functions (executed by service_role / chkobba-engine)
CREATE OR REPLACE FUNCTION public.internal_reserve_match_stake(
  p_match_id UUID,
  p_player_id UUID,
  p_amount INT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_wallet public.wallets%ROWTYPE;
  v_existing public.match_escrows%ROWTYPE;
BEGIN
  IF p_amount <= 0 THEN
    INSERT INTO public.match_escrows (match_id, player_id, amount, status)
    VALUES (p_match_id, p_player_id, 0, 'reserved')
    ON CONFLICT (match_id, player_id) DO NOTHING;
    RETURN;
  END IF;

  PERFORM public.internal_ensure_wallet(p_player_id);

  SELECT * INTO v_existing
  FROM public.match_escrows
  WHERE match_id = p_match_id AND player_id = p_player_id
  FOR UPDATE;

  IF FOUND THEN
    RETURN; -- Idempotent
  END IF;

  SELECT * INTO v_wallet
  FROM public.wallets
  WHERE user_id = p_player_id
  FOR UPDATE;

  IF (v_wallet.total_coins - v_wallet.reserved_coins) < p_amount THEN
    RAISE EXCEPTION 'Insufficient available coins';
  END IF;

  UPDATE public.wallets
  SET reserved_coins = reserved_coins + p_amount,
      updated_at = now()
  WHERE user_id = p_player_id;

  INSERT INTO public.match_escrows (match_id, player_id, amount, status)
  VALUES (p_match_id, p_player_id, p_amount, 'reserved');

  INSERT INTO public.wallet_transactions (
    user_id, match_id, tx_type, amount,
    balance_before, balance_after,
    reserved_before, reserved_after,
    idempotency_key
  )
  VALUES (
    p_player_id, p_match_id, 'stake_reserve', -p_amount,
    v_wallet.total_coins, v_wallet.total_coins,
    v_wallet.reserved_coins, v_wallet.reserved_coins + p_amount,
    'reserve:' || p_match_id::TEXT || ':' || p_player_id::TEXT
  )
  ON CONFLICT (idempotency_key) DO NOTHING;
END;
$$;

CREATE OR REPLACE FUNCTION public.internal_refund_match_escrow(
  p_match_id UUID,
  p_tx_type TEXT DEFAULT 'match_cancel_refund'
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_escrow public.match_escrows%ROWTYPE;
  v_wallet public.wallets%ROWTYPE;
BEGIN
  FOR v_escrow IN
    SELECT * FROM public.match_escrows
    WHERE match_id = p_match_id AND status = 'reserved'
    FOR UPDATE
  LOOP
    IF v_escrow.amount > 0 THEN
      SELECT * INTO v_wallet FROM public.wallets WHERE user_id = v_escrow.player_id FOR UPDATE;
      UPDATE public.wallets
      SET reserved_coins = GREATEST(0, reserved_coins - v_escrow.amount),
          updated_at = now()
      WHERE user_id = v_escrow.player_id;

      INSERT INTO public.wallet_transactions (
        user_id, match_id, tx_type, amount,
        balance_before, balance_after,
        reserved_before, reserved_after,
        idempotency_key
      )
      VALUES (
        v_escrow.player_id, p_match_id, p_tx_type, v_escrow.amount,
        v_wallet.total_coins, v_wallet.total_coins,
        v_wallet.reserved_coins, GREATEST(0, v_wallet.reserved_coins - v_escrow.amount),
        'refund:' || p_match_id::TEXT || ':' || v_escrow.player_id::TEXT
      )
      ON CONFLICT (idempotency_key) DO NOTHING;
    END IF;

    UPDATE public.match_escrows
    SET status = 'refunded', updated_at = now()
    WHERE match_id = p_match_id AND player_id = v_escrow.player_id;
  END LOOP;
END;
$$;

CREATE OR REPLACE FUNCTION public.internal_settle_match_escrow(
  p_match_id UUID,
  p_winning_team INT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_total_pot INT := 0;
  v_winner_count INT := 0;
  v_payout INT := 0;
  v_escrow public.match_escrows%ROWTYPE;
  v_wallet public.wallets%ROWTYPE;
  v_is_winner BOOLEAN;
BEGIN
  IF p_winning_team IS NULL THEN
    PERFORM public.internal_refund_match_escrow(p_match_id, 'match_draw_refund');
    RETURN;
  END IF;

  SELECT COALESCE(SUM(amount), 0) INTO v_total_pot
  FROM public.match_escrows
  WHERE match_id = p_match_id AND status = 'reserved';

  IF v_total_pot <= 0 THEN
    UPDATE public.match_escrows
    SET status = 'settled', updated_at = now()
    WHERE match_id = p_match_id AND status = 'reserved';
    RETURN;
  END IF;

  SELECT COUNT(*) INTO v_winner_count
  FROM public.match_participants mp
  JOIN public.match_escrows me ON me.match_id = mp.match_id AND me.player_id = mp.player_id
  WHERE mp.match_id = p_match_id AND mp.team_index = p_winning_team AND me.status = 'reserved';

  IF v_winner_count <= 0 THEN
    PERFORM public.internal_refund_match_escrow(p_match_id, 'match_cancel_refund');
    RETURN;
  END IF;

  v_payout := v_total_pot / v_winner_count;

  FOR v_escrow IN
    SELECT me.* FROM public.match_escrows me
    WHERE me.match_id = p_match_id AND me.status = 'reserved'
    FOR UPDATE
  LOOP
    SELECT * INTO v_wallet FROM public.wallets WHERE user_id = v_escrow.player_id FOR UPDATE;
    SELECT EXISTS (
      SELECT 1 FROM public.match_participants mp
      WHERE mp.match_id = p_match_id
        AND mp.player_id = v_escrow.player_id
        AND mp.team_index = p_winning_team
    ) INTO v_is_winner;

    IF v_is_winner THEN
      UPDATE public.wallets
      SET total_coins = total_coins - v_escrow.amount + v_payout,
          reserved_coins = GREATEST(0, reserved_coins - v_escrow.amount),
          updated_at = now()
      WHERE user_id = v_escrow.player_id;

      INSERT INTO public.wallet_transactions (
        user_id, match_id, tx_type, amount,
        balance_before, balance_after,
        reserved_before, reserved_after,
        idempotency_key
      )
      VALUES (
        v_escrow.player_id, p_match_id, 'match_win_payout', (v_payout - v_escrow.amount),
        v_wallet.total_coins, v_wallet.total_coins - v_escrow.amount + v_payout,
        v_wallet.reserved_coins, GREATEST(0, v_wallet.reserved_coins - v_escrow.amount),
        'settle:' || p_match_id::TEXT || ':' || v_escrow.player_id::TEXT
      )
      ON CONFLICT (idempotency_key) DO NOTHING;
    ELSE
      UPDATE public.wallets
      SET total_coins = GREATEST(0, total_coins - v_escrow.amount),
          reserved_coins = GREATEST(0, reserved_coins - v_escrow.amount),
          updated_at = now()
      WHERE user_id = v_escrow.player_id;

      INSERT INTO public.wallet_transactions (
        user_id, match_id, tx_type, amount,
        balance_before, balance_after,
        reserved_before, reserved_after,
        idempotency_key
      )
      VALUES (
        v_escrow.player_id, p_match_id, 'stake_release', -v_escrow.amount,
        v_wallet.total_coins, GREATEST(0, v_wallet.total_coins - v_escrow.amount),
        v_wallet.reserved_coins, GREATEST(0, v_wallet.reserved_coins - v_escrow.amount),
        'settle:' || p_match_id::TEXT || ':' || v_escrow.player_id::TEXT
      )
      ON CONFLICT (idempotency_key) DO NOTHING;
    END IF;

    UPDATE public.match_escrows
    SET status = 'settled', updated_at = now()
    WHERE match_id = p_match_id AND player_id = v_escrow.player_id;
  END LOOP;
END;
$$;

REVOKE ALL ON FUNCTION public.internal_reserve_match_stake(UUID, UUID, INT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.internal_refund_match_escrow(UUID, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.internal_settle_match_escrow(UUID, INT) FROM PUBLIC, anon, authenticated;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'wallets'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.wallets;
  END IF;
END $$;
