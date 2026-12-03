-- ARITHMOS ADMIN STUDENT MANAGEMENT SETUP
-- Run this once in Supabase Dashboard > SQL Editor for project nkzugejrtclmnzxndwrl.
-- This adds active/inactive status and admin-only profile insert/update permissions.
-- It does NOT create Auth accounts or change existing student passwords.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins can insert student profiles" ON public.profiles;
CREATE POLICY "Admins can insert student profiles"
ON public.profiles FOR INSERT TO authenticated
WITH CHECK (public.is_active_admin(auth.uid()));

DROP POLICY IF EXISTS "Admins can update student profiles" ON public.profiles;
CREATE POLICY "Admins can update student profiles"
ON public.profiles FOR UPDATE TO authenticated
USING (public.is_active_admin(auth.uid()))
WITH CHECK (public.is_active_admin(auth.uid()));

-- Keep the existing admin SELECT policy and student own-profile SELECT policy.
-- Do not grant anon access and do not put a service_role key in frontend files.

-- Password-management metadata. Passwords themselves are NEVER stored here.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS must_change_password boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS password_changed_at timestamptz;

-- Students may update only their own password-management metadata after
-- the Edge Function has verified their signed-in identity. The Edge Function
-- uses service-role access for this update; no extra browser policy is needed.
