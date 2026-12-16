-- Bad-day kit (Projects, #59): public.plan_prompts, the synced memory of the
-- bad-day kit, with RLS and the last-write-wins (LWW) functions used by the
-- `plan-prompts` Edge Function. Same rules as the other Projects tables
-- (20261114120000_projects.sql, 20261127120000_goals_time_blocks.sql,
-- 20261203120000_goal_profiles.sql); apply it after
-- 20261204120000_focus_session_plan.sql.
--
-- This migration only ADDS objects. It reuses (does not change) the helpers
-- public.set_server_updated_at() and public.sync_cursor_now(). Older apps do
-- not call it and are unaffected.
--
-- One row is one fact, never edited by another fact:
--
--   kind         prompt_key                          meaning
--   shrink       shrink|<projectId>|<runKey>         the lighter-plan offer was shown
--                                                    for this run of sessions
--   checkin      checkin|<goalId>                    the two-week check-in was shown
--                                                    (choice = the answer, if any)
--   fresh        fresh|monday|<yyyy-MM-dd>           the fresh-start offer was shown
--                fresh|4w|<goalId>                   at this boundary
--   fresh_start  fresh_start|<yyyy-MM-dd>            a fresh start was taken that day
--                                                    (fresh_start_on = that day)
--
-- The app derives the row id from prompt_key (UUID v5), so two devices that
-- record the same fact write the SAME row and last-write-wins merges them;
-- distinct facts are distinct rows, so merging devices is a union: a prompt
-- seen on either device counts as seen, and the active fresh start is the
-- latest fresh_start_on of the live rows. prompt_key is also unique per user
-- (plan_prompts_user_prompt_key_key) so a client that derives ids another way
-- cannot store the same fact twice (409 conflict).
--
-- Personal data: every row belongs to its user (user_id = auth.uid(), RLS),
-- is deleted with the auth user (on delete cascade) and is emptied by the
-- account-delete function (USER_TABLES). project_id / goal_id reference the
-- project (shrink) or goal (checkin, fresh|4w) per user with composite
-- foreign keys (on delete cascade): such a row can only be written once its
-- project / goal exists on the server (tombstoned ones count), so the app
-- pushes plan prompts after projects and goals. No free text is stored.
--
-- admin_stats is unchanged.

-- ---------------------------------------------------------------------------
-- plan_prompts
-- ---------------------------------------------------------------------------

create table public.plan_prompts (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id uuid not null,
  prompt_key text not null,
  kind text not null,
  project_id uuid,
  goal_id uuid,
  choice text,
  fresh_start_on date,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_updated_at timestamptz not null default now(),
  constraint plan_prompts_pkey primary key (user_id, id),
  constraint plan_prompts_user_prompt_key_key unique (user_id, prompt_key),
  constraint plan_prompts_kind_check check (
    kind in ('shrink', 'checkin', 'fresh', 'fresh_start')
  ),
  -- "<kind>|<part>|..." with ids, day keys and boundary names as parts.
  constraint plan_prompts_prompt_key_check check (
    char_length(prompt_key) <= 200
    and prompt_key ~ '^[a-z][a-z_]*(\|[A-Za-z0-9_-]{1,64}){1,4}$'
    and split_part(prompt_key, '|', 1) = kind
  ),
  constraint plan_prompts_choice_check check (
    choice is null or choice ~ '^[a-z][a-z0-9_]{0,39}$'
  ),
  -- Only a fresh start taken carries a day.
  constraint plan_prompts_fresh_start_on_check check (
    (kind = 'fresh_start') = (fresh_start_on is not null)
  ),
  constraint plan_prompts_project_fk foreign key (user_id, project_id)
    references public.projects (user_id, id) on delete cascade,
  constraint plan_prompts_goal_fk foreign key (user_id, goal_id)
    references public.goals (user_id, id) on delete cascade
);

create index plan_prompts_user_server_updated_at_idx
  on public.plan_prompts (user_id, server_updated_at);

create index plan_prompts_user_project_idx
  on public.plan_prompts (user_id, project_id) where project_id is not null;

create index plan_prompts_user_goal_idx
  on public.plan_prompts (user_id, goal_id) where goal_id is not null;

create trigger plan_prompts_set_server_updated_at
  before insert or update on public.plan_prompts
  for each row execute function public.set_server_updated_at();

-- ---------------------------------------------------------------------------
-- Row-level security
-- ---------------------------------------------------------------------------

alter table public.plan_prompts enable row level security;

create policy "plan_prompts_select_own" on public.plan_prompts
  for select to authenticated using (user_id = (select auth.uid()));
create policy "plan_prompts_insert_own" on public.plan_prompts
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "plan_prompts_update_own" on public.plan_prompts
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "plan_prompts_delete_own" on public.plan_prompts
  for delete to authenticated using (user_id = (select auth.uid()));

revoke all on public.plan_prompts from anon;
grant select, insert, update, delete on public.plan_prompts to authenticated;

-- ---------------------------------------------------------------------------
-- LWW functions. SECURITY INVOKER (RLS applies, auth.uid() is the caller).
-- A write is applied only if nothing is stored or the incoming updated_at is
-- strictly greater than the stored one. Inputs are snake_case JSON objects
-- already validated by the Edge Function (_shared/projects_validation.ts).
-- prompt_key and kind identify the fact and are never changed by an update.
-- ---------------------------------------------------------------------------

create or replace function public.upsert_plan_prompt(p_item jsonb)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_row public.plan_prompts;
  v_applied boolean := false;
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;

  insert into public.plan_prompts as p (
    user_id, id, prompt_key, kind, project_id, goal_id, choice, fresh_start_on,
    created_at, updated_at, deleted_at
  ) values (
    auth.uid(),
    (p_item ->> 'id')::uuid,
    p_item ->> 'prompt_key',
    p_item ->> 'kind',
    (p_item ->> 'project_id')::uuid,
    (p_item ->> 'goal_id')::uuid,
    p_item ->> 'choice',
    (p_item ->> 'fresh_start_on')::date,
    (p_item ->> 'created_at')::timestamptz,
    (p_item ->> 'updated_at')::timestamptz,
    (p_item ->> 'deleted_at')::timestamptz
  )
  on conflict on constraint plan_prompts_pkey do update set
    project_id = excluded.project_id,
    goal_id = excluded.goal_id,
    choice = excluded.choice,
    fresh_start_on = excluded.fresh_start_on,
    created_at = excluded.created_at,
    updated_at = excluded.updated_at,
    deleted_at = excluded.deleted_at
  where p.updated_at < excluded.updated_at
    and p.prompt_key = excluded.prompt_key
    and p.kind = excluded.kind
  returning * into v_row;

  if found then
    v_applied := true;
  else
    select * into v_row from public.plan_prompts
    where user_id = auth.uid() and id = (p_item ->> 'id')::uuid;
  end if;

  return jsonb_build_object('applied', v_applied, 'item', to_jsonb(v_row));
end;
$$;

create or replace function public.upsert_plan_prompts(p_items jsonb)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_item jsonb;
  v_results jsonb := '[]'::jsonb;
begin
  for v_item in select value from jsonb_array_elements(p_items) loop
    v_results := v_results || jsonb_build_array(
      jsonb_build_object('id', v_item ->> 'id') || public.upsert_plan_prompt(v_item)
    );
  end loop;
  return v_results;
end;
$$;

create or replace function public.soft_delete_plan_prompt(p_id uuid, p_updated_at timestamptz default null)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_row public.plan_prompts;
  v_at timestamptz := coalesce(p_updated_at, now());
begin
  update public.plan_prompts p
     set deleted_at = v_at, updated_at = v_at
   where p.user_id = auth.uid() and p.id = p_id and p.updated_at < v_at
  returning * into v_row;

  if found then
    return jsonb_build_object('applied', true, 'item', to_jsonb(v_row));
  end if;

  select * into v_row from public.plan_prompts where user_id = auth.uid() and id = p_id;
  if not found then
    return null;
  end if;
  return jsonb_build_object('applied', false, 'item', to_jsonb(v_row));
end;
$$;

create or replace function public.pull_plan_prompts(p_since timestamptz default null)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'items', coalesce((
      select jsonb_agg(to_jsonb(p) order by p.server_updated_at, p.id)
      from public.plan_prompts p
      where p.user_id = auth.uid()
        and (p_since is null or p.server_updated_at > p_since)
    ), '[]'::jsonb),
    'server_time', public.sync_cursor_now()
  );
$$;

-- ---------------------------------------------------------------------------
-- Permissions: only signed-in users may call these.
-- ---------------------------------------------------------------------------

revoke all on function public.upsert_plan_prompt(jsonb) from public, anon;
revoke all on function public.upsert_plan_prompts(jsonb) from public, anon;
revoke all on function public.soft_delete_plan_prompt(uuid, timestamptz) from public, anon;
revoke all on function public.pull_plan_prompts(timestamptz) from public, anon;

grant execute on function public.upsert_plan_prompt(jsonb) to authenticated;
grant execute on function public.upsert_plan_prompts(jsonb) to authenticated;
grant execute on function public.soft_delete_plan_prompt(uuid, timestamptz) to authenticated;
grant execute on function public.pull_plan_prompts(timestamptz) to authenticated;
