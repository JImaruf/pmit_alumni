-- ============================================================================
-- Migration: Batch-Based Group Messaging
-- Description:
--   Adds batch_groups, batch_group_messages, and batch_group_reads tables
--   with strict Row Level Security (RLS), automatic batch group provisioning,
--   atomic message metadata triggers, and Supabase Realtime support.
-- ============================================================================

-- 1. Helper: Format canonical batch code (e.g. 'PMIT-34' -> 'Batch 34')
CREATE OR REPLACE FUNCTION public.format_batch_group_name(p_batch text)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  v_trimmed text := btrim(COALESCE(p_batch, ''));
  v_num text;
BEGIN
  IF v_trimmed = '' THEN
    RETURN 'Batch Group';
  END IF;

  IF v_trimmed ~* '^PMIT-\d+$' THEN
    v_num := substring(v_trimmed FROM '(\d+)$');
    RETURN 'Batch ' || v_num;
  END IF;

  IF v_trimmed ~* '^Batch\s+' THEN
    RETURN v_trimmed;
  END IF;

  IF v_trimmed ~ '^\d+$' THEN
    RETURN 'Batch ' || v_trimmed;
  END IF;

  RETURN 'Batch ' || v_trimmed;
END;
$$;

-- 2. Helper: Check if current authenticated user is an approved member of target batch
CREATE OR REPLACE FUNCTION public.is_approved_batch_member(target_batch text)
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
      AND p.status = 'approved'
      AND p.batch = target_batch
  );
$$;

-- 3. Table: batch_groups (one unique group per batch)
CREATE TABLE IF NOT EXISTS public.batch_groups (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  batch text NOT NULL UNIQUE,
  name text NOT NULL,
  last_message text,
  last_sender_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  last_sender_name text,
  last_message_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_batch_groups_batch
  ON public.batch_groups(batch);

ALTER TABLE public.batch_groups REPLICA IDENTITY FULL;
ALTER TABLE public.batch_groups ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Approved batch members can view their batch group" ON public.batch_groups;
CREATE POLICY "Approved batch members can view their batch group"
  ON public.batch_groups
  FOR SELECT
  TO authenticated
  USING (public.is_approved_batch_member(batch));

-- No direct INSERT/UPDATE/DELETE policies for clients on batch_groups:
-- group creation and preview updates are handled exclusively by SECURITY DEFINER triggers/RPCs.

-- 4. Table: batch_group_messages
CREATE TABLE IF NOT EXISTS public.batch_group_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id uuid NOT NULL REFERENCES public.batch_groups(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  sender_name text NOT NULL DEFAULT '',
  sender_avatar_url text,
  sender_color_index int NOT NULL DEFAULT 3,
  text text,
  image_url text,
  type text NOT NULL DEFAULT 'text' CHECK (type IN ('text', 'image')),
  sent_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT batch_group_messages_content_check CHECK (
    (type = 'text' AND text IS NOT NULL AND length(btrim(text)) > 0)
    OR
    (type = 'image' AND image_url IS NOT NULL AND length(btrim(image_url)) > 0)
  )
);

CREATE INDEX IF NOT EXISTS idx_batch_group_messages_group_sent_at
  ON public.batch_group_messages(group_id, sent_at DESC);

ALTER TABLE public.batch_group_messages REPLICA IDENTITY FULL;
ALTER TABLE public.batch_group_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Approved batch members can read batch messages" ON public.batch_group_messages;
CREATE POLICY "Approved batch members can read batch messages"
  ON public.batch_group_messages
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.batch_groups bg
      JOIN public.profiles p ON p.id = auth.uid()
      WHERE bg.id = batch_group_messages.group_id
        AND p.status = 'approved'
        AND p.batch = bg.batch
    )
  );

DROP POLICY IF EXISTS "Approved batch members can send batch messages" ON public.batch_group_messages;
CREATE POLICY "Approved batch members can send batch messages"
  ON public.batch_group_messages
  FOR INSERT
  TO authenticated
  WITH CHECK (
    sender_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.batch_groups bg
      JOIN public.profiles p ON p.id = auth.uid()
      WHERE bg.id = batch_group_messages.group_id
        AND p.status = 'approved'
        AND p.batch = bg.batch
    )
  );

-- 5. Table: batch_group_reads (per-user last_read_at for unread badges)
CREATE TABLE IF NOT EXISTS public.batch_group_reads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id uuid NOT NULL REFERENCES public.batch_groups(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  last_read_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (group_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_batch_group_reads_user_group
  ON public.batch_group_reads(user_id, group_id);

ALTER TABLE public.batch_group_reads REPLICA IDENTITY FULL;
ALTER TABLE public.batch_group_reads ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Approved batch members can manage own read receipts" ON public.batch_group_reads;
CREATE POLICY "Approved batch members can manage own read receipts"
  ON public.batch_group_reads
  FOR ALL
  TO authenticated
  USING (
    user_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.batch_groups bg
      JOIN public.profiles p ON p.id = auth.uid()
      WHERE bg.id = batch_group_reads.group_id
        AND p.status = 'approved'
        AND p.batch = bg.batch
    )
  )
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.batch_groups bg
      JOIN public.profiles p ON p.id = auth.uid()
      WHERE bg.id = batch_group_reads.group_id
        AND p.status = 'approved'
        AND p.batch = bg.batch
    )
  );

-- 6. Trigger: Auto-populate authoritative sender profile metadata on message insert
CREATE OR REPLACE FUNCTION public.populate_batch_group_message_sender()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_profile public.profiles%ROWTYPE;
BEGIN
  SELECT * INTO v_profile
  FROM public.profiles
  WHERE id = NEW.sender_id;

  IF FOUND THEN
    NEW.sender_name := COALESCE(NULLIF(btrim(v_profile.name), ''), 'Alumni');
    NEW.sender_avatar_url := v_profile.avatar_url;
    NEW.sender_color_index := COALESCE(v_profile.color_index, 3);
  END IF;

  NEW.sent_at := COALESCE(NEW.sent_at, now());
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_populate_batch_group_message_sender ON public.batch_group_messages;
CREATE TRIGGER trg_populate_batch_group_message_sender
  BEFORE INSERT ON public.batch_group_messages
  FOR EACH ROW
  EXECUTE FUNCTION public.populate_batch_group_message_sender();

-- 7. Trigger: Atomically update batch_groups last_message preview after message insert
CREATE OR REPLACE FUNCTION public.update_batch_group_preview()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_preview text;
BEGIN
  IF NEW.type = 'image' THEN
    v_preview := '📷 Photo';
  ELSE
    v_preview := left(btrim(COALESCE(NEW.text, '')), 120);
  END IF;

  UPDATE public.batch_groups
  SET
    last_message = v_preview,
    last_sender_id = NEW.sender_id,
    last_sender_name = NEW.sender_name,
    last_message_at = NEW.sent_at
  WHERE id = NEW.group_id;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_update_batch_group_preview ON public.batch_group_messages;
CREATE TRIGGER trg_update_batch_group_preview
  AFTER INSERT ON public.batch_group_messages
  FOR EACH ROW
  EXECUTE FUNCTION public.update_batch_group_preview();

-- 8. Trigger & RPC: Automatic batch group creation for approved alumni
CREATE OR REPLACE FUNCTION public.ensure_batch_group_on_profile_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.status = 'approved' AND NEW.batch IS NOT NULL AND btrim(NEW.batch) <> '' THEN
    INSERT INTO public.batch_groups (batch, name)
    VALUES (NEW.batch, public.format_batch_group_name(NEW.batch))
    ON CONFLICT (batch) DO NOTHING;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_ensure_batch_group_on_profile ON public.profiles;
CREATE TRIGGER trg_ensure_batch_group_on_profile
  AFTER INSERT OR UPDATE OF batch, status ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.ensure_batch_group_on_profile_change();

-- RPC callable by authenticated approved alumni to ensure & fetch their batch group
CREATE OR REPLACE FUNCTION public.ensure_my_batch_group()
RETURNS SETOF public.batch_groups
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_batch text;
BEGIN
  SELECT p.batch INTO v_batch
  FROM public.profiles p
  WHERE p.id = auth.uid()
    AND p.status = 'approved';

  IF v_batch IS NULL OR btrim(v_batch) = '' THEN
    RETURN;
  END IF;

  INSERT INTO public.batch_groups (batch, name)
  VALUES (v_batch, public.format_batch_group_name(v_batch))
  ON CONFLICT (batch) DO NOTHING;

  RETURN QUERY
  SELECT *
  FROM public.batch_groups bg
  WHERE bg.batch = v_batch;
END;
$$;

REVOKE ALL ON FUNCTION public.ensure_my_batch_group() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.ensure_my_batch_group() TO authenticated;

-- 9. Backfill batch_groups for all existing approved users
INSERT INTO public.batch_groups (batch, name)
SELECT DISTINCT p.batch, public.format_batch_group_name(p.batch)
FROM public.profiles p
WHERE p.status = 'approved'
  AND p.batch IS NOT NULL
  AND btrim(p.batch) <> ''
ON CONFLICT (batch) DO NOTHING;

-- 10. Enable Supabase Realtime on batch group tables
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'batch_groups'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.batch_groups;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'batch_group_messages'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.batch_group_messages;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'batch_group_reads'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.batch_group_reads;
  END IF;
END $$;
