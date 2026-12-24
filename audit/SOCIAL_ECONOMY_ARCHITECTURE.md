# Server-Authoritative Multiplayer, Virtual Economy & Social Architecture

**Date:** 2026-12-13  
**Project:** `chkobba_tn` (`TunisianChkobbaGame`)  
**Target Stack:** Flutter (`Provider`) + Supabase (PostgreSQL + RLS + RPC + Edge Functions + Realtime) + Optional FCM for background push.

---

## 1. Security Boundary & Non-Negotiable Principles

1. **Zero Client Authority Online:** Clients submit move *intents* (`play_card(match_id, action_id, played_card_id, selected_card_ids, expected_version)`) or *rematch/forfeit/invite/chat/reaction* intents. The Supabase server validates legality against Chkobba domain rules (`Q=8, J=9, K=10`, mandatory capture, single-match priority, `finalCardOfRound` Chkobba check, Bermila `7s -> 6s`, `2-pt` lead) inside an Edge Function (`Deno` TypeScript engine mirroring `chkobba_domain` verbatim) and commits atomically via PostgreSQL functions (`SECURITY DEFINER`).
2. **Hidden Information Isolation:**
   - Unrevealed `deck` and full private `hands` live **exclusively** in `match_private_state` (RLS `false` for all `authenticated`/`anon` roles; readable/writable only by `service_role` / `SECURITY DEFINER` RPCs).
   - Clients subscribe only to **`match_player_views`** (`SELECT` policy: `auth.uid() = player_id`) or per-player private Broadcast topics (`match:<match_id>:player:<user_id>`), receiving only:
     - Own `hand` card IDs
     - Opponent `hand_count` (never card identities)
     - `deck_count` (never `deck` array)
     - `table_cards`, `capture_history`, `round_number`, `current_player_id`, `scores`, `turn_deadline_at`, `version`.
3. **Immutable Competitive Ledgers:** Direct client `INSERT`/`UPDATE`/`DELETE` on `wallets`, `wallet_transactions`, `match_escrows`, `player_match_results`, `matches` (result/score columns), and `profiles.{elo_rating,games_played,games_won,total_chkobbas,highest_score}` are denied by RLS and column-level privileges (`REVOKE UPDATE (...) ON public.profiles FROM authenticated, anon`).

---

## 2. Database Schema & RLS Overview (`supabase/migrations/002+`)

### 2.1 Profiles & Identity Extensions
- Extend `public.profiles`:
  - `gender TEXT NOT NULL DEFAULT 'male' CHECK (gender IN ('male', 'female'))`
  - `friend_code TEXT UNIQUE NOT NULL` (auto-generated uppercase 8-char code excluding `0/O/1/I`, immutable by client)
  - `preferred_locale TEXT NOT NULL DEFAULT 'fr' CHECK (preferred_locale IN ('en', 'fr', 'aeb'))`
  - `is_guest BOOLEAN NOT NULL DEFAULT false`
- **Column-level update hardening:** Users may `UPDATE` only `(display_name, avatar_url, gender, preferred_locale)` where `auth.uid() = id`. `elo_rating`, `games_played`, `games_won`, `total_chkobbas`, `highest_score`, and `friend_code` are writable only by `service_role` / `SECURITY DEFINER` triggers/RPCs.

### 2.2 Server-Authoritative Multiplayer Tables
- **`public.matches`** *(reconciled schema)*:
  - `id`, `match_code`, `mode` (`'1v1'` / `'2v2'`), `host_id`, `guest_id`, `host_name`, `host_avatar`, `guest_name`, `guest_avatar`, `status` (`'waiting'`, `'ready_check'`, `'playing'`, `'finished'`, `'cancelled'`, `'abandoned'`), `target_score` (`CHECK IN (11, 21, 31)`), `stake_amount INT NOT NULL DEFAULT 0`, `is_private BOOLEAN NOT NULL DEFAULT false`, `turn_timeout_seconds INT NOT NULL DEFAULT 30`, `state_version BIGINT NOT NULL DEFAULT 0`, `winner_id`, `host_score`, `guest_score`, `rematch_host`, `rematch_guest`, `parent_match_id`, `next_match_id`, `created_at`, `started_at`, `finished_at`.
  - **RLS (`SELECT`):** Participants only (`auth.uid() IN (host_id, guest_id)`) OR public matchmaking summary RPC (`join_quick_match` / `join_match_by_code`), preventing unauthenticated scraping of private `match_code`s.
- **`public.match_participants`** *(supports both 1v1 and future Phase F 2v2)*:
  - `(match_id, player_id)` PK, `seat_index` (`0..3`), `team_index` (`0..1`), `is_ready BOOLEAN`, `last_seen_at TIMESTAMPTZ`, `connection_state` (`'online'`, `'reconnecting'`, `'disconnected'`), `forfeited BOOLEAN DEFAULT false`.
- **`public.match_private_state`** *(RLS: deny all client roles)*:
  - `match_id PK`, `deck_json JSONB`, `hands_json JSONB`, `captured_json JSONB`, `round_meta_json JSONB`, `turn_deadline_at TIMESTAMPTZ`, `state_version BIGINT`.
- **`public.match_player_views`** *(Realtime-enabled per-player projection)*:
  - `(match_id, player_id)` PK, `projection_json JSONB`, `state_version BIGINT`, `updated_at TIMESTAMPTZ`.
  - **RLS (`SELECT`):** `auth.uid() = player_id` only. Zero writes from clients.
- **`public.match_actions`** *(idempotency log)*:
  - `(match_id, action_id UUID)` PK, `player_id UUID`, `expected_version BIGINT`, `action_type TEXT`, `payload_json JSONB`, `result_status TEXT`, `created_at TIMESTAMPTZ`.
  - Prevents duplicate execution on mobile retries and enforces strict optimistic version matching (`expected_version == state_version`).

---

## 3. Virtual Coin Economy, Ledger & Atomic Escrow (Phase C)

### 3.1 Non-Gambling Policy & Guest Definition
- **Strict closed-loop virtual coins:** Coins are strictly non-transferable in-game tokens for staked Chkobba rooms. Zero cash-out, withdrawals, fiat conversion, or crypto integrations.
- **Guest Account Policy:**
  - Anonymous Supabase guests (`isAnonymous == true`) may play offline vs AI and casual un-staked online matches.
  - Guests receive a local practice coin preview (or starter casual wallet locked to `stake_amount = 0`) and **cannot enter coin-staked competitive queues** until upgraded/linked via Google or Email/Password (preventing infinite guest account farming).

### 3.2 Tables & Ledger Design
- **`public.wallets`**:
  - `user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE`
  - `available_balance INT NOT NULL DEFAULT 100 CHECK (available_balance >= 0)` *(configurable starter bonus)*
  - `locked_escrow INT NOT NULL DEFAULT 0 CHECK (locked_escrow >= 0)`
  - `last_daily_claim_at TIMESTAMPTZ`
  - `updated_at TIMESTAMPTZ`
  - **RLS:** `SELECT` own row only (`auth.uid() = user_id`). Zero direct `INSERT`/`UPDATE`/`DELETE` from client roles.
- **`public.wallet_transactions`** *(immutable audit ledger)*:
  - `id UUID PRIMARY KEY DEFAULT gen_random_uuid()`
  - `user_id UUID NOT NULL REFERENCES public.profiles(id)`
  - `transaction_type TEXT NOT NULL CHECK (type IN ('starter_grant', 'daily_reward', 'stake_reserve', 'stake_refund', 'match_win_payout', 'admin_adjustment'))`
  - `amount_delta INT NOT NULL` *(signed)*
  - `balance_before INT NOT NULL`
  - `balance_after INT NOT NULL`
  - `match_id UUID REFERENCES public.matches(id)`
  - `idempotency_key TEXT UNIQUE NOT NULL`
  - `description_key TEXT NOT NULL` *(localization-safe semantic key + metadata JSONB)*
  - `metadata_json JSONB NOT NULL DEFAULT '{}'`
  - `created_at TIMESTAMPTZ NOT NULL DEFAULT now()`
- **`public.match_escrows`**:
  - `id UUID PRIMARY KEY DEFAULT gen_random_uuid()`
  - `match_id UUID UNIQUE NOT NULL REFERENCES public.matches(id)`
  - `stake_per_player INT NOT NULL CHECK (stake_per_player IN (0, 10, 25, 50, 100))`
  - `total_pot INT NOT NULL DEFAULT 0`
  - `status TEXT NOT NULL CHECK (status IN ('open', 'locked', 'settled', 'refunded'))`
  - `settled_at TIMESTAMPTZ`, `settlement_idempotency_key TEXT UNIQUE`

### 3.3 Atomic Escrow Lifecycle (Postgres RPC)
1. **Reserve:** Inside `BEGIN ... SELECT ... FOR UPDATE` on `wallets`, deduct `stake` from `available_balance`, increment `locked_escrow`, write `stake_reserve` transaction keyed by `'reserve:' || match_id || ':' || user_id`.
2. **Cancel Before Start:** If waiting match is cancelled or invite expires, `status` -> `'refunded'`, restore `available_balance` from `locked_escrow`, insert `stake_refund` keyed by `'refund:' || match_id || ':' || user_id`.
3. **Finalization / Forfeit:** Only authoritative Edge Function / server RPC transitioning `matches.status` from `'playing'` to `'finished'` settles the escrow **once** (`UPDATE match_escrows SET status='settled' WHERE match_id=$1 AND status='locked' RETURNING *`), awards winner pot (`winner_id`), clears losers' `locked_escrow`, and logs `match_win_payout` ledger row keyed by `'payout:' || match_id`.
4. **Offline Separation:** Offline matches report self-attested stats locally/privately and **never** invoke coin payouts, stake deductions, or ELO updates.

---

## 4. Friends, Invitations & Notifications (Phase D)

### 4.1 Friendships & Discovery
- **`public.friendships`**:
  - `id UUID PRIMARY KEY`, `requester_id UUID`, `addressee_id UUID`, `status TEXT CHECK (status IN ('pending', 'accepted', 'blocked'))`, `blocked_by UUID`, `created_at`, `updated_at`.
  - Unique constraint on ordered pair `(LEAST(requester_id, addressee_id), GREATEST(requester_id, addressee_id))`.
  - Search strictly by `friend_code` via RPC (`lookup_player_by_friend_code(code TEXT)`) returning only `(id, display_name, avatar_url, elo_rating, friend_code)` — **never exposing user emails** and excluding users who blocked the caller.

### 4.2 Invitations
- **`public.match_invitations`**:
  - `id UUID PRIMARY KEY`, `sender_id UUID`, `recipient_id UUID`, `match_id UUID`, `mode TEXT`, `target_score INT`, `stake_amount INT`, `status TEXT CHECK (status IN ('pending', 'accepted', 'declined', 'expired', 'cancelled'))`, `expires_at TIMESTAMPTZ NOT NULL`, `created_at TIMESTAMPTZ`.
  - Rejects duplicate active invites between same sender/recipient (`UNIQUE partial index WHERE status = 'pending'`) and rejects blocked pairs, insufficient coins, or expired timestamps (`expires_at <= now()`).

### 4.3 Notifications & Push Transport
- **`public.notifications`**:
  - `id UUID PRIMARY KEY`, `user_id UUID`, `type TEXT` (`'friend_request'`, `'friend_accepted'`, `'match_invite'`, `'match_result'`, `'wallet_reward'`), `title_key TEXT`, `body_params JSONB`, `entity_id UUID`, `is_read BOOLEAN DEFAULT false`, `created_at TIMESTAMPTZ`.
  - **Foreground:** Supabase Realtime `postgres_changes` filtered to `user_id = auth.uid()`.
  - **Background Push (Optional External Setup):** `user_push_tokens` table + backend webhook to FCM. Marked as external dependency requiring Firebase `google-services.json` / APNs key & server secret outside repository.

---

## 5. Ephemeral Match Chat & Shared Reaction System (Phase E)

### 5.1 Match-Scoped Chat (`public.match_chat_messages`)
- Columns: `id`, `match_id`, `sender_id`, `body TEXT CHECK (char_length(body) BETWEEN 1 AND 240)`, `created_at`.
- **RLS:** `SELECT` / `INSERT` allowed strictly while `auth.uid()` is a participant in `match_participants` AND `matches.status IN ('waiting', 'ready_check', 'playing', 'finished')` within grace window.
- **Abuse & Lifecycle Controls:**
  - Server/RPC per-user sliding-window rate limit (e.g., max `5` messages / `10s`) + basic client/server profanity/spam filter.
  - Ephemeral retention: scheduled/trigger purge deletes `match_chat_messages` immediately on cancel/abandon or `N` minutes after `finished_at` (never stored in global `SharedPreferences`). User-written text renders verbatim (never altered by i18n).

### 5.2 Unified Approved Reaction Contract (`ReactionCatalog`)
- Shared by:
  1. **Human offline gestures**
  2. **AI (`AIReactionPolicy`)** — strictly deterministic/rule-driven importance classification (`low`, `medium`, `high`, `critical`), personality styling (`calm`, `competitive`, `confident`, `playful`, `respectful`), per-event deduplication, minimum cooldown, zero hidden info reads, respectful opponent acknowledgment (never mocking), optional mute / reduced-motion respect.
  3. **Online multiplayer** — clients submit **only `reaction_id`** from the allowlisted enum (never raw animation payloads, emojis, or spoofed `sender_id`). Server/RPC validates participant membership + rate limit (e.g., `1` reaction per `3.0s`) and fans out via Realtime Broadcast/table event (`{match_id, sender_id, reaction_id, turn_version, timestamp}`). Reactions never mutate match state or scores.

---

## 6. Career Statistics & Match History Integrity (Phase G)

- **`public.player_match_results`**:
  - `id UUID PRIMARY KEY`, `match_id TEXT NOT NULL`, `player_id UUID NOT NULL REFERENCES public.profiles(id)`, `opponent_id UUID`, `mode TEXT CHECK (mode IN ('1v1_ai', '1v1_online', '2v2_ai', '2v2_online'))`, `is_online BOOLEAN`, `ai_difficulty TEXT`, `result TEXT CHECK (result IN ('win', 'loss', 'draw', 'abandoned'))`, `player_score INT`, `opponent_score INT`, `target_score INT`, `rounds_played INT`, `chkobbas_count INT`, `sevens_of_diamonds_count INT`, `dinari_points INT`, `carta_points INT`, `bermila_points INT`, `cards_captured INT`, `duration_seconds INT`, `source_trust TEXT CHECK (source_trust IN ('server_authoritative', 'client_offline_self_reported'))`, `finalized_at TIMESTAMPTZ`, **`UNIQUE(match_id, player_id)`**.
- **`public.player_statistics` (SQL View + Client Model):**
  - Derived deterministically from `player_match_results` (`FILTER (WHERE is_online AND source_trust = 'server_authoritative')` vs `FILTER (WHERE NOT is_online)`), computing `win_rate = wins / NULLIF(completed_matches, 0) * 100` (excluding unstarted/cancelled matches), streaks, highs, and difficulty/mode breakdowns.
- **Guest Local Scoping & Safe Upgrade:**
  - Local offline results keyed by `stats_v2_<accountOrGuestId>` with unique `matchId` set on match creation.
  - Legacy unscoped `game_history` / `player_stats` keys migrate at most once into the active Guest profile without ever leaking into another Google/Email user's history; linking an anonymous Supabase account preserves guest UID (`linkIdentity`) or merges offline history once via idempotent `match_id`.
