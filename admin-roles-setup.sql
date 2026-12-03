-- ARITHMOS ROLE-BASED ADMIN ACCESS
-- Run this AFTER admin-setup.sql in the existing Supabase project.
-- Roles: super_admin (complete control) and senior_admin (auction + scores).
-- IMPORTANT: Replace the UUID below with YOUR Auth user UUID before running
-- the final INSERT. Never share a service_role key or use a student UID here.

create table if not exists public.admin_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('super_admin','senior_admin')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.admin_roles enable row level security;
-- No direct table policies: role changes are performed only by protected functions.

create or replace function public.get_my_admin_role()
returns text language sql stable security definer set search_path = public as $$
  select role from public.admin_roles
  where user_id = auth.uid() and is_active = true
  limit 1;
$$;

create or replace function public.is_active_admin(p_user_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.admin_roles
    where user_id = p_user_id and is_active = true
      and role in ('super_admin','senior_admin')
  );
$$;

create or replace function public.is_super_admin(p_user_id uuid default auth.uid())
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admin_roles
    where user_id = p_user_id and is_active = true and role = 'super_admin');
$$;

create or replace function public.super_admin_set_role(p_target_user_id uuid, p_role text, p_active boolean default true)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or not public.is_super_admin(auth.uid()) then
    raise exception 'Only the Super Admin can manage administrator access';
  end if;
  if p_role not in ('super_admin','senior_admin') then raise exception 'Invalid administrator role'; end if;
  if p_target_user_id = auth.uid() and (p_role <> 'super_admin' or p_active = false) then
    raise exception 'You cannot remove or downgrade your own Super Admin access';
  end if;
  insert into public.admin_roles(user_id,role,is_active,updated_at)
  values(p_target_user_id,p_role,p_active,now())
  on conflict(user_id) do update set role=excluded.role,is_active=excluded.is_active,updated_at=now();
end;
$$;

revoke all on function public.get_my_admin_role() from public;
revoke all on function public.is_active_admin(uuid) from public;
revoke all on function public.is_super_admin(uuid) from public;
revoke all on function public.super_admin_set_role(uuid,text,boolean) from public;
grant execute on function public.get_my_admin_role() to authenticated;
grant execute on function public.is_active_admin(uuid) to authenticated;
grant execute on function public.is_super_admin(uuid) to authenticated;
grant execute on function public.super_admin_set_role(uuid,text,boolean) to authenticated;

-- Seed the first Super Admin manually after replacing the UUID.
-- insert into public.admin_roles(user_id, role, is_active)
-- values ('REPLACE-WITH-YOUR-SUPABASE-AUTH-USER-UUID', 'super_admin', true)
-- on conflict (user_id) do update set role='super_admin', is_active=true;

-- Restrict chat announcements to Super Admin; normal student chat remains available.
drop policy if exists "chat: admins post system" on public.chat_messages;
create policy "chat: super admins post system" on public.chat_messages
for insert to authenticated
with check (is_system = true and public.is_super_admin(auth.uid()));

-- Existing auction_live admin write policy now accepts both Super Admin and Senior Admin
-- through the updated is_active_admin(uuid) function.
