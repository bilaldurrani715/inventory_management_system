-- =======================================================================================
-- APP CONTROL / REMOTE KILL SWITCH (BLOCK APP FOR CLIENT)
-- Run this in your Supabase SQL Editor:
-- https://supabase.com/dashboard/project/hhmjgeckkcsqqmyudryq/sql
-- =======================================================================================

-- 1. Create app_control table
CREATE TABLE IF NOT EXISTS public.app_control (
    id INTEGER PRIMARY KEY DEFAULT 1,
    is_active BOOLEAN NOT NULL DEFAULT true,
    message TEXT DEFAULT 'This application has been suspended. Please contact the administrator to restore access.',
    contact_number TEXT DEFAULT '+92 300 0000000',
    contact_name TEXT DEFAULT 'Administrator',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Insert initial configuration (default: is_active = true)
INSERT INTO public.app_control (id, is_active, message, contact_number, contact_name)
VALUES (
    1,
    true,
    'This application has been suspended. Please contact the administrator to restore access.',
    '+92 300 0000000',
    'Administrator'
)
ON CONFLICT (id) DO NOTHING;

-- 3. Enable Row Level Security (RLS)
ALTER TABLE public.app_control ENABLE ROW LEVEL SECURITY;

-- 4. Allow public read access (Both Anon and Authenticated users can read the status)
DROP POLICY IF EXISTS "Allow public read app_control" ON public.app_control;
CREATE POLICY "Allow public read app_control" ON public.app_control
    FOR SELECT
    USING (true);

-- 5. Allow admin / service_role full access to update or toggle status
DROP POLICY IF EXISTS "Allow admin manage app_control" ON public.app_control;
CREATE POLICY "Allow admin manage app_control" ON public.app_control
    FOR ALL
    USING (true)
    WITH CHECK (true);

-- 6. Enable Realtime broadcast on this table so the app blocks/unblocks in real-time
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' 
        AND schemaname = 'public' 
        AND tablename = 'app_control'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.app_control;
    END IF;
END $$;

-- =======================================================================================
-- HOW TO USE FROM SUPABASE DASHBOARD:
--
-- 🛑 TO STOP / BLOCK THE APP:
-- Go to Table Editor -> app_control -> Set "is_active" to FALSE.
-- (Or run: UPDATE public.app_control SET is_active = false, contact_number = 'YOUR_PHONE';)
--
-- ✅ TO RESTORE / UNBLOCK THE APP:
-- Go to Table Editor -> app_control -> Set "is_active" to TRUE.
-- (Or run: UPDATE public.app_control SET is_active = true;)
--
-- 📞 TO CHANGE ADMIN NUMBER & MESSAGE:
-- Just update "contact_number" and "message" in table editor.
-- =======================================================================================

