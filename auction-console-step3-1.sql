-- ARITHMOS STEP 3.1: MANUAL OPERATOR BID ENTRY + 10 HOUSE SUPPORT
-- Run after the existing auction-management.sql has succeeded.
-- House labels match the current portal convention: House I ... House X.

ALTER TABLE public.auction_bids
  ALTER COLUMN bidder_id DROP NOT NULL;

ALTER TABLE public.auction_bids
  ADD COLUMN IF NOT EXISTS source TEXT NOT NULL DEFAULT 'digital'
    CHECK (source IN ('manual','digital'));

ALTER TABLE public.auction_bids
  ADD COLUMN IF NOT EXISTS entered_by UUID REFERENCES auth.users(id);

-- Verbal bids entered by a Senior Admin are recorded in the same bid ledger.
CREATE OR REPLACE FUNCTION public.auction_record_manual_bid(
  p_lot_id UUID,
  p_house TEXT,
  p_amount NUMERIC
)
RETURNS BIGINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_lot public.auction_lots%ROWTYPE;
  v_high NUMERIC;
  v_minimum NUMERIC;
  v_bid_id BIGINT;
  v_house TEXT;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Active administrator access required';
  END IF;

  v_house := TRIM(COALESCE(p_house, ''));
  IF v_house NOT IN (
    'House I','House II','House III','House IV','House V',
    'House VI','House VII','House VIII','House IX','House X'
  ) THEN
    RAISE EXCEPTION 'Select a valid house (I to X)';
  END IF;

  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Bid amount must be greater than zero';
  END IF;

  SELECT * INTO v_lot
  FROM public.auction_lots
  WHERE id = p_lot_id
  FOR UPDATE;

  IF NOT FOUND OR v_lot.status <> 'open' THEN
    RAISE EXCEPTION 'This auction lot is not open';
  END IF;

  SELECT MAX(amount) INTO v_high
  FROM public.auction_bids
  WHERE lot_id = p_lot_id;

  IF v_high IS NULL THEN
    v_minimum := v_lot.base_price;
  ELSE
    v_minimum := v_high + v_lot.min_increment;
  END IF;

  IF p_amount < v_minimum THEN
    RAISE EXCEPTION 'Minimum accepted bid is %', v_minimum;
  END IF;

  INSERT INTO public.auction_bids
    (lot_id, bidder_id, house, amount, source, entered_by)
  VALUES
    (p_lot_id, NULL, v_house, p_amount, 'manual', auth.uid())
  RETURNING id INTO v_bid_id;

  RETURN v_bid_id;
END;
$$;

REVOKE ALL ON FUNCTION public.auction_record_manual_bid(UUID,TEXT,NUMERIC) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.auction_record_manual_bid(UUID,TEXT,NUMERIC) TO authenticated;

-- Verify migration and current counts.
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'auction_bids'
  AND column_name IN ('bidder_id','source','entered_by')
ORDER BY column_name;
