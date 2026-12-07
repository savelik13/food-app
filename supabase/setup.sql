-- Food app: shared data for one household. Safe to run more than once.
-- The tables are private; the app can only reach them with the household code.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.household (
  id int primary key default 1 check (id = 1),
  code text not null default replace(gen_random_uuid()::text, '-', '')
);
insert into private.household (id) values (1) on conflict do nothing;

create table if not exists private.items (
  kind text not null check (kind in ('recipe', 'week', 'list', 'setting')),
  id text not null,
  data jsonb not null default '{}',
  deleted boolean not null default false,
  rev bigint not null,
  primary key (kind, id)
);
create sequence if not exists private.items_rev;
alter table private.household enable row level security;
alter table private.items enable row level security;

-- Returns everything that changed since the given revision.
create or replace function public.food_pull(p_code text, p_since bigint default 0)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not exists (select 1 from private.household where code = p_code) then
    raise exception 'wrong household code' using errcode = '28000';
  end if;
  return (select jsonb_build_object(
    'rev', coalesce(max(rev), 0),
    'items', coalesce(jsonb_agg(jsonb_build_object(
      'kind', kind, 'id', id, 'data', data, 'deleted', deleted) order by rev)
      filter (where rev > p_since), '[]'::jsonb))
    from private.items);
end $$;

-- Saves a list of changes: [{"kind", "id", "data", "deleted"}].
create or replace function public.food_push(p_code text, p_changes jsonb)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from private.household where code = p_code) then
    raise exception 'wrong household code' using errcode = '28000';
  end if;
  -- One save at a time, so revisions become visible in order.
  perform pg_advisory_xact_lock(731001);
  insert into private.items (kind, id, data, deleted, rev)
  select c->>'kind', c->>'id', coalesce(c->'data', '{}'::jsonb),
         coalesce((c->>'deleted')::boolean, false), nextval('private.items_rev')
  from jsonb_array_elements(p_changes) c
  on conflict (kind, id) do update
    set data = excluded.data, deleted = excluded.deleted, rev = excluded.rev;
end $$;

revoke all on function public.food_pull(text, bigint) from public;
revoke all on function public.food_push(text, jsonb) from public;
grant execute on function public.food_pull(text, bigint) to anon, authenticated;
grant execute on function public.food_push(text, jsonb) to anon, authenticated;

-- This shows your private household code. Keep it.
select code as household_code from private.household;
