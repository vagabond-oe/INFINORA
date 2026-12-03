-- ARITHMOS: Super Admin-only administrator directory RPC
-- Run AFTER admin-roles-setup.sql has succeeded.
-- Does not create Auth users or change student portal tables.

CREATE OR REPLACE FUNCTION public.super_admin_list_roles()
RETURNS TABLE (
  user_id uuid,
  email text,
  role text,
  is_active boolean,
  created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_super_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Only the Super Admin can view administrator accounts';
  END IF;

  RETURN QUERY
  SELECT ar.user_id, au.email::text, ar.role, ar.is_active, ar.created_at
  FROM public.admin_roles AS ar
  LEFT JOIN auth.users AS au ON au.id = ar.user_id
  ORDER BY CASE WHEN ar.role = 'super_admin' THEN 0 ELSE 1 END, ar.created_at;
END;
$$;

REVOKE ALL ON FUNCTION public.super_admin_list_roles() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.super_admin_list_roles() TO authenticated;
