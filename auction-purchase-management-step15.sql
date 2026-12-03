-- ARITHMOS STEP 15: Admin-only Auction Purchase Management
-- Run against project nkzugejrtclmnzxndwrl after the existing auction wallet/purchase tables exist.
-- Read-only reporting RPC; it does not create, edit, delete, or alter purchase records.

CREATE OR REPLACE FUNCTION public.auction_admin_get_purchase_management(p_limit integer DEFAULT 200)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE v_result jsonb;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;

  SELECT jsonb_build_object(
    'generated_at', now(),
    'summary', jsonb_build_object(
      'purchase_count', (SELECT count(*) FROM public.auction_house_purchases),
      'total_spent', COALESCE((SELECT sum(amount) FROM public.auction_house_purchases), 0),
      'houses_with_purchases', (SELECT count(DISTINCT house) FROM public.auction_house_purchases),
      'wallet_transactions', (SELECT count(*) FROM public.auction_wallet_transactions WHERE transaction_type = 'scientist_purchase')
    ),
    'purchases', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', p.id, 'lot_id', p.lot_id, 'scientist', p.lot_title, 'house', p.house,
        'amount', p.amount, 'purchased_at', p.purchased_at, 'awarded_by', p.awarded_by,
        'lot_status', l.status
      ) ORDER BY p.purchased_at DESC)
      FROM (
        SELECT * FROM public.auction_house_purchases
        ORDER BY purchased_at DESC
        LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 200), 500))
      ) p
      LEFT JOIN public.auction_lots l ON l.id = p.lot_id
    ), '[]'::jsonb),
    'wallets', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'house', w.house, 'opening_balance', w.opening_balance, 'balance', w.balance,
        'spent', COALESCE(x.spent, 0), 'purchase_count', COALESCE(x.purchase_count, 0)
      ) ORDER BY w.house)
      FROM public.auction_house_wallets w
      LEFT JOIN (
        SELECT house, sum(amount) AS spent, count(*) AS purchase_count
        FROM public.auction_house_purchases GROUP BY house
      ) x ON x.house = w.house
    ), '[]'::jsonb),
    'transactions', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', t.id, 'house', t.house, 'amount', t.amount,
        'transaction_type', t.transaction_type, 'description', t.description,
        'lot_id', t.lot_id, 'created_by', t.created_by, 'created_at', t.created_at
      ) ORDER BY t.created_at DESC)
      FROM (
        SELECT * FROM public.auction_wallet_transactions
        ORDER BY created_at DESC
        LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 200), 500))
      ) t
    ), '[]'::jsonb)
  ) INTO v_result;

  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.auction_admin_get_purchase_management(integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.auction_admin_get_purchase_management(integer) TO authenticated;

-- Enable live admin refresh for the three wallet/purchase ledger tables.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='auction_house_purchases') THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.auction_house_purchases;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='auction_wallet_transactions') THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.auction_wallet_transactions;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='auction_house_wallets') THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.auction_house_wallets;
    END IF;
  END IF;
END;
$$;
