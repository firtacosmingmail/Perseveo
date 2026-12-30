-- Remote feature flags (#84): public.feature_flags (one row per flag and
-- platform) and public.feature_flag_testers (accounts that always get a flag).
-- Served by the `feature-flags` Edge Function (see supabase/API.md and
-- docs/FEATURE_FLAGS_RUNBOOK.md). Apply it after
-- 20261221120000_project_color.sql (the previous migration).
--
-- ADDITIVE only: two new tables and four seed rows, all disabled. Nothing
-- existing changes, so older apps (which never call the function) are not
-- affected.
--
-- Access model: RLS is ON for both tables with NO policies, and anon /
-- authenticated have no privileges at all, so clients can never read the raw
-- rows or the tester list. Only the service role (which bypasses RLS) reads
-- them, inside the `feature-flags` function, which answers evaluated booleans
-- only. Flags and testers are edited in the Supabase dashboard / SQL editor.
--
-- A flag is on for a caller when:
--   the caller is a tester for that flag
--   OR (enabled AND build >= min_build)   -- the row for the caller's platform
--
-- Constraints are NAMED explicitly, never auto-generated, so no name can
-- clash with an existing one.
--
-- NEVER commit tester ids or emails here: this repository is public.

-- ---------------------------------------------------------------------------
-- feature_flags
-- ---------------------------------------------------------------------------

create table public.feature_flags (
  -- The app's flag name, e.g. 'paywall', 'rewardedAds'.
  key text not null,
  platform text not null,
  enabled boolean not null default false,
  -- Builds below this build number stay off (testers excepted).
  min_build integer not null default 0,
  description text,
  updated_at timestamptz not null default now(),
  constraint feature_flags_pkey primary key (key, platform),
  constraint feature_flags_key_check check (key ~ '^[a-z][A-Za-z0-9]{0,39}$'),
  constraint feature_flags_platform_check check (platform in ('ios', 'android')),
  constraint feature_flags_min_build_check check (min_build >= 0)
);

create trigger feature_flags_set_updated_at
  before update on public.feature_flags
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- feature_flag_testers
-- ---------------------------------------------------------------------------

create table public.feature_flag_testers (
  flag_key text not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint feature_flag_testers_pkey primary key (flag_key, user_id)
);

-- The function looks testers up by user; account deletion deletes by user.
create index feature_flag_testers_user_id_idx
  on public.feature_flag_testers (user_id);

-- ---------------------------------------------------------------------------
-- Row-level security and privileges: service role only
-- ---------------------------------------------------------------------------

alter table public.feature_flags enable row level security;
alter table public.feature_flag_testers enable row level security;

-- No policies on purpose: anon and authenticated get nothing.
revoke all on public.feature_flags, public.feature_flag_testers from anon;
revoke all on public.feature_flags, public.feature_flag_testers from authenticated;
grant all on public.feature_flags, public.feature_flag_testers to service_role;

-- ---------------------------------------------------------------------------
-- Seed: the two remote flags on both platforms, all OFF
-- ---------------------------------------------------------------------------

insert into public.feature_flags (key, platform, enabled, min_build, description) values
  ('paywall', 'ios', false, 0,
   'Perseveo Plus: the one-project limit and the Plus entry points (docs/PLUS.md)'),
  ('paywall', 'android', false, 0,
   'Perseveo Plus: the one-project limit and the Plus entry points (docs/PLUS.md)'),
  ('rewardedAds', 'ios', false, 0,
   'Opt-in rewarded ads that unlock a Plus feature for a day'),
  ('rewardedAds', 'android', false, 0,
   'Opt-in rewarded ads that unlock a Plus feature for a day');
