-- ARITHMOS STEP 4: integrated Bid & Score bidding controls
-- Run after auction-management.sql, auction-console-step3-1.sql and auction-house-station-step3-2.sql.
-- This adds a server-validated increment RPC for the existing main-website Bid & Score page.

CREATE OR REPLACE FUNCTION public.auction_place_house_bid_increment(
  p_lot_id UUID,
  p_increment NUMERIC
)
RETURNS BIGINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_house TEXT;
  v_lot public.auction_lots%ROWTYPE;
  v_high NUMERIC;
  v_next NUMERIC;
  v_bid_id BIGINT;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Sign in before bidding';
  END IF;

  SELECT house INTO v_house
  FROM public.auction_house_accounts
  WHERE user_id = auth.uid() AND is_active = TRUE;
  IF v_house IS NULL THEN
    RAISE EXCEPTION 'This account is not assigned to an active house';
  END IF;

  IF p_increment IS NULL OR p_increment <= 0 THEN
    RAISE EXCEPTION 'Enter a valid bid increment';
  END IF;
  IF p_increment NOT IN (500, 1000, 5000, 10000) AND p_increment <= 10000 THEN
    RAISE EXCEPTION 'Choose +500, +1000, +5000, +10000 or a custom increment above 10000';
  END IF;

  -- Serialize all bids on this lot so two houses cannot submit against a stale price.
  SELECT * INTO v_lot
  FROM public.auction_lots
  WHERE id = p_lot_id
  FOR UPDATE;
  IF NOT FOUND OR v_lot.status <> 'open' THEN
    RAISE EXCEPTION 'This auction is not open';
  END IF;

  SELECT MAX(amount) INTO v_high
  FROM public.auction_bids
  WHERE lot_id = p_lot_id;

  v_next := COALESCE(v_high, v_lot.base_price) + p_increment;
  IF v_high IS NOT NULL AND v_next < v_high + v_lot.min_increment THEN
    RAISE EXCEPTION 'The minimum next bid is %', v_high + v_lot.min_increment;
  END IF;

  INSERT INTO public.auction_bids(lot_id, bidder_id, house, amount, source, entered_by)
  VALUES (p_lot_id, NULL, v_house, v_next, 'digital', auth.uid())
  RETURNING id INTO v_bid_id;

  UPDATE public.auction_lots SET updated_at = now() WHERE id = p_lot_id;
  RETURN v_bid_id;
END;
$$;

REVOKE ALL ON FUNCTION public.auction_place_house_bid_increment(UUID, NUMERIC) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.auction_place_house_bid_increment(UUID, NUMERIC) TO authenticated;
