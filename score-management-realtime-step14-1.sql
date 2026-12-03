-- THE KINGDOM OF ARITHMOS · SCORE MANAGEMENT REALTIME
-- Safe to run after score-management-step14.sql in the ARITHMOS project.
-- Adds the score ledger to Supabase Realtime only when the publication exists
-- and the table is not already a member.

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = 'house_score_transactions'
     ) then
    alter publication supabase_realtime add table public.house_score_transactions;
  end if;
end;
$$;
