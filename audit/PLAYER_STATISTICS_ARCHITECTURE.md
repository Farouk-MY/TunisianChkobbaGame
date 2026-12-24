# Player Career Statistics & Match History Architecture

## 1. Account Isolation & Idempotency
- Client repository: `lib/features/profile/data/services/statistics_service.dart` (`StatisticsService`).
- Models: `lib/features/profile/domain/models/player_career_stats.dart` (`MatchResultRecord`, `ModeStatsBucket`, `PlayerCareerStats`).
- Storage keys are strictly scoped per identity:
  - Authenticated users: `career_match_results_v2_user_<supabaseUserId>`.
  - Offline guests: `career_match_results_v2_guest_<stableLocalGuestId>`.
- Deduplication key: `matchId` per owner bucket on device + `UNIQUE(match_id, player_id)` on Supabase `public.player_match_results`.
- Legacy unscoped `GameHistoryService` records are imported once into the local guest bucket; guest-to-account linking transfers local guest records via `StatisticsService.migrateGuestToAccount(targetUserId)` without overwriting existing account records or forging competitive online ELO/coins.

## 2. Database Schema & Server Consistency
- Migrations `006_player_statistics.sql` and `007_rls_and_function_hardening.sql` define:
  - `public.player_match_results`
  - `public.player_statistics` (streaks, 5 scoring categories, win/loss/draw/abandoned totals)
  - `public.rpc_sync_offline_match_result(...)` (SECURITY DEFINER RPC with `SET search_path = public`).
- Online match completion settles `player_match_results` and `player_statistics` inside `supabase/functions/chkobba-engine/index.ts`.

## 3. UI Integration
- `ChkobaHomePage`, `ProfilePage`, `GameHistoryPage`, and `StatisticsPage` (`/statistics`) all read reactively from `StatisticsService`.
- `GameBoardPage` records match outcomes (win/loss and mid-match abandonment after >= 1 move) once per session ID.
