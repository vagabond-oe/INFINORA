-- THE KINGDOM OF ARITHMOS · MODULE 14: SCORE MANAGEMENT
-- Run against the ARITHMOS project only.
-- Scores are an append-only ledger: corrections are new positive/negative entries.

create table if not exists public.house_score_transactions (
  id bigint generated always as identity primary key,
  house text not null check (house in ('House I','House II','House III','House IV','House V','House VI','House VII','House VIII','House IX','House X')),
  points integer not null check (points <> 0),
  reason text not null check (char_length(trim(reason)) between 3 and 500),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.house_score_transactions enable row level security;
drop policy if exists "Admins can read house score history" on public.house_score_transactions;
create policy "Admins can read house score history"
on public.house_score_transactions for select to authenticated
using (public.is_active_admin(auth.uid()));
revoke all on public.house_score_transactions from anon, authenticated;
grant select on public.house_score_transactions to authenticated;

create or replace function public.score_admin_adjust(p_house text,p_points integer,p_reason text)
returns bigint language plpgsql security definer set search_path = public as $$
declare v_id bigint;
begin
  if auth.uid() is null or not public.is_active_admin(auth.uid()) then raise exception 'Active administrator access required'; end if;
  if p_house not in ('House I','House II','House III','House IV','House V','House VI','House VII','House VIII','House IX','House X') then raise exception 'Invalid house'; end if;
  if p_points is null or p_points = 0 then raise exception 'Points must be a non-zero whole number'; end if;
  if p_reason is null or char_length(trim(p_reason)) < 3 or char_length(trim(p_reason)) > 500 then raise exception 'Enter a reason between 3 and 500 characters'; end if;
  insert into public.house_score_transactions(house,points,reason,created_by) values(p_house,p_points,trim(p_reason),auth.uid()) returning id into v_id;
  return v_id;
end; $$;

create or replace function public.score_admin_leaderboard()
returns table(house text,score bigint,transaction_count bigint)
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or not public.is_active_admin(auth.uid()) then raise exception 'Active administrator access required'; end if;
  return query
  select h.house,coalesce(sum(t.points),0)::bigint,count(t.id)::bigint
  from unnest(array['House I','House II','House III','House IV','House V','House VI','House VII','House VIII','House IX','House X']) as h(house)
  left join public.house_score_transactions t on t.house=h.house
  group by h.house order by coalesce(sum(t.points),0) desc,h.house asc;
end; $$;

revoke all on function public.score_admin_adjust(text,integer,text) from public;
revoke all on function public.score_admin_leaderboard() from public;
grant execute on function public.score_admin_adjust(text,integer,text) to authenticated;
grant execute on function public.score_admin_leaderboard() to authenticated;
