-- Migration 007: Lock Down Function EXECUTE & Revoke Anon Exposure on Sensitive Tables

-- 1. Revoke public/anon/authenticated EXECUTE on trigger & internal helpers
REVOKE ALL ON FUNCTION public.generate_friend_code() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.assign_profile_friend_code() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.protect_profile_authoritative_columns() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.purge_ephemeral_match_chat() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.internal_ensure_wallet(UUID) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_init_wallet_for_profile() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.recompute_player_statistics(UUID) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_sync_player_statistics() FROM PUBLIC, anon, authenticated;

-- 2. Revoke PUBLIC and anon EXECUTE on all rpc_* endpoints; grant strictly to authenticated + service_role
DO $$
DECLARE
  fn TEXT;
BEGIN
  FOREACH fn IN ARRAY ARRAY[
    'public.rpc_heartbeat_match(uuid)',
    'public.rpc_get_or_init_wallet()',
    'public.rpc_claim_daily_reward(text)',
    'public.rpc_search_players(text)',
    'public.rpc_send_friend_request(uuid)',
    'public.rpc_respond_friend_request(uuid, boolean)',
    'public.rpc_cancel_friend_request(uuid)',
    'public.rpc_remove_friend(uuid)',
    'public.rpc_block_user(uuid)',
    'public.rpc_unblock_user(uuid)',
    'public.rpc_send_match_invitation(uuid, uuid)',
    'public.rpc_respond_match_invitation(uuid, boolean)',
    'public.rpc_send_match_chat(uuid, text)',
    'public.rpc_sync_offline_match_result(text, text, text, text, text, integer, integer, integer, integer, integer, boolean, integer, integer, integer, integer, integer, integer, timestamp with time zone)'
  ] LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', fn);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated, service_role', fn);
  END LOOP;
END $$;

-- 3. Remove anon table privileges on private/match/wallet/social tables
REVOKE ALL ON public.match_private_state FROM PUBLIC, anon, authenticated;
REVOKE ALL ON public.wallets FROM anon;
REVOKE ALL ON public.wallet_transactions FROM anon;
REVOKE ALL ON public.match_escrows FROM anon;
REVOKE ALL ON public.match_player_views FROM anon;
REVOKE ALL ON public.match_actions FROM anon;
REVOKE ALL ON public.match_chat_messages FROM anon;
REVOKE ALL ON public.friendships FROM anon;
REVOKE ALL ON public.user_blocks FROM anon;
REVOKE ALL ON public.match_invitations FROM anon;
REVOKE ALL ON public.notifications FROM anon;
REVOKE ALL ON public.user_push_tokens FROM anon;
REVOKE ALL ON public.player_match_results FROM anon;
REVOKE ALL ON public.player_statistics FROM anon;
