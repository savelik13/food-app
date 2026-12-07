-- Tracks what the app spends on AI. Run after setup.sql. Safe to run more than once.
-- Anthropic has no way to look up the real balance, so "left" is the last known balance minus what this app spent since.
create table if not exists private.ai_usage (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  kind text not null,
  cost numeric not null check (cost >= 0 and cost < 5)
);
create table if not exists private.ai_credit (
  id int primary key default 1 check (id = 1),
  amount numeric not null,
  since timestamptz not null default now()
);
insert into private.ai_credit (id, amount) values (1, 4.94) on conflict do nothing;
alter table private.ai_usage enable row level security;
alter table private.ai_credit enable row level security;

-- Returns the estimated balance; with p_set, first replaces it with the real one from the Claude Console.
create or replace function public.food_credit(p_code text, p_set numeric default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_left numeric; v_since timestamptz;
begin
  if not exists (select 1 from private.household where code = p_code) then
    raise exception 'wrong household code' using errcode = '28000';
  end if;
  if p_set is not null then
    update private.ai_credit set amount = p_set, since = now() where id = 1;
  end if;
  select c.amount - coalesce((select sum(u.cost) from private.ai_usage u where u.at > c.since), 0), c.since
    into v_left, v_since from private.ai_credit c;
  return (select jsonb_build_object(
    'left', round(v_left, 2),
    'since', v_since,
    'week_cost', round(coalesce(sum(cost) filter (where at > now() - interval '7 days'), 0), 2),
    'week_calls', count(*) filter (where at > now() - interval '7 days'),
    'day_cost', coalesce(sum(cost) filter (where at > now() - interval '24 hours'), 0))
    from private.ai_usage);
end $$;

create or replace function public.food_ai_log(p_code text, p_kind text, p_cost numeric)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from private.household where code = p_code) then
    raise exception 'wrong household code' using errcode = '28000';
  end if;
  insert into private.ai_usage (kind, cost) values (left(p_kind, 20), p_cost);
end $$;

revoke all on function public.food_credit(text, numeric) from public;
revoke all on function public.food_ai_log(text, text, numeric) from public;
grant execute on function public.food_credit(text, numeric) to anon, authenticated;
grant execute on function public.food_ai_log(text, text, numeric) to anon, authenticated;
notify pgrst, 'reload schema';
