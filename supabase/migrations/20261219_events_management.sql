-- ============================================================================
-- Migration: Events Management & Registration
-- Description:
--   Creates events and event_registrations tables with dynamic JSONB form
--   fields, guest/age fee metadata, bKash TrxID verification status, strict
--   Supabase Row Level Security (RLS), and Realtime publication.
-- ============================================================================

-- 1. Helper: Check if current authenticated user is an admin
CREATE OR REPLACE FUNCTION public.is_admin_user()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.is_admin = true
  );
$$;

-- 2. Table: public.events
CREATE TABLE IF NOT EXISTS public.events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text NOT NULL DEFAULT '',
  location text,
  event_date timestamptz NOT NULL,
  registration_start timestamptz NOT NULL,
  registration_end timestamptz NOT NULL,
  is_all_batches boolean NOT NULL DEFAULT true,
  allowed_batches text[] NOT NULL DEFAULT '{}',
  is_paid boolean NOT NULL DEFAULT false,
  alumni_fee numeric(10, 2) NOT NULL DEFAULT 0 CHECK (alumni_fee >= 0),
  bkash_number text,
  allow_guests boolean NOT NULL DEFAULT false,
  max_guests int NOT NULL DEFAULT 0 CHECK (max_guests >= 0),
  guest_fee numeric(10, 2) NOT NULL DEFAULT 0 CHECK (guest_fee >= 0),
  free_guest_age_limit int CHECK (free_guest_age_limit IS NULL OR free_guest_age_limit >= 0),
  form_fields jsonb NOT NULL DEFAULT '[]'::jsonb,
  created_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT events_registration_window_check CHECK (registration_end > registration_start)
);

CREATE INDEX IF NOT EXISTS idx_events_event_date
  ON public.events(event_date DESC);

ALTER TABLE public.events REPLICA IDENTITY FULL;
ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Authenticated users can view events" ON public.events;
CREATE POLICY "Authenticated users can view events"
  ON public.events
  FOR SELECT
  TO authenticated
  USING (true);

DROP POLICY IF EXISTS "Admins can insert events" ON public.events;
CREATE POLICY "Admins can insert events"
  ON public.events
  FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin_user());

DROP POLICY IF EXISTS "Admins can update events" ON public.events;
CREATE POLICY "Admins can update events"
  ON public.events
  FOR UPDATE
  TO authenticated
  USING (public.is_admin_user())
  WITH CHECK (public.is_admin_user());

DROP POLICY IF EXISTS "Admins can delete events" ON public.events;
CREATE POLICY "Admins can delete events"
  ON public.events
  FOR DELETE
  TO authenticated
  USING (public.is_admin_user());

-- 3. Table: public.event_registrations
CREATE TABLE IF NOT EXISTS public.event_registrations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id uuid NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  user_name text NOT NULL,
  user_batch text NOT NULL,
  user_roll_id text,
  user_email text,
  user_mobile text,
  user_avatar_url text,
  guests jsonb NOT NULL DEFAULT '[]'::jsonb,
  guest_count int NOT NULL DEFAULT 0 CHECK (guest_count >= 0),
  chargeable_guest_count int NOT NULL DEFAULT 0 CHECK (chargeable_guest_count >= 0),
  form_answers jsonb NOT NULL DEFAULT '{}'::jsonb,
  additional_note text,
  total_fee numeric(10, 2) NOT NULL DEFAULT 0 CHECK (total_fee >= 0),
  bkash_trx_id text,
  payment_status text NOT NULL DEFAULT 'pending'
    CHECK (payment_status IN ('free', 'pending', 'verified', 'rejected')),
  verified_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  verified_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (event_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_event_registrations_event_created
  ON public.event_registrations(event_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_event_registrations_user
  ON public.event_registrations(user_id);

ALTER TABLE public.event_registrations REPLICA IDENTITY FULL;
ALTER TABLE public.event_registrations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users read own registrations and admins read all" ON public.event_registrations;
CREATE POLICY "Users read own registrations and admins read all"
  ON public.event_registrations
  FOR SELECT
  TO authenticated
  USING (
    user_id = auth.uid()
    OR public.is_admin_user()
  );

DROP POLICY IF EXISTS "Eligible approved alumni can register within open window" ON public.event_registrations;
CREATE POLICY "Eligible approved alumni can register within open window"
  ON public.event_registrations
  FOR INSERT
  TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.events e
      JOIN public.profiles p ON p.id = auth.uid()
      WHERE e.id = event_registrations.event_id
        AND p.status = 'approved'
        AND now() >= e.registration_start
        AND now() <= e.registration_end
        AND (e.is_all_batches = true OR p.batch = ANY(e.allowed_batches))
        AND (
          (e.allow_guests = false AND event_registrations.guest_count = 0)
          OR
          (e.allow_guests = true AND event_registrations.guest_count <= e.max_guests)
        )
        AND (
          event_registrations.total_fee = 0
          OR (event_registrations.bkash_trx_id IS NOT NULL AND length(btrim(event_registrations.bkash_trx_id)) > 0)
        )
    )
  );

DROP POLICY IF EXISTS "Admins can update registration verification" ON public.event_registrations;
CREATE POLICY "Admins can update registration verification"
  ON public.event_registrations
  FOR UPDATE
  TO authenticated
  USING (public.is_admin_user())
  WITH CHECK (public.is_admin_user());

DROP POLICY IF EXISTS "Admins can delete registrations" ON public.event_registrations;
CREATE POLICY "Admins can delete registrations"
  ON public.event_registrations
  FOR DELETE
  TO authenticated
  USING (public.is_admin_user());

-- 4. Trigger: Keep events.updated_at fresh
CREATE OR REPLACE FUNCTION public.touch_events_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_events_updated_at ON public.events;
CREATE TRIGGER trg_events_updated_at
  BEFORE UPDATE ON public.events
  FOR EACH ROW
  EXECUTE FUNCTION public.touch_events_updated_at();

-- 5. Enable Supabase Realtime on events and event_registrations
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'events'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.events;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'event_registrations'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.event_registrations;
  END IF;
END $$;
