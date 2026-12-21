-- Projects: sync each project's chosen colour. Apply it after
-- 20261216120000_plan_prompts.sql (the previous migration).
--
-- ADDITIVE and backward compatible:
-- * One NULLABLE column on public.projects. NULL means "no colour chosen":
--   the app derives a colour from the project id (projects created before
--   this change, or by an app version that does not know the colour).
-- * public.upsert_project is replaced (same signature) so it reads the new
--   field. A write that OMITS the "color" key (an older app renaming or
--   archiving a project) keeps the stored colour, so an older device does
--   not wipe the colour another device chose. A write that sends it (even
--   as null) sets it.
-- * upsert_projects (batch) calls upsert_project, pull and soft delete
--   return to_jsonb of the row, which now carries the new column (older
--   apps ignore it). They are unchanged.
--
-- The constraint is NAMED explicitly (projects_color_check), never
-- auto-generated, so no name can clash with an existing one.
--
--   color  bigint  ARGB colour as a 32-bit unsigned integer, the same
--                  encoding as habits.color (0..4294967295).

-- ---------------------------------------------------------------------------
-- Column and check
-- ---------------------------------------------------------------------------

alter table public.projects
  add column color bigint;

alter table public.projects
  add constraint projects_color_check
    check (color is null or (color between 0 and 4294967295));

-- ---------------------------------------------------------------------------
-- LWW upsert, now with the colour. SECURITY INVOKER (RLS applies). Same
-- signature, grants unchanged (create or replace keeps them).
-- ---------------------------------------------------------------------------

create or replace function public.upsert_project(p_item jsonb)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_row public.projects;
  v_applied boolean := false;
  -- An older app omits the key: keep the stored colour then.
  v_has_color boolean := p_item ? 'color';
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;

  insert into public.projects as p (
    user_id, id, name, archived, color, created_at, updated_at, deleted_at
  ) values (
    auth.uid(),
    (p_item ->> 'id')::uuid,
    p_item ->> 'name',
    coalesce((p_item ->> 'archived')::boolean, false),
    (p_item ->> 'color')::bigint,
    (p_item ->> 'created_at')::timestamptz,
    (p_item ->> 'updated_at')::timestamptz,
    (p_item ->> 'deleted_at')::timestamptz
  )
  on conflict (user_id, id) do update set
    name = excluded.name,
    archived = excluded.archived,
    color = case when v_has_color then excluded.color else p.color end,
    created_at = excluded.created_at,
    updated_at = excluded.updated_at,
    deleted_at = excluded.deleted_at
  where p.updated_at < excluded.updated_at
  returning * into v_row;

  if found then
    v_applied := true;
  else
    select * into v_row from public.projects
    where user_id = auth.uid() and id = (p_item ->> 'id')::uuid;
  end if;

  return jsonb_build_object('applied', v_applied, 'item', to_jsonb(v_row));
end;
$$;

revoke all on function public.upsert_project(jsonb) from public, anon;
grant execute on function public.upsert_project(jsonb) to authenticated;
