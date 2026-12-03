-- ARITHMOS / KOA STEP 13 — READ-ONLY INTEGRATION PREFLIGHT
-- Run in Supabase SQL Editor AFTER Steps 3–12 migrations.
-- This script does not insert, update, delete, or alter any data/schema.

-- 1) Required auction objects. Missing objects appear as MISSING.
WITH required_objects(object_name) AS (
  VALUES
    ('auction_lots'), ('auction_bids'), ('auction_house_accounts'),
    ('auction_house_wallets'), ('auction_wallet_transactions'),
    ('auction_house_purchases'), ('auction_security_audit'),
    ('admin_roles'), ('standings_unlocks')
)
SELECT r.object_name,
       CASE WHEN to_regclass('public.' || r.object_name) IS NULL THEN 'MISSING' ELSE 'PRESENT' END AS status
FROM required_objects r
ORDER BY r.object_name;

-- 2) Required RPCs. Missing functions appear as MISSING.
WITH required_functions(function_name) AS (
  VALUES
    ('auction_place_bid'), ('auction_record_manual_bid'),
    ('auction_place_house_bid'), ('auction_get_my_house'),
    ('auction_award_lot'), ('auction_wallet_admin_adjust'),
    ('auction_get_house_dashboard'), ('auction_admin_get_audit_log'),
    ('auction_admin_get_reports'), ('super_admin_list_house_accounts'),
    ('super_admin_set_house_account')
)
SELECT r.function_name,
       CASE WHEN EXISTS (
         SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
         WHERE n.nspname='public' AND p.proname=r.function_name
       ) THEN 'PRESENT' ELSE 'MISSING' END AS status
FROM required_functions r
ORDER BY r.function_name;

-- 3) RLS status on sensitive auction tables.
SELECT c.relname AS table_name,
       c.relrowsecurity AS rls_enabled,
       c.relforcerowsecurity AS force_rls
FROM pg_class c
JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='public'
  AND c.relname IN ('auction_lots','auction_bids','auction_house_accounts',
    'auction_house_wallets','auction_wallet_transactions','auction_house_purchases',
    'auction_security_audit','admin_roles')
ORDER BY c.relname;

-- 4) House-account mapping and wallet setup. This exposes house labels/status only,
-- not passwords, keys, or personal profile data.
SELECT house, is_active
FROM public.auction_house_accounts
ORDER BY house;

SELECT house, opening_balance, balance
FROM public.auction_house_wallets
ORDER BY house;

-- 5) Audit trigger coverage by table/event.
SELECT event_object_table AS table_name, event_manipulation AS event,
       trigger_name
FROM information_schema.triggers
WHERE trigger_schema='public' AND trigger_name LIKE 'auction_audit_%'
ORDER BY event_object_table, event_manipulation;

-- 6) Realtime publication membership for auction tables.
SELECT schemaname, tablename
FROM pg_publication_tables
WHERE pubname='supabase_realtime'
  AND schemaname='public'
  AND tablename IN ('auction_lots','auction_bids','auction_house_wallets','auction_house_purchases')
ORDER BY tablename;

SELECT 'Step 13 read-only preflight completed. Review all result sets; this is not a live bid simulation.' AS status;
