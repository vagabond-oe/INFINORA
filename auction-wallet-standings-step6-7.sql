-- ARITHMOS / KOA — STEPS 6 + 7: HOUSE WALLET, PURCHASES & LIVE STANDINGS
-- Run AFTER auction-management.sql, auction-console-step3-1.sql,
-- auction-house-station-step3-2.sql, auction-bid-score-integration-step4.sql,
-- and portal-setup.sql.
-- This migration adds auction-specific tables only. It does not alter student portal tables.

CREATE TABLE IF NOT EXISTS public.auction_house_wallets (
  house TEXT PRIMARY KEY CHECK (house IN (
    'House I','House II','House III','House IV','House V',
    'House VI','House VII','House VIII','House IX','House X'
  )),
  opening_balance NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (opening_balance >= 0),
  balance NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (balance >= 0),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.auction_wallet_transactions (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  house TEXT NOT NULL REFERENCES public.auction_house_wallets(house),
  amount NUMERIC(14,2) NOT NULL CHECK (amount <> 0),
  transaction_type TEXT NOT NULL CHECK (transaction_type IN ('opening_purse','admin_credit','admin_debit','scientist_purchase')),
  description TEXT NOT NULL,
  lot_id UUID REFERENCES public.auction_lots(id),
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.auction_house_purchases (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  lot_id UUID NOT NULL UNIQUE REFERENCES public.auction_lots(id),
  house TEXT NOT NULL REFERENCES public.auction_house_wallets(house),
  lot_title TEXT NOT NULL,
  amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
  purchased_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  awarded_by UUID REFERENCES auth.users(id)
);

-- Create all ten wallet rows with zero balance. The Super Admin assigns the real purse below.
INSERT INTO public.auction_house_wallets(house)
SELECT unnest(ARRAY['House I','House II','House III','House IV','House V','House VI','House VII','House VIII','House IX','House X'])
ON CONFLICT (house) DO NOTHING;

ALTER TABLE public.auction_house_wallets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.auction_wallet_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.auction_house_purchases ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.auction_house_wallets, public.auction_wallet_transactions, public.auction_house_purchases FROM anon, authenticated;

-- Super Admin / Senior Admin can credit or debit a house. Set p_is_opening=true for initial purse.
CREATE OR REPLACE FUNCTION public.auction_wallet_admin_adjust(
  p_house TEXT, p_amount NUMERIC, p_reason TEXT, p_is_opening BOOLEAN DEFAULT FALSE
) RETURNS NUMERIC
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_balance NUMERIC;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  IF p_amount IS NULL OR p_amount = 0 OR length(trim(coalesce(p_reason,''))) < 2 THEN
    RAISE EXCEPTION 'Enter a non-zero amount and a reason';
  END IF;
  INSERT INTO public.auction_house_wallets(house) VALUES (p_house) ON CONFLICT (house) DO NOTHING;
  SELECT balance INTO v_balance FROM public.auction_house_wallets WHERE house=p_house FOR UPDATE;
  IF v_balance + p_amount < 0 THEN RAISE EXCEPTION 'Adjustment would make the wallet negative'; END IF;
  UPDATE public.auction_house_wallets
    SET balance=balance+p_amount,
        opening_balance=opening_balance + CASE WHEN p_is_opening AND p_amount > 0 THEN p_amount ELSE 0 END,
        updated_at=now()
    WHERE house=p_house RETURNING balance INTO v_balance;
  INSERT INTO public.auction_wallet_transactions(house,amount,transaction_type,description,created_by)
  VALUES (p_house,p_amount,CASE WHEN p_is_opening THEN 'opening_purse' WHEN p_amount > 0 THEN 'admin_credit' ELSE 'admin_debit' END,trim(p_reason),auth.uid());
  RETURN v_balance;
END; $$;

-- Replace award RPC so awarding a lot atomically records the purchase and debits the winning house.
CREATE OR REPLACE FUNCTION public.auction_award_lot(p_lot_id UUID)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_lot public.auction_lots%ROWTYPE; v_bid public.auction_bids%ROWTYPE; v_balance NUMERIC;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  SELECT * INTO v_lot FROM public.auction_lots WHERE id=p_lot_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Auction lot not found'; END IF;
  IF v_lot.status='awarded' OR EXISTS (SELECT 1 FROM public.auction_house_purchases WHERE lot_id=p_lot_id) THEN
    RAISE EXCEPTION 'This scientist has already been awarded';
  END IF;
  SELECT * INTO v_bid FROM public.auction_bids
   WHERE lot_id=p_lot_id ORDER BY amount DESC, created_at ASC, id ASC LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'No bids have been placed for this lot'; END IF;
  IF v_bid.house IS NULL THEN RAISE EXCEPTION 'Winning bid has no assigned house'; END IF;
  INSERT INTO public.auction_house_wallets(house) VALUES (v_bid.house) ON CONFLICT (house) DO NOTHING;
  SELECT balance INTO v_balance FROM public.auction_house_wallets WHERE house=v_bid.house FOR UPDATE;
  IF v_balance < v_bid.amount THEN
    RAISE EXCEPTION 'Insufficient wallet balance for %. Required %, available %', v_bid.house, v_bid.amount, v_balance;
  END IF;
  UPDATE public.auction_house_wallets SET balance=balance-v_bid.amount, updated_at=now() WHERE house=v_bid.house;
  INSERT INTO public.auction_wallet_transactions(house,amount,transaction_type,description,lot_id,created_by)
  VALUES (v_bid.house,-v_bid.amount,'scientist_purchase','Purchase: '||v_lot.title,p_lot_id,auth.uid());
  INSERT INTO public.auction_house_purchases(lot_id,house,lot_title,amount,awarded_by)
  VALUES (p_lot_id,v_bid.house,v_lot.title,v_bid.amount,auth.uid());
  UPDATE public.auction_lots SET status='awarded',winner_id=v_bid.bidder_id,winning_house=v_bid.house,
    winning_amount=v_bid.amount,awarded_at=now(),updated_at=now()
  WHERE id=p_lot_id;
END; $$;

-- House dashboard: each operator can read only their own wallet and purchase history.
-- Also returns the public-to-houses standings and purchase ledger while their existing 5-minute
-- standings unlock is active. The current unlock remains one-time per house.
CREATE OR REPLACE FUNCTION public.auction_get_house_dashboard()
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_house TEXT; v_wallet JSONB; v_purchases JSONB; v_standings JSONB; v_ledger JSONB;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Sign in required'; END IF;
  SELECT house INTO v_house FROM public.auction_house_accounts WHERE user_id=auth.uid() AND is_active=TRUE;
  IF v_house IS NULL THEN RAISE EXCEPTION 'Active house operator account required'; END IF;
  SELECT jsonb_build_object(
    'house',w.house,'opening_balance',w.opening_balance,'balance',w.balance,
    'total_spent',COALESCE((SELECT sum(p.amount) FROM public.auction_house_purchases p WHERE p.house=v_house),0),
    'purchase_count',COALESCE((SELECT count(*) FROM public.auction_house_purchases p WHERE p.house=v_house),0)
  ) INTO v_wallet FROM public.auction_house_wallets w WHERE w.house=v_house;
  IF v_wallet IS NULL THEN
    v_wallet=jsonb_build_object('house',v_house,'opening_balance',0,'balance',0,'total_spent',0,'purchase_count',0);
  END IF;
  SELECT COALESCE(jsonb_agg(jsonb_build_object('lot_title',p.lot_title,'amount',p.amount,'purchased_at',p.purchased_at) ORDER BY p.purchased_at DESC),'[]'::jsonb)
    INTO v_purchases FROM public.auction_house_purchases p WHERE p.house=v_house;
  IF EXISTS (SELECT 1 FROM public.standings_unlocks u WHERE u.house=v_house AND u.unlocked_at > now()-interval '5 minutes') THEN
    SELECT COALESCE(jsonb_agg(jsonb_build_object('house',w.house,'balance',w.balance,
      'total_spent',COALESCE(x.spent,0),'purchase_count',COALESCE(x.cnt,0)) ORDER BY w.balance DESC,w.house),'[]'::jsonb)
      INTO v_standings FROM public.auction_house_wallets w
      LEFT JOIN (SELECT house,sum(amount) spent,count(*) cnt FROM public.auction_house_purchases GROUP BY house) x ON x.house=w.house;
    SELECT COALESCE(jsonb_agg(jsonb_build_object('lot_title',p.lot_title,'house',p.house,'amount',p.amount,'purchased_at',p.purchased_at) ORDER BY p.purchased_at DESC),'[]'::jsonb)
      INTO v_ledger FROM public.auction_house_purchases p;
  ELSE
    v_standings='[]'::jsonb; v_ledger='[]'::jsonb;
  END IF;
  RETURN jsonb_build_object('house',v_house,'balance',COALESCE((v_wallet->>'balance')::numeric,0),
    'opening_balance',COALESCE((v_wallet->>'opening_balance')::numeric,0),
    'total_spent',COALESCE((v_wallet->>'total_spent')::numeric,0),
    'purchase_count',COALESCE((v_wallet->>'purchase_count')::integer,0),
    'purchases',v_purchases,'standings',v_standings,'ledger',v_ledger);
END; $$;

REVOKE ALL ON FUNCTION public.auction_wallet_admin_adjust(TEXT,NUMERIC,TEXT,BOOLEAN) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.auction_get_house_dashboard() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.auction_award_lot(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.auction_wallet_admin_adjust(TEXT,NUMERIC,TEXT,BOOLEAN) TO authenticated;
GRANT EXECUTE ON FUNCTION public.auction_get_house_dashboard() TO authenticated;
GRANT EXECUTE ON FUNCTION public.auction_award_lot(UUID) TO authenticated;

-- Realtime updates for the house dashboard after an award or wallet adjustment.
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname='supabase_realtime') THEN
    BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.auction_house_wallets; EXCEPTION WHEN duplicate_object THEN NULL; END;
    BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.auction_house_purchases; EXCEPTION WHEN duplicate_object THEN NULL; END;
  END IF;
END $$;

-- Example opening purse allocation (run only after confirming your actual purse amount):
-- SELECT public.auction_wallet_admin_adjust('House I',10000000,'Opening purse',TRUE);
-- Repeat for House II through House X. This example amount is ₹1 crore; it is NOT applied automatically.

SELECT house, opening_balance, balance FROM public.auction_house_wallets ORDER BY house;
