-- ARITHMOS STEP 3: AUCTION MANAGEMENT
-- Run once in Supabase SQL Editor after the admin role setup.
-- Uses existing public.profiles(id, house, is_active) and public.admin_roles.

create table if not exists public.auction_lots (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  base_price numeric(12,2) not null check (base_price >= 0),
  min_increment numeric(12,2) not null default 1 check (min_increment > 0),
  status text not null default 'draft' check (status in ('draft','open','paused','closed','awarded')),
  winner_id uuid references public.profiles(id),
  winning_amount numeric(12,2),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  awarded_at timestamptz
);

create table if not exists public.auction_bids (
  id bigint generated always as identity primary key,
  lot_id uuid not null references public.auction_lots(id) on delete cascade,
  bidder_id uuid not null references public.profiles(id),
  house text not null,
  amount numeric(12,2) not null check (amount > 0),
  created_at timestamptz not null default now()
);
create index if not exists auction_bids_lot_amount_idx on public.auction_bids(lot_id, amount desc, created_at asc);

alter table public.auction_lots enable row level security;
alter table public.auction_bids enable row level security;

drop policy if exists "Authenticated users can view auction lots" on public.auction_lots;
create policy "Authenticated users can view auction lots" on public.auction_lots
for select to authenticated using (true);
drop policy if exists "Authenticated users can view auction bids" on public.auction_bids;
create policy "Authenticated users can view auction bids" on public.auction_bids
for select to authenticated using (true);

-- Writes are performed only through validated RPC functions.
revoke all on public.auction_lots from anon, authenticated;
revoke all on public.auction_bids from anon, authenticated;
grant select on public.auction_lots to authenticated;
grant select on public.auction_bids to authenticated;

create or replace function public.auction_create_lot(p_title text, p_description text, p_base_price numeric, p_min_increment numeric)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if auth.uid() is null or not public.is_active_admin(auth.uid()) then raise exception 'Administrator access required'; end if;
  if length(trim(coalesce(p_title,''))) < 2 then raise exception 'Enter an auction item title'; end if;
  if p_base_price < 0 or p_min_increment <= 0 then raise exception 'Invalid price or increment'; end if;
  insert into public.auction_lots(title,description,base_price,min_increment,created_by)
  values(trim(p_title),nullif(trim(coalesce(p_description,'')),''),p_base_price,p_min_increment,auth.uid()) returning id into v_id;
  return v_id;
end; $$;

create or replace function public.auction_set_status(p_lot_id uuid, p_status text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or not public.is_active_admin(auth.uid()) then raise exception 'Administrator access required'; end if;
  if p_status not in ('open','paused','closed') then raise exception 'Invalid auction status'; end if;
  update public.auction_lots set status=p_status, updated_at=now()
  where id=p_lot_id and status in ('draft','open','paused','closed');
  if not found then raise exception 'Auction lot not found or already awarded'; end if;
end; $$;

create or replace function public.auction_award_lot(p_lot_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_bid public.auction_bids%rowtype;
begin
  if auth.uid() is null or not public.is_active_admin(auth.uid()) then raise exception 'Administrator access required'; end if;
  select * into v_bid from public.auction_bids where lot_id=p_lot_id order by amount desc, created_at asc limit 1;
  if not found then raise exception 'No bids have been placed for this lot'; end if;
  update public.auction_lots set status='awarded', winner_id=v_bid.bidder_id, winning_amount=v_bid.amount, awarded_at=now(), updated_at=now()
  where id=p_lot_id and status in ('open','paused','closed');
  if not found then raise exception 'Lot must be open, paused or closed before awarding'; end if;
end; $$;

create or replace function public.auction_place_bid(p_lot_id uuid, p_amount numeric)
returns bigint language plpgsql security definer set search_path = public as $$
declare v_lot public.auction_lots%rowtype; v_high numeric; v_house text; v_bid_id bigint;
begin
  if auth.uid() is null then raise exception 'Sign in before bidding'; end if;
  select house into v_house from public.profiles where id=auth.uid() and coalesce(is_active,true)=true;
  if not found then raise exception 'Active student profile required to bid'; end if;
  select * into v_lot from public.auction_lots where id=p_lot_id for update;
  if not found or v_lot.status <> 'open' then raise exception 'This auction is not open'; end if;
  select max(amount) into v_high from public.auction_bids where lot_id=p_lot_id;
  if p_amount < case when v_high is null then v_lot.base_price else v_high + v_lot.min_increment end then
    raise exception 'Bid must be at least the current minimum';
  end if;
  insert into public.auction_bids(lot_id,bidder_id,house,amount) values(p_lot_id,auth.uid(),v_house,p_amount) returning id into v_bid_id;
  return v_bid_id;
end; $$;

revoke all on function public.auction_create_lot(text,text,numeric,numeric) from public;
revoke all on function public.auction_set_status(uuid,text) from public;
revoke all on function public.auction_award_lot(uuid) from public;
revoke all on function public.auction_place_bid(uuid,numeric) from public;
grant execute on function public.auction_create_lot(text,text,numeric,numeric) to authenticated;
grant execute on function public.auction_set_status(uuid,text) to authenticated;
grant execute on function public.auction_award_lot(uuid) to authenticated;
grant execute on function public.auction_place_bid(uuid,numeric) to authenticated;

-- Enable Supabase Realtime for live lot/bid display when publication exists.
do $$ begin
  if exists (select 1 from pg_publication where pubname='supabase_realtime') then
    begin alter publication supabase_realtime add table public.auction_lots; exception when duplicate_object then null; end;
    begin alter publication supabase_realtime add table public.auction_bids; exception when duplicate_object then null; end;
  end if;
end $$;
