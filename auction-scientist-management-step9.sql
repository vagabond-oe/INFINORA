-- ARITHMOS Step 8 + Step 9: display metadata and scientist lot management
-- Run after auction-management.sql, auction-console-step3-1.sql,
-- auction-house-station-step3-2.sql (for the bid RPC), and Step 6-7 wallet SQL.
-- This migration touches auction tables only; it does not alter student portal tables.

ALTER TABLE public.auction_lots
  ADD COLUMN IF NOT EXISTS image_url TEXT,
  ADD COLUMN IF NOT EXISTS scientist_year TEXT,
  ADD COLUMN IF NOT EXISTS scientist_field TEXT,
  ADD COLUMN IF NOT EXISTS scientist_awards TEXT,
  ADD COLUMN IF NOT EXISTS display_order INTEGER NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS auction_lots_display_order_idx
  ON public.auction_lots(display_order, created_at);

CREATE OR REPLACE FUNCTION public.auction_admin_create_scientist(
  p_title TEXT, p_description TEXT, p_image_url TEXT,
  p_scientist_year TEXT, p_scientist_field TEXT, p_scientist_awards TEXT,
  p_base_price NUMERIC, p_min_increment NUMERIC, p_display_order INTEGER
) RETURNS UUID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_id UUID;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  IF length(trim(coalesce(p_title,''))) < 2 THEN RAISE EXCEPTION 'Enter a scientist name'; END IF;
  IF p_base_price IS NULL OR p_base_price < 0 OR p_min_increment IS NULL OR p_min_increment <= 0 THEN
    RAISE EXCEPTION 'Enter a valid base price and minimum increment';
  END IF;
  INSERT INTO public.auction_lots(
    title,description,image_url,scientist_year,scientist_field,scientist_awards,
    base_price,min_increment,display_order,created_by
  ) VALUES (
    trim(p_title),nullif(trim(coalesce(p_description,'')),''),nullif(trim(coalesce(p_image_url,'')),''),
    nullif(trim(coalesce(p_scientist_year,'')),''),nullif(trim(coalesce(p_scientist_field,'')),''),
    nullif(trim(coalesce(p_scientist_awards,'')),''),p_base_price,p_min_increment,coalesce(p_display_order,0),auth.uid()
  ) RETURNING id INTO v_id;
  RETURN v_id;
END; $$;

CREATE OR REPLACE FUNCTION public.auction_admin_update_scientist(
  p_id UUID, p_title TEXT, p_description TEXT, p_image_url TEXT,
  p_scientist_year TEXT, p_scientist_field TEXT, p_scientist_awards TEXT,
  p_base_price NUMERIC, p_min_increment NUMERIC, p_display_order INTEGER
) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  IF length(trim(coalesce(p_title,''))) < 2 OR p_base_price IS NULL OR p_base_price < 0
     OR p_min_increment IS NULL OR p_min_increment <= 0 THEN
    RAISE EXCEPTION 'Enter a valid name, base price and minimum increment';
  END IF;
  UPDATE public.auction_lots SET
    title=trim(p_title), description=nullif(trim(coalesce(p_description,'')),''),
    image_url=nullif(trim(coalesce(p_image_url,'')),''),
    scientist_year=nullif(trim(coalesce(p_scientist_year,'')),''),
    scientist_field=nullif(trim(coalesce(p_scientist_field,'')),''),
    scientist_awards=nullif(trim(coalesce(p_scientist_awards,'')),''),
    base_price=p_base_price,min_increment=p_min_increment,
    display_order=coalesce(p_display_order,0),updated_at=now()
  WHERE id=p_id AND status='draft';
  IF NOT FOUND THEN RAISE EXCEPTION 'Only draft scientists can be edited. Once a lot is opened, its details are locked.'; END IF;
END; $$;

CREATE OR REPLACE FUNCTION public.auction_admin_delete_scientist(p_id UUID)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  DELETE FROM public.auction_lots l
  WHERE l.id=p_id AND l.status='draft'
    AND NOT EXISTS (SELECT 1 FROM public.auction_bids b WHERE b.lot_id=l.id)
    AND NOT EXISTS (SELECT 1 FROM public.auction_house_purchases p WHERE p.lot_id=l.id);
  IF NOT FOUND THEN RAISE EXCEPTION 'Only an unbid draft scientist can be deleted'; END IF;
END; $$;

REVOKE ALL ON FUNCTION public.auction_admin_create_scientist(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,NUMERIC,NUMERIC,INTEGER) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.auction_admin_update_scientist(UUID,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,NUMERIC,NUMERIC,INTEGER) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.auction_admin_delete_scientist(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.auction_admin_create_scientist(TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,NUMERIC,NUMERIC,INTEGER) TO authenticated;
GRANT EXECUTE ON FUNCTION public.auction_admin_update_scientist(UUID,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,NUMERIC,NUMERIC,INTEGER) TO authenticated;
GRANT EXECUTE ON FUNCTION public.auction_admin_delete_scientist(UUID) TO authenticated;

-- Add lot metadata to realtime publication for the presentation screen.
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname='supabase_realtime') THEN
    BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.auction_lots; EXCEPTION WHEN duplicate_object THEN NULL; END;
    BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.auction_bids; EXCEPTION WHEN duplicate_object THEN NULL; END;
  END IF;
END $$;

SELECT id,title,status,base_price,image_url,scientist_year,scientist_field,display_order
FROM public.auction_lots ORDER BY display_order,created_at;
