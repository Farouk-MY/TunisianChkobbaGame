-- Migration 008: Break cross-table RLS recursion between matches and match_participants

CREATE OR REPLACE FUNCTION public.is_match_participant(p_match_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.match_participants
    WHERE match_id = p_match_id AND player_id = auth.uid()
  );
$$;

CREATE OR REPLACE FUNCTION public.is_public_waiting_or_own_match(p_match_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.matches
    WHERE id = p_match_id
      AND (
        host_id = auth.uid()
        OR guest_id = auth.uid()
        OR (status = 'waiting' AND is_private = false)
      )
  );
$$;

REVOKE ALL ON FUNCTION public.is_match_participant(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_match_participant(UUID) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.is_public_waiting_or_own_match(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_public_waiting_or_own_match(UUID) TO authenticated, service_role;

DROP POLICY IF EXISTS "Participants or public waiting rooms viewable" ON public.matches;
CREATE POLICY "Participants or public waiting rooms viewable"
  ON public.matches FOR SELECT
  USING (
    (status = 'waiting' AND is_private = false AND auth.uid() IS NOT NULL)
    OR host_id = auth.uid()
    OR guest_id = auth.uid()
    OR public.is_match_participant(id)
  );

DROP POLICY IF EXISTS "Participants can view match seats" ON public.match_participants;
CREATE POLICY "Participants can view match seats"
  ON public.match_participants FOR SELECT
  USING (
    player_id = auth.uid()
    OR public.is_match_participant(match_id)
    OR public.is_public_waiting_or_own_match(match_id)
  );

DROP POLICY IF EXISTS "Participants view match actions" ON public.match_actions;
CREATE POLICY "Participants view match actions"
  ON public.match_actions FOR SELECT
  USING (public.is_match_participant(match_id));

DROP POLICY IF EXISTS "Active match participants view unblocked chat" ON public.match_chat_messages;
CREATE POLICY "Active match participants view unblocked chat"
  ON public.match_chat_messages FOR SELECT
  USING (
    public.is_match_participant(match_id)
    AND EXISTS (
      SELECT 1 FROM public.matches m
      WHERE m.id = match_chat_messages.match_id
        AND m.status = 'playing'
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.user_blocks ub
      WHERE ub.blocker_id = auth.uid()
        AND ub.blocked_id = match_chat_messages.sender_id
    )
  );
