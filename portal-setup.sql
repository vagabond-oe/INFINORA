-- =========================================================================
-- KOA PORTAL SETUP  (run ONCE in Supabase > SQL Editor; safe to re-run)
-- Adds: group chat table (realtime) + safe "change my name" function.
-- Requires the existing profiles table and is_active_admin(uuid) function.
-- =========================================================================

-- 1. CHAT -------------------------------------------------------------------
create table if not exists public.chat_messages (
    id           uuid primary key default gen_random_uuid(),
    user_id      uuid references auth.users(id) on delete set null,
    username     text not null,
    display_name text,
    house        text,
    message      text not null check (char_length(message) between 1 and 500),
    is_system    boolean not null default false,   -- true = announcement from the organiser
    created_at   timestamptz not null default now()
);
create index if not exists chat_messages_created_idx on public.chat_messages (created_at);
alter table public.chat_messages enable row level security;

drop policy if exists "chat: logged-in users read"   on public.chat_messages;
drop policy if exists "chat: students post as self"  on public.chat_messages;
drop policy if exists "chat: admins post system"     on public.chat_messages;

create policy "chat: logged-in users read" on public.chat_messages
    for select to authenticated using (true);

create policy "chat: students post as self" on public.chat_messages
    for insert to authenticated
    with check (
        user_id = auth.uid() and is_system = false
        and exists (select 1 from public.profiles p where p.id = auth.uid() and coalesce(p.is_active, true))
    );

create policy "chat: admins post system" on public.chat_messages
    for insert to authenticated
    with check (is_system = true and public.is_active_admin(auth.uid()));

-- live updates
do $$ begin
    alter publication supabase_realtime add table public.chat_messages;
exception when duplicate_object then null; end $$;

-- 2. CHANGE MY NAME ---------------------------------------------------------
-- Students may change ONLY their own display (fictional) name. They cannot
-- edit house, username or active status.
create or replace function public.update_display_name(new_name text)
returns void language plpgsql security definer set search_path = public as $$
begin
    if auth.uid() is null then raise exception 'Not signed in'; end if;
    new_name := btrim(new_name);
    if char_length(new_name) < 2 or char_length(new_name) > 40 then
        raise exception 'Name must be 2-40 characters';
    end if;
    update public.profiles set fictional_name = new_name where id = auth.uid();
end $$;

revoke all on function public.update_display_name(text) from public;
grant execute on function public.update_display_name(text) to authenticated;

-- 3. LIVE AUCTION (Bid & Score page) ------------------------------------------
-- One row (id = 1) holds the lot currently being auctioned. Update it from the
-- Supabase Table Editor (or SQL) and every student's screen updates live.
-- scientist_id must match an id in portal-data.js (e.g. 'euclid').
create table if not exists public.auction_live (
    id            int primary key default 1 check (id = 1),
    scientist_id  text not null,
    lot           int,
    base_price    bigint not null,           -- rupees
    current_bid   bigint not null,           -- rupees
    leading_house text,
    bid_count     int not null default 0,
    updated_at    timestamptz not null default now()
);
alter table public.auction_live enable row level security;
drop policy if exists "live: logged-in read"  on public.auction_live;
drop policy if exists "live: admin write"     on public.auction_live;
create policy "live: logged-in read" on public.auction_live for select to authenticated using (true);
create policy "live: admin write" on public.auction_live for all to authenticated
    using (public.is_active_admin(auth.uid())) with check (public.is_active_admin(auth.uid()));
insert into public.auction_live (id, scientist_id, lot, base_price, current_bid)
    values (1, 'euclid', 1, 2000000, 2000000) on conflict (id) do nothing;
do $$ begin
    alter publication supabase_realtime add table public.auction_live;
exception when duplicate_object then null; end $$;

-- 4. ONE-TIME STANDINGS UNLOCK ---------------------------------------------------
-- Each house may unlock "House Standings" + "Auction Ledger" ONCE in the whole
-- game; the page shows them for 5 minutes. Students have no direct table access,
-- only these two functions. To give a house a new chance, delete its row:
--   delete from public.standings_unlocks where house = 'House III';
create table if not exists public.standings_unlocks (
    house       text primary key,
    user_id     uuid references auth.users(id) on delete set null,
    unlocked_at timestamptz not null default now()
);
alter table public.standings_unlocks enable row level security;   -- no policies = no direct access

create or replace function public.standings_unlock_status()
returns table (unlocked_at timestamptz, server_now timestamptz)
language sql security definer set search_path = public as $$
    select u.unlocked_at, now() from public.standings_unlocks u
    join public.profiles p on p.house = u.house where p.id = auth.uid();
$$;

create or replace function public.standings_unlock_claim()
returns table (unlocked_at timestamptz, server_now timestamptz)
language plpgsql security definer set search_path = public as $$
declare h text;
begin
    select house into h from public.profiles where id = auth.uid() and coalesce(is_active, true);
    if h is null then raise exception 'No active profile'; end if;
    insert into public.standings_unlocks (house, user_id) values (h, auth.uid()) on conflict (house) do nothing;
    return query select u.unlocked_at, now() from public.standings_unlocks u where u.house = h;
end $$;

revoke all on function public.standings_unlock_status() from public;
revoke all on function public.standings_unlock_claim() from public;
grant execute on function public.standings_unlock_status() to authenticated;
grant execute on function public.standings_unlock_claim() to authenticated;
