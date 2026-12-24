# Online Multiplayer Security & Authoritative Server Report

## 1. Authoritative Server Engine
- Deployed Supabase Edge Function: `supabase/functions/chkobba-engine/index.ts` (function ID `c55cb5b9-78ad-45f9-b437-192f6c7d6760`, `ACTIVE`, `verify_jwt: true`).
- Client multiplayer stack (`lib/features/multiplayer/data/services/matchmaking_service.dart`, `online_game_service.dart`, `online_game_provider.dart`) routes match creation, quick match, join by code/ID, `play_card`, `start_next_round`, `request_rematch`, `forfeit`, and `claim_timeout` through `chkobba-engine`.

## 2. Hidden Information & State Integrity
- Full deck and unmasked hands are stored exclusively in `public.match_private_state` (RLS enabled with 0 client policies — inaccessible to `anon` and `authenticated` roles).
- Client updates arrive via `public.match_player_views` (`RLS`: `auth.uid() = player_id`) containing projected states where `GameState.toMap(forPlayer: playerId)` masks opponent/partner hands and replaces `deck` entries with `{rank: 0, suit: 'hidden', id: 'hidden'}` placeholders.
- Concurrency & idempotency: `matches.state_version` optimistic locking + `match_actions` deduplication + client `actionId` generation, rolling back optimistic preview on server rejection.

## 3. Supabase Schema & Advisors Check
- Applied migrations `002..008` on Supabase project `iomgniafrprrlggyqeec`, including `008_fix_match_rls_recursion.sql` isolating cross-table RLS checks into `SECURITY DEFINER` `STABLE` functions (`is_match_participant`, `is_public_waiting_or_own_match`), resolving `42P17` recursion.
- Verified with `execute_sql`: `SELECT count(*) FROM public.matches`, `match_participants`, and `match_chat_messages` succeed under `SET LOCAL ROLE authenticated`.
- Supabase `get_advisors(type: "security")` notes expected `rls_enabled_no_policy` on `public.match_private_state` (by design) plus project dashboard recommendations (`auth_leaked_password_protection` disabled in Auth settings; `pg_graphql` schema exposure notices on public/authenticated tables).
