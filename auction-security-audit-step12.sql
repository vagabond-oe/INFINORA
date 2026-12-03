-- ARITHMOS STEP 12 — SECURITY AUDIT LOG
-- Run after the Step 10–11 migration and all earlier auction migrations.
-- Auction-only objects. Does not alter profiles, student portal tables, orders, chats or passwords.

CREATE TABLE IF NOT EXISTS public.auction_security_audit (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  table_name TEXT NOT NULL,
  action TEXT NOT NULL CHECK (action IN ('INSERT','UPDATE','DELETE')),
  row_key TEXT,
  actor_id UUID,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  old_data JSONB,
  new_data JSONB
);
CREATE INDEX IF NOT EXISTS auction_security_audit_time_idx
  ON public.auction_security_audit (occurred_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS auction_security_audit_table_action_idx
  ON public.auction_security_audit (table_name, action, occurred_at DESC);
ALTER TABLE public.auction_security_audit ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.auction_security_audit FROM PUBLIC, anon, authenticated;

-- Generic trigger: records who changed an auction-related row and the before/after values.
CREATE OR REPLACE FUNCTION public.auction_capture_security_audit()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_old JSONB;
  v_new JSONB;
  v_row JSONB;
  v_key TEXT;
BEGIN
  IF TG_OP IN ('UPDATE','DELETE') THEN v_old := to_jsonb(OLD); END IF;
  IF TG_OP IN ('INSERT','UPDATE') THEN v_new := to_jsonb(NEW); END IF;
  v_row := COALESCE(v_new, v_old);
  v_key := COALESCE(
    v_row->>'id', v_row->>'lot_id', v_row->>'user_id', v_row->>'house',
    v_row->>'role', 'unknown'
  );
  INSERT INTO public.auction_security_audit(table_name, action, row_key, actor_id, old_data, new_data)
  VALUES (TG_TABLE_NAME, TG_OP, v_key, auth.uid(), v_old, v_new);
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

-- Recreate only these auction audit triggers; no application data is deleted.
DROP TRIGGER IF EXISTS auction_audit_lots ON public.auction_lots;
CREATE TRIGGER auction_audit_lots AFTER INSERT OR UPDATE OR DELETE ON public.auction_lots
FOR EACH ROW EXECUTE FUNCTION public.auction_capture_security_audit();

DROP TRIGGER IF EXISTS auction_audit_bids ON public.auction_bids;
CREATE TRIGGER auction_audit_bids AFTER INSERT OR UPDATE OR DELETE ON public.auction_bids
FOR EACH ROW EXECUTE FUNCTION public.auction_capture_security_audit();

DROP TRIGGER IF EXISTS auction_audit_wallets ON public.auction_house_wallets;
CREATE TRIGGER auction_audit_wallets AFTER INSERT OR UPDATE OR DELETE ON public.auction_house_wallets
FOR EACH ROW EXECUTE FUNCTION public.auction_capture_security_audit();

DROP TRIGGER IF EXISTS auction_audit_wallet_transactions ON public.auction_wallet_transactions;
CREATE TRIGGER auction_audit_wallet_transactions AFTER INSERT OR UPDATE OR DELETE ON public.auction_wallet_transactions
FOR EACH ROW EXECUTE FUNCTION public.auction_capture_security_audit();

DROP TRIGGER IF EXISTS auction_audit_purchases ON public.auction_house_purchases;
CREATE TRIGGER auction_audit_purchases AFTER INSERT OR UPDATE OR DELETE ON public.auction_house_purchases
FOR EACH ROW EXECUTE FUNCTION public.auction_capture_security_audit();

DROP TRIGGER IF EXISTS auction_audit_house_accounts ON public.auction_house_accounts;
CREATE TRIGGER auction_audit_house_accounts AFTER INSERT OR UPDATE OR DELETE ON public.auction_house_accounts
FOR EACH ROW EXECUTE FUNCTION public.auction_capture_security_audit();

DROP TRIGGER IF EXISTS auction_audit_admin_roles ON public.admin_roles;
CREATE TRIGGER auction_audit_admin_roles AFTER INSERT OR UPDATE OR DELETE ON public.admin_roles
FOR EACH ROW EXECUTE FUNCTION public.auction_capture_security_audit();

-- Only active administrators can retrieve audit records. House accounts cannot call this successfully.
CREATE OR REPLACE FUNCTION public.auction_admin_get_audit_log(p_limit INTEGER DEFAULT 100)
RETURNS TABLE (
  id BIGINT,
  table_name TEXT,
  action TEXT,
  row_key TEXT,
  actor_id UUID,
  occurred_at TIMESTAMPTZ,
  old_data JSONB,
  new_data JSONB
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  RETURN QUERY
  SELECT a.id, a.table_name, a.action, a.row_key, a.actor_id, a.occurred_at, a.old_data, a.new_data
  FROM public.auction_security_audit a
  ORDER BY a.occurred_at DESC, a.id DESC
  LIMIT GREATEST(1, LEAST(COALESCE(p_limit,100),500));
END;
$$;

REVOKE ALL ON FUNCTION public.auction_capture_security_audit() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.auction_admin_get_audit_log(INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.auction_admin_get_audit_log(INTEGER) TO authenticated;

SELECT 'Step 12 audit triggers and admin-only audit RPC installed' AS status;
