-- ARITHMOS STEP 3.2 — HOUSE AUTHENTICATION + LIVE HOUSE BIDDING
-- Run AFTER auction-management.sql and auction-console-step3-1.sql.
-- Create each house operator in Supabase Auth first, then map their Auth UID below.

ALTER TABLE public.auction_lots ADD COLUMN IF NOT EXISTS image_url TEXT;
ALTER TABLE public.auction_lots ADD COLUMN IF NOT EXISTS winning_house TEXT;

CREATE TABLE IF NOT EXISTS public.auction_house_accounts (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  house TEXT NOT NULL UNIQUE CHECK (house IN (
    'House I','House II','House III','House IV','House V',
    'House VI','House VII','House VIII','House IX','House X'
  )),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.auction_house_accounts ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "House operators can view own assignment" ON public.auction_house_accounts;
CREATE POLICY "House operators can view own assignment" ON public.auction_house_accounts
  FOR SELECT TO authenticated USING (user_id = auth.uid());
REVOKE ALL ON public.auction_house_accounts FROM anon, authenticated;
GRANT SELECT ON public.auction_house_accounts TO authenticated;

CREATE OR REPLACE FUNCTION public.auction_get_my_house()
RETURNS TEXT LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_house TEXT;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Sign in required'; END IF;
  SELECT house INTO v_house FROM public.auction_house_accounts
   WHERE user_id = auth.uid() AND is_active = TRUE;
  IF v_house IS NULL THEN RAISE EXCEPTION 'This account is not assigned to an active house'; END IF;
  RETURN v_house;
END; $$;

CREATE OR REPLACE FUNCTION public.auction_place_house_bid(p_lot_id UUID, p_amount NUMERIC)
RETURNS BIGINT LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_house TEXT; v_lot public.auction_lots%ROWTYPE; v_high NUMERIC; v_min NUMERIC; v_bid_id BIGINT;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Sign in before bidding'; END IF;
  SELECT house INTO v_house FROM public.auction_house_accounts
   WHERE user_id = auth.uid() AND is_active = TRUE;
  IF v_house IS NULL THEN RAISE EXCEPTION 'Active house operator account required'; END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN RAISE EXCEPTION 'Enter a valid bid amount'; END IF;

  -- Serializes all manual and digital bids for this lot.
  SELECT * INTO v_lot FROM public.auction_lots WHERE id = p_lot_id FOR UPDATE;
  IF NOT FOUND OR v_lot.status <> 'open' THEN RAISE EXCEPTION 'This auction is not open'; END IF;
  SELECT MAX(amount) INTO v_high FROM public.auction_bids WHERE lot_id = p_lot_id;
  v_min := CASE WHEN v_high IS NULL THEN v_lot.base_price ELSE v_high + v_lot.min_increment END;
  IF p_amount < v_min THEN RAISE EXCEPTION 'Minimum accepted bid is %', v_min; END IF;

  INSERT INTO public.auction_bids(lot_id,bidder_id,house,amount,source,entered_by)
  VALUES(p_lot_id,NULL,v_house,p_amount,'digital',auth.uid()) RETURNING id INTO v_bid_id;
  RETURN v_bid_id;
END; $$;

-- Make awarding work for both profile-linked bids and house-terminal bids.
CREATE OR REPLACE FUNCTION public.auction_award_lot(p_lot_id UUID)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_bid public.auction_bids%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  PERFORM 1 FROM public.auction_lots WHERE id=p_lot_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Auction lot not found'; END IF;
  SELECT * INTO v_bid FROM public.auction_bids
   WHERE lot_id=p_lot_id ORDER BY amount DESC, created_at ASC, id ASC LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'No bids have been placed for this lot'; END IF;
  UPDATE public.auction_lots
   SET status='awarded', winner_id=v_bid.bidder_id, winning_house=v_bid.house,
       winning_amount=v_bid.amount, awarded_at=now(), updated_at=now()
   WHERE id=p_lot_id AND status IN ('open','paused','closed');
  IF NOT FOUND THEN RAISE EXCEPTION 'Lot must be open, paused or closed before awarding'; END IF;
END; $$;

REVOKE ALL ON FUNCTION public.auction_get_my_house() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.auction_place_house_bid(UUID,NUMERIC) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.auction_award_lot(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.auction_get_my_house() TO authenticated;
GRANT EXECUTE ON FUNCTION public.auction_place_house_bid(UUID,NUMERIC) TO authenticated;
GRANT EXECUTE ON FUNCTION public.auction_award_lot(UUID) TO authenticated;

-- HOUSE ACCOUNT ASSIGNMENT TEMPLATE (run after creating Auth users):
-- INSERT INTO public.auction_house_accounts(user_id, house)
-- VALUES ('AUTH-USER-UUID-HERE', 'House I');
-- Repeat once for each house account, using House II ... House X.
-- Each house label can be assigned to only one active station account at a time.

SELECT house, is_active, user_id FROM public.auction_house_accounts ORDER BY house;
