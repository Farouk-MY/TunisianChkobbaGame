-- Migration 002: Add `gender` and `preferred_locale` to `public.profiles`
-- Apply via Supabase Dashboard -> SQL Editor or Supabase CLI (`supabase db push`).
-- Do NOT assume these columns exist in live Postgres until this migration is applied.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS gender TEXT NOT NULL DEFAULT 'male';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'profiles_gender_check'
  ) THEN
    ALTER TABLE public.profiles
      ADD CONSTRAINT profiles_gender_check CHECK (gender IN ('male', 'female'));
  END IF;
END $$;

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS preferred_locale TEXT NOT NULL DEFAULT 'fr';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'profiles_preferred_locale_check'
  ) THEN
    ALTER TABLE public.profiles
      ADD CONSTRAINT profiles_preferred_locale_check
      CHECK (preferred_locale IN ('en', 'fr', 'aeb'));
  END IF;
END $$;

-- Note: Phase B (`003_+`) restricts direct `profiles` UPDATE columns so users
-- can update cosmetic settings (`display_name`, `avatar_url`, `gender`,
-- `preferred_locale`) while preventing client tampering with `elo_rating` or stats.
