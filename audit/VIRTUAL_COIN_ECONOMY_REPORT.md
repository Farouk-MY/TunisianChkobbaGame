# Virtual Coin Economy Report (Non-Gambling)

## 1. Non-Gambling Design & Guardrails
- Virtual game coins are **non-cashable**, cannot be withdrawn or exchanged for real money, and cannot be minted by Flutter clients.
- All balance updates execute inside Postgres `SECURITY DEFINER` RPCs and `chkobba-engine` Edge Function with row locks and an append-only ledger (`wallet_transactions`).
- Target stakes supported: `[0, 10, 25, 50, 100]` (`Free` matches always remain available even at 0 coins).
- Starter balance: `100` coins on wallet initialization; daily reward: `+20` coins once per UTC day via `rpc_claim_daily_reward(p_idempotency_key)`.

## 2. Database & Client Wiring
- Schema (`supabase/migrations/004_virtual_coin_economy.sql` & `007_rls_and_function_hardening.sql`): `public.economy_config`, `public.wallets`, `public.wallet_transactions`, `public.match_escrows`.
- Provider (`lib/features/wallet/data/wallet_provider.dart`): account-scoped `WalletProvider` (clears cleanly when anonymous/guest).
- UI: Coin balance pill on `ChkobaHomePage` header & `LobbyPage` header, stake selector in `LobbyPage`, and dedicated ledger/daily-reward screen `WalletPage` (`/wallet`).
