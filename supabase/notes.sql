-- Comments and photos on shopping list items. Run after setup.sql. Safe to run more than once.
begin;
alter table private.items drop constraint if exists items_kind_check;
alter table private.items add constraint items_kind_check
  check (kind in ('recipe', 'week', 'list', 'setting', 'note'));

create table if not exists private.photos (
  id text primary key,
  data text not null check (length(data) < 1500000),
  at timestamptz not null default now()
);
alter table private.photos enable row level security;

-- Older copies of the app don't know about notes and would delete them, so food_pull hides them...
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
    from private.items where kind <> 'note');
end $$;

-- ...and current ones use food_pull2.
create or replace function public.food_pull2(p_code text, p_since bigint default 0)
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

-- Saves a photo, and clears out ones whose shopping list item was removed more than a day after they were added.
create or replace function public.food_photo_put(p_code text, p_id text, p_data text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from private.household where code = p_code) then
    raise exception 'wrong household code' using errcode = '28000';
  end if;
  insert into private.photos (id, data) values (p_id, p_data) on conflict (id) do nothing;
  delete from private.photos p where p.at < now() - interval '1 day' and not exists (
    select 1 from private.items n
    join private.items l on l.kind = 'list' and l.id = n.data->>'item' and not l.deleted
    where n.kind = 'note' and n.id = p.id and not n.deleted);
end $$;

create or replace function public.food_photo_get(p_code text, p_id text)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not exists (select 1 from private.household where code = p_code) then
    raise exception 'wrong household code' using errcode = '28000';
  end if;
  return (select to_jsonb(data) from private.photos where id = p_id);
end $$;

revoke all on function public.food_pull2(text, bigint) from public;
revoke all on function public.food_photo_put(text, text, text) from public;
revoke all on function public.food_photo_get(text, text) from public;
grant execute on function public.food_pull2(text, bigint) to anon, authenticated;
grant execute on function public.food_photo_put(text, text, text) to anon, authenticated;
grant execute on function public.food_photo_get(text, text) to anon, authenticated;
commit;
notify pgrst, 'reload schema';
