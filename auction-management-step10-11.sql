-- ARITHMOS Steps 10 + 11: house/admin account management and auction analytics
-- Run after all previous ARITHMOS auction migrations, including Steps 6-7 and 8-9.
-- Auction-only objects. Does not modify profiles, student portal tables, orders, or chats.

-- Step 10: Super Admin-only house operator account directory.
-- auction_house_accounts is created by auction-house-station-step3-2.sql.
CREATE OR REPLACE FUNCTION public.super_admin_list_house_accounts()
RETURNS TABLE(user_id uuid, email text, house text, is_active boolean, created_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, auth AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_super_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Only the Super Admin can manage house operator accounts';
  END IF;
  RETURN QUERY
  SELECT h.user_id, u.email::text, h.house, h.is_active, h.created_at
  FROM public.auction_house_accounts h
  LEFT JOIN auth.users u ON u.id=h.user_id
  ORDER BY array_position(ARRAY['House I','House II','House III','House IV','House V','House VI','House VII','House VIII','House IX','House X'],h.house);
END; $$;

CREATE OR REPLACE FUNCTION public.super_admin_set_house_account(
  p_user_id uuid, p_house text, p_active boolean DEFAULT true
) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_super_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Only the Super Admin can assign house operator accounts';
  END IF;
  IF p_user_id IS NULL OR NOT EXISTS (SELECT 1 FROM auth.users WHERE id=p_user_id) THEN
    RAISE EXCEPTION 'Enter an existing Supabase Auth user UID';
  END IF;
  IF EXISTS (SELECT 1 FROM public.admin_roles WHERE user_id=p_user_id AND is_active=true) THEN
    RAISE EXCEPTION 'An active administrator account cannot also be a house operator';
  END IF;
  IF p_active THEN
    IF p_house NOT IN ('House I','House II','House III','House IV','House V','House VI','House VII','House VIII','House IX','House X') THEN
      RAISE EXCEPTION 'Choose one of the ten official houses';
    END IF;
    INSERT INTO public.auction_house_accounts(user_id,house,is_active)
    VALUES(p_user_id,p_house,true)
    ON CONFLICT(user_id) DO UPDATE SET house=EXCLUDED.house,is_active=true;
  ELSE
    UPDATE public.auction_house_accounts SET is_active=false WHERE user_id=p_user_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'House operator account not found'; END IF;
  END IF;
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'That house already has an assigned operator account. Deactivate or reassign its current account first.';
END; $$;

-- Step 11: consolidated admin-only auction report payload.
CREATE OR REPLACE FUNCTION public.auction_admin_get_reports()
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE v_result jsonb;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  SELECT jsonb_build_object(
    'generated_at',now(),
    'summary',jsonb_build_object(
      'scientists_total',(SELECT count(*) FROM public.auction_lots),
      'scientists_awarded',(SELECT count(*) FROM public.auction_lots WHERE status='awarded'),
      'total_bids',(SELECT count(*) FROM public.auction_bids),
      'total_spent',COALESCE((SELECT sum(amount) FROM public.auction_house_purchases),0),
      'houses_with_purchases',(SELECT count(DISTINCT house) FROM public.auction_house_purchases)
    ),
    'houses',COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'house',w.house,
        'bid_count',COALESCE(b.bid_count,0),
        'scientists_bid_on',COALESCE(b.scientists_bid_on,0),
        'scientists_won',COALESCE(p.purchase_count,0),
        'total_spent',COALESCE(p.total_spent,0),
        'balance',w.balance
      ) ORDER BY COALESCE(p.purchase_count,0) DESC,COALESCE(p.total_spent,0) DESC,w.house)
      FROM public.auction_house_wallets w
      LEFT JOIN (
        SELECT house,count(*) bid_count,count(DISTINCT lot_id) scientists_bid_on
        FROM public.auction_bids GROUP BY house
      ) b ON b.house=w.house
      LEFT JOIN (
        SELECT house,count(*) purchase_count,sum(amount) total_spent
        FROM public.auction_house_purchases GROUP BY house
      ) p ON p.house=w.house
    ),'[]'::jsonb),
    'scientists',COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'lot_id',l.id,'scientist',l.title,'status',l.status,'base_price',l.base_price,
        'bid_count',COALESCE(b.bid_count,0),'participating_houses',COALESCE(b.house_count,0),
        'highest_bid',COALESCE(b.highest_bid,0),'leading_house',b.leading_house,
        'winning_house',l.winning_house,'winning_amount',l.winning_amount,'awarded_at',l.awarded_at
      ) ORDER BY l.display_order,l.created_at)
      FROM public.auction_lots l
      LEFT JOIN LATERAL (
        SELECT count(*) bid_count,count(DISTINCT house) house_count,max(amount) highest_bid,
          (array_agg(house ORDER BY amount DESC,created_at ASC,id ASC))[1] leading_house
        FROM public.auction_bids WHERE lot_id=l.id
      ) b ON true
    ),'[]'::jsonb),
    'recent_bids',COALESCE((
      SELECT jsonb_agg(jsonb_build_object('scientist',l.title,'house',b.house,'amount',b.amount,'source',b.source,'created_at',b.created_at)
        ORDER BY b.created_at DESC)
      FROM (SELECT * FROM public.auction_bids ORDER BY created_at DESC LIMIT 100) b
      JOIN public.auction_lots l ON l.id=b.lot_id
    ),'[]'::jsonb),
    'purchases',COALESCE((
      SELECT jsonb_agg(jsonb_build_object('scientist',p.lot_title,'house',p.house,'amount',p.amount,'purchased_at',p.purchased_at)
        ORDER BY p.purchased_at DESC)
      FROM public.auction_house_purchases p
    ),'[]'::jsonb)
  ) INTO v_result;
  RETURN v_result;
END; $$;

REVOKE ALL ON FUNCTION public.super_admin_list_house_accounts() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.super_admin_set_house_account(uuid,text,boolean) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.auction_admin_get_reports() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.super_admin_list_house_accounts() TO authenticated;
GRANT EXECUTE ON FUNCTION public.super_admin_set_house_account(uuid,text,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.auction_admin_get_reports() TO authenticated;

SELECT 'Steps 10–11 RPCs installed' AS status;
