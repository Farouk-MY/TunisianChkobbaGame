-- Migration 005: Friends, Blocks, Match Invitations, Notifications & Ephemeral Match Chat

-- 1. Friendships (unique unordered pair index prevents crossed duplicates)
CREATE TABLE IF NOT EXISTS public.friendships (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  requester_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  addressee_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (requester_id <> addressee_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_friendships_pair
  ON public.friendships (LEAST(requester_id, addressee_id), GREATEST(requester_id, addressee_id));

-- 2. User blocks
CREATE TABLE IF NOT EXISTS public.user_blocks (
  blocker_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  blocked_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (blocker_id, blocked_id),
  CHECK (blocker_id <> blocked_id)
);

-- 3. Direct match invitations with expiration & duplicate prevention
CREATE TABLE IF NOT EXISTS public.match_invitations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  receiver_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  match_id UUID NOT NULL REFERENCES public.matches(id) ON DELETE CASCADE,
  mode TEXT NOT NULL DEFAULT '1v1' CHECK (mode IN ('1v1', '2v2')),
  target_score INT NOT NULL DEFAULT 21 CHECK (target_score IN (11, 21, 31)),
  stake_coins INT NOT NULL DEFAULT 0 CHECK (stake_coins IN (0, 10, 25, 50, 100)),
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined', 'expired', 'cancelled')),
  expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '3 minutes'),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (sender_id <> receiver_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_active_match_invite
  ON public.match_invitations (sender_id, receiver_id, match_id)
  WHERE status = 'pending';

-- 4. In-app notifications & push token registry
CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  type TEXT NOT NULL CHECK (type IN ('friend_request', 'friend_accepted', 'match_invite', 'match_started', 'daily_reward', 'system')),
  title_key TEXT NOT NULL,
  body_key TEXT NOT NULL,
  payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  is_read BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_created
  ON public.notifications(user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.user_push_tokens (
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  token TEXT NOT NULL,
  platform TEXT NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, token)
);

-- 5. Ephemeral participant-only match chat
CREATE TABLE IF NOT EXISTS public.match_chat_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id UUID NOT NULL REFERENCES public.matches(id) ON DELETE CASCADE,
  sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  sender_name TEXT NOT NULL,
  content TEXT NOT NULL CHECK (char_length(trim(content)) BETWEEN 1 AND 240),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_match_chat_match_created
  ON public.match_chat_messages(match_id, created_at ASC);

-- Automatic ephemeral cleanup whenever match ends or cancels
CREATE OR REPLACE FUNCTION public.purge_ephemeral_match_chat()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.status IN ('finished', 'cancelled') THEN
    DELETE FROM public.match_chat_messages WHERE match_id = NEW.id;
    UPDATE public.match_invitations
    SET status = 'cancelled'
    WHERE match_id = NEW.id AND status = 'pending';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_purge_ephemeral_match_chat ON public.matches;
CREATE TRIGGER trg_purge_ephemeral_match_chat
  AFTER UPDATE OF status ON public.matches
  FOR EACH ROW EXECUTE FUNCTION public.purge_ephemeral_match_chat();

-- 6. Strict RLS Policies
ALTER TABLE public.friendships ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_blocks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.match_invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_push_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.match_chat_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users see own friendships" ON public.friendships;
CREATE POLICY "Users see own friendships"
  ON public.friendships FOR SELECT
  USING (auth.uid() = requester_id OR auth.uid() = addressee_id);

DROP POLICY IF EXISTS "Users manage own blocks" ON public.user_blocks;
CREATE POLICY "Users manage own blocks"
  ON public.user_blocks FOR SELECT
  USING (auth.uid() = blocker_id);

DROP POLICY IF EXISTS "Users see own invitations" ON public.match_invitations;
CREATE POLICY "Users see own invitations"
  ON public.match_invitations FOR SELECT
  USING (auth.uid() = sender_id OR auth.uid() = receiver_id);

DROP POLICY IF EXISTS "Users manage own notifications" ON public.notifications;
CREATE POLICY "Users manage own notifications"
  ON public.notifications FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users mark own notifications read" ON public.notifications;
CREATE POLICY "Users mark own notifications read"
  ON public.notifications FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users manage own push tokens" ON public.user_push_tokens;
CREATE POLICY "Users manage own push tokens"
  ON public.user_push_tokens FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Active match participants view unblocked chat" ON public.match_chat_messages;
CREATE POLICY "Active match participants view unblocked chat"
  ON public.match_chat_messages FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.matches m
      WHERE m.id = match_chat_messages.match_id
        AND m.status = 'playing'
    )
    AND EXISTS (
      SELECT 1 FROM public.match_participants mp
      WHERE mp.match_id = match_chat_messages.match_id
        AND mp.player_id = auth.uid()
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.user_blocks ub
      WHERE ub.blocker_id = auth.uid()
        AND ub.blocked_id = match_chat_messages.sender_id
    )
  );

-- 7. Social & Ephemeral Chat RPCs
CREATE OR REPLACE FUNCTION public.rpc_search_players(p_query TEXT)
RETURNS TABLE (
  id UUID,
  display_name TEXT,
  avatar_url TEXT,
  friend_code TEXT,
  elo_rating INT,
  games_played INT,
  games_won INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_q TEXT := trim(COALESCE(p_query, ''));
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF length(v_q) < 2 THEN RETURN; END IF;

  RETURN QUERY
  SELECT p.id, p.display_name, p.avatar_url, p.friend_code, p.elo_rating, p.games_played, p.games_won
  FROM public.profiles p
  WHERE p.id <> v_uid
    AND (
      upper(p.friend_code) = upper(v_q)
      OR upper(p.friend_code) = upper('CHK-' || replace(v_q, 'CHK-', ''))
      OR p.display_name ILIKE '%' || v_q || '%'
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.user_blocks ub
      WHERE (ub.blocker_id = p.id AND ub.blocked_id = v_uid)
         OR (ub.blocker_id = v_uid AND ub.blocked_id = p.id)
    )
  ORDER BY (upper(p.friend_code) = upper(v_q)) DESC, p.elo_rating DESC
  LIMIT 20;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_send_friend_request(p_target_id UUID)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_existing public.friendships%ROWTYPE;
  v_id UUID;
  v_sender_name TEXT;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF p_target_id = v_uid THEN RAISE EXCEPTION 'Cannot add yourself'; END IF;

  IF EXISTS (
    SELECT 1 FROM public.user_blocks
    WHERE (blocker_id = p_target_id AND blocked_id = v_uid)
       OR (blocker_id = v_uid AND blocked_id = p_target_id)
  ) THEN
    RAISE EXCEPTION 'User blocked';
  END IF;

  SELECT * INTO v_existing
  FROM public.friendships
  WHERE LEAST(requester_id, addressee_id) = LEAST(v_uid, p_target_id)
    AND GREATEST(requester_id, addressee_id) = GREATEST(v_uid, p_target_id);

  IF FOUND THEN
    IF v_existing.status = 'accepted' THEN
      RETURN v_existing.id;
    ELSIF v_existing.status = 'pending' THEN
      RETURN v_existing.id;
    ELSE
      UPDATE public.friendships
      SET requester_id = v_uid,
          addressee_id = p_target_id,
          status = 'pending',
          updated_at = now()
      WHERE id = v_existing.id
      RETURNING id INTO v_id;
    END IF;
  ELSE
    INSERT INTO public.friendships (requester_id, addressee_id, status)
    VALUES (v_uid, p_target_id, 'pending')
    RETURNING id INTO v_id;
  END IF;

  SELECT display_name INTO v_sender_name FROM public.profiles WHERE id = v_uid;
  INSERT INTO public.notifications (user_id, type, title_key, body_key, payload)
  VALUES (
    p_target_id,
    'friend_request',
    'notifFriendRequestTitle',
    'notifFriendRequestBody',
    jsonb_build_object('friendship_id', v_id, 'sender_id', v_uid, 'sender_name', COALESCE(v_sender_name, 'Joueur'))
  );
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_respond_friend_request(p_friendship_id UUID, p_accept BOOLEAN)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_row public.friendships%ROWTYPE;
  v_name TEXT;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;

  SELECT * INTO v_row FROM public.friendships WHERE id = p_friendship_id FOR UPDATE;
  IF NOT FOUND OR v_row.addressee_id <> v_uid THEN
    RAISE EXCEPTION 'Friend request not found';
  END IF;

  UPDATE public.friendships
  SET status = CASE WHEN p_accept THEN 'accepted' ELSE 'rejected' END,
      updated_at = now()
  WHERE id = p_friendship_id;

  IF p_accept THEN
    SELECT display_name INTO v_name FROM public.profiles WHERE id = v_uid;
    INSERT INTO public.notifications (user_id, type, title_key, body_key, payload)
    VALUES (
      v_row.requester_id,
      'friend_accepted',
      'notifFriendAcceptedTitle',
      'notifFriendAcceptedBody',
      jsonb_build_object('friendship_id', v_row.id, 'friend_id', v_uid, 'friend_name', COALESCE(v_name, 'Joueur'))
    );
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_cancel_friend_request(p_friendship_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  DELETE FROM public.friendships
  WHERE id = p_friendship_id AND requester_id = auth.uid() AND status = 'pending';
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_remove_friend(p_friend_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  DELETE FROM public.friendships
  WHERE status = 'accepted'
    AND ((requester_id = auth.uid() AND addressee_id = p_friend_id)
      OR (addressee_id = auth.uid() AND requester_id = p_friend_id));
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_block_user(p_target_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF p_target_id = v_uid THEN RAISE EXCEPTION 'Cannot block yourself'; END IF;

  INSERT INTO public.user_blocks (blocker_id, blocked_id)
  VALUES (v_uid, p_target_id)
  ON CONFLICT DO NOTHING;

  DELETE FROM public.friendships
  WHERE (requester_id = v_uid AND addressee_id = p_target_id)
     OR (addressee_id = v_uid AND requester_id = p_target_id);

  UPDATE public.match_invitations
  SET status = 'cancelled'
  WHERE status = 'pending'
    AND ((sender_id = v_uid AND receiver_id = p_target_id)
      OR (sender_id = p_target_id AND receiver_id = v_uid));
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_unblock_user(p_target_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  DELETE FROM public.user_blocks WHERE blocker_id = auth.uid() AND blocked_id = p_target_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_send_match_invitation(p_receiver_id UUID, p_match_id UUID)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_match public.matches%ROWTYPE;
  v_inv_id UUID;
  v_sender_name TEXT;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF p_receiver_id = v_uid THEN RAISE EXCEPTION 'Cannot invite yourself'; END IF;

  IF EXISTS (
    SELECT 1 FROM public.user_blocks
    WHERE (blocker_id = p_receiver_id AND blocked_id = v_uid)
       OR (blocker_id = v_uid AND blocked_id = p_receiver_id)
  ) THEN
    RAISE EXCEPTION 'Cannot invite blocked player';
  END IF;

  SELECT * INTO v_match FROM public.matches WHERE id = p_match_id;
  IF NOT FOUND OR v_match.status <> 'waiting' OR v_match.host_id <> v_uid THEN
    RAISE EXCEPTION 'Waiting match not available';
  END IF;

  INSERT INTO public.match_invitations (
    sender_id, receiver_id, match_id, mode, target_score, stake_coins
  )
  VALUES (
    v_uid, p_receiver_id, p_match_id, v_match.mode, v_match.target_score, v_match.stake_coins
  )
  ON CONFLICT (sender_id, receiver_id, match_id) WHERE status = 'pending'
  DO UPDATE SET expires_at = now() + interval '3 minutes'
  RETURNING id INTO v_inv_id;

  SELECT display_name INTO v_sender_name FROM public.profiles WHERE id = v_uid;
  INSERT INTO public.notifications (user_id, type, title_key, body_key, payload)
  VALUES (
    p_receiver_id,
    'match_invite',
    'notifMatchInviteTitle',
    'notifMatchInviteBody',
    jsonb_build_object(
      'invitation_id', v_inv_id,
      'match_id', p_match_id,
      'match_code', v_match.match_code,
      'mode', v_match.mode,
      'target_score', v_match.target_score,
      'stake_coins', v_match.stake_coins,
      'sender_id', v_uid,
      'sender_name', COALESCE(v_sender_name, 'Joueur')
    )
  );

  RETURN v_inv_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_respond_match_invitation(p_invitation_id UUID, p_accept BOOLEAN)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_inv public.match_invitations%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;

  SELECT * INTO v_inv FROM public.match_invitations WHERE id = p_invitation_id FOR UPDATE;
  IF NOT FOUND OR v_inv.receiver_id <> v_uid THEN
    RAISE EXCEPTION 'Invitation not found';
  END IF;

  IF v_inv.status <> 'pending' THEN
    RETURN jsonb_build_object('status', v_inv.status, 'match_id', v_inv.match_id);
  END IF;

  IF now() > v_inv.expires_at THEN
    UPDATE public.match_invitations SET status = 'expired' WHERE id = v_inv.id;
    RETURN jsonb_build_object('status', 'expired', 'match_id', v_inv.match_id);
  END IF;

  UPDATE public.match_invitations
  SET status = CASE WHEN p_accept THEN 'accepted' ELSE 'declined' END
  WHERE id = v_inv.id;

  RETURN jsonb_build_object(
    'status', CASE WHEN p_accept THEN 'accepted' ELSE 'declined' END,
    'match_id', v_inv.match_id
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_send_match_chat(p_match_id UUID, p_content TEXT)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_clean TEXT;
  v_name TEXT;
  v_recent INT;
  v_msg_id UUID;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.matches m
    JOIN public.match_participants mp ON mp.match_id = m.id
    WHERE m.id = p_match_id AND mp.player_id = v_uid AND m.status = 'playing'
  ) THEN
    RAISE EXCEPTION 'Chat available only during active matches for participants';
  END IF;

  v_clean := trim(regexp_replace(COALESCE(p_content, ''), E'[\\x00-\\x1F\\x7F]', '', 'g'));
  IF char_length(v_clean) < 1 OR char_length(v_clean) > 240 THEN
    RAISE EXCEPTION 'Message must be 1 to 240 characters';
  END IF;

  SELECT COUNT(*) INTO v_recent
  FROM public.match_chat_messages
  WHERE match_id = p_match_id
    AND sender_id = v_uid
    AND created_at > now() - interval '10 seconds';

  IF v_recent >= 5 THEN
    RAISE EXCEPTION 'Rate limit exceeded';
  END IF;

  SELECT COALESCE(display_name, 'Joueur') INTO v_name
  FROM public.profiles WHERE id = v_uid;

  INSERT INTO public.match_chat_messages (match_id, sender_id, sender_name, content)
  VALUES (p_match_id, v_uid, v_name, v_clean)
  RETURNING id INTO v_msg_id;

  RETURN v_msg_id;
END;
$$;

-- Enable realtime on notifications, match_invitations, friendships, match_chat_messages
DO $$
DECLARE
  tbl TEXT;
BEGIN
  FOREACH tbl IN ARRAY ARRAY['notifications', 'match_invitations', 'friendships', 'match_chat_messages'] LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = tbl
    ) THEN
      EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', tbl);
    END IF;
  END LOOP;
END $$;
