# Remote feature flags: runbook

How to switch `paywall` and `rewardedAds` on and off without a release
(#84). Background: README "Feature flags" > "Remote flags", the endpoint in
[supabase/API.md](../supabase/API.md) "Feature flags", the Plus rollout in
[PLUS.md](PLUS.md).

Run the SQL below in the Supabase dashboard › **SQL editor** of the project
(it runs as `postgres`, which can read and write both tables; the app's
clients can't). Open apps pick a change up on their next start or resume
(resume fetches at most every 5 minutes). Nothing needs a deploy.

**Rule** (per flag, the row of the caller's platform):

```
the caller is a tester for that flag
OR (enabled AND app build number >= min_build)
```

No row, an unknown platform or a missing build is off.

> **Never commit tester ids or emails** to this repository (it is public).
> Type the email into the SQL editor only; don't paste the queries with a
> real address into issues, PRs or docs.

> `AppEnv.dev` and `AppEnv.prod` use the **same** Supabase project: a
> change also affects local debug runs. Override it locally with
> `--dart-define=FF_PAYWALL=true|false`.

Known keys: `paywall`, `rewardedAds`. Platforms: `ios`, `android`.

## Check the current state

```sql
select key, platform, enabled, min_build, updated_at
from public.feature_flags
order by key, platform;

-- Testers, with their email (stays in the dashboard).
select t.flag_key, u.email, t.created_at
from public.feature_flag_testers t
join auth.users u on u.id = t.user_id
order by t.flag_key, u.email;
```

## Turn on for one platform

From a given build up (older installed builds stay off). Replace `ios`
with `android` for the other platform, and `123` with the build number
(`CFBundleVersion` / `versionCode`, the `+N` of `pubspec.yaml`'s version in
the release).

```sql
update public.feature_flags
set enabled = true, min_build = 123
where key = 'paywall' and platform = 'ios';
```

Every build (no minimum):

```sql
update public.feature_flags
set enabled = true, min_build = 0
where key = 'paywall' and platform = 'ios';
```

## Turn off for one platform

```sql
update public.feature_flags
set enabled = false
where key = 'paywall' and platform = 'ios';
```

Both platforms at once:

```sql
update public.feature_flags
set enabled = false
where key = 'paywall';
```

Subscribers keep Plus when `paywall` is off. Testers keep seeing the flag
until they are removed (below).

## Change only `min_build`

```sql
update public.feature_flags
set min_build = 124
where key = 'paywall' and platform = 'ios';
```

## Add a tester (by email)

The tester gets the flag on every platform and build, even while it is
disabled or below `min_build`. The account must exist (signed up at least
once).

```sql
insert into public.feature_flag_testers (flag_key, user_id)
select 'paywall', id
from auth.users
where lower(email) = lower('<tester email>')
on conflict (flag_key, user_id) do nothing
returning flag_key, user_id;
```

`returning` shows one row when it worked; no row means no account with that
email (or already a tester). Check with the queries above.

## Remove a tester (by email)

```sql
delete from public.feature_flag_testers
where flag_key = 'paywall'
  and user_id = (select id from auth.users where lower(email) = lower('<tester email>'))
returning flag_key, user_id;
```

Remove every tester of a flag:

```sql
delete from public.feature_flag_testers where flag_key = 'paywall';
```

Deleting an account removes its tester rows too (`account-delete`, and the
foreign key cascades).

## Check what an app gets

Without a token (signed out, never a tester); replace the build number:

```sh
curl -s "https://fwikodmrfoorbstmkedx.supabase.co/functions/v1/feature-flags?platform=ios&build=123" \
  -H "apikey: <anon key>"
```

Expected: `{"flags":{"paywall":false,"rewardedAds":false}}` (or `true` for
an enabled flag at or above `min_build`). With the app, sign in as the
tester, then restart or resume the app.

## Add a new flag later

1. A migration that inserts the rows (all `enabled = false`), e.g.
   `('newFlag', 'ios', false, 0, '…')` and the same for `android`.
2. Add the key to `REMOTE_FLAGS` in
   `supabase/functions/_shared/feature_flags.ts` and deploy `feature-flags`.
3. Read it in the app (`RemoteFlags` in
   `lib/core/config/feature_flags.dart`). Older builds ignore unknown keys.
