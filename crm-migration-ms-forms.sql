-- CRM Migration: Microsoft Forms Integration
-- Run this SQL in your Supabase SQL Editor

-- ============================================================================
-- PART 1: Add language field to registrations
-- ============================================================================

-- Add language column to registrations table
ALTER TABLE registrations ADD COLUMN IF NOT EXISTS language TEXT DEFAULT 'English';

-- Add index for language filtering
CREATE INDEX IF NOT EXISTS idx_registrations_language ON registrations(language);

-- Add composite index for course_id + language for efficient filtering
CREATE INDEX IF NOT EXISTS idx_registrations_course_language ON registrations(course_id, language);

-- ============================================================================
-- PART 2: Add source field to profiles
-- ============================================================================

-- Add source column to track where user came from
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS source TEXT DEFAULT 'web';

-- Add index for source filtering
CREATE INDEX IF NOT EXISTS idx_profiles_source ON profiles(source);

-- ============================================================================
-- PART 3: Add external_id for MS Forms users (no auth.users entry)
-- ============================================================================

-- For MS Forms registrations, we need users without auth.users entry
-- Create a new table for external registrations

CREATE TABLE IF NOT EXISTS external_registrations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  -- User info from MS Forms
  email TEXT NOT NULL,
  first_name TEXT,
  last_name TEXT,
  mobile_number TEXT,
  address TEXT,
  eircode TEXT,
  date_of_birth DATE,
  english_level TEXT DEFAULT 'None' CHECK (english_level IN ('None', 'A1', 'A2', 'B1', 'B2', 'C1', 'C2')),
  preferred_language TEXT DEFAULT 'en', -- User's preferred communication language
  -- Course registration info
  course_id TEXT NOT NULL,
  course_language TEXT NOT NULL, -- Language the course is taught in (English, Ukrainian, Arabic, etc.)
  priority INTEGER DEFAULT 1,
  -- MS Forms metadata
  ms_forms_response_id TEXT, -- ID from Microsoft Forms response
  source TEXT DEFAULT 'ms_forms',
  -- Timestamps
  registered_at TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  -- Enrollment fields (same as registrations table)
  is_invited BOOLEAN DEFAULT FALSE,
  invited_at TIMESTAMPTZ,
  assigned_session_id UUID,
  user_selected_session_id UUID,
  -- Completion tracking
  is_completed BOOLEAN DEFAULT FALSE,
  completed_at TIMESTAMPTZ,
  marked_by UUID REFERENCES auth.users(id)
);

-- Create unique constraint to prevent duplicate registrations
CREATE UNIQUE INDEX IF NOT EXISTS idx_external_registrations_email_course_lang 
ON external_registrations(email, course_id, course_language);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_external_registrations_email ON external_registrations(email);
CREATE INDEX IF NOT EXISTS idx_external_registrations_course_id ON external_registrations(course_id);
CREATE INDEX IF NOT EXISTS idx_external_registrations_course_language ON external_registrations(course_language);
CREATE INDEX IF NOT EXISTS idx_external_registrations_source ON external_registrations(source);
CREATE INDEX IF NOT EXISTS idx_external_registrations_registered_at ON external_registrations(registered_at);

-- Update trigger for updated_at
DROP TRIGGER IF EXISTS update_external_registrations_updated_at ON external_registrations;
CREATE TRIGGER update_external_registrations_updated_at BEFORE UPDATE ON external_registrations
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- PART 4: RLS Policies for external_registrations
-- ============================================================================

ALTER TABLE external_registrations ENABLE ROW LEVEL SECURITY;

-- Admins can read all external registrations
DROP POLICY IF EXISTS "Admins can read external registrations" ON external_registrations;
CREATE POLICY "Admins can read external registrations" ON external_registrations
  FOR SELECT USING (is_admin_user() = TRUE);

-- Admins can insert external registrations
DROP POLICY IF EXISTS "Admins can insert external registrations" ON external_registrations;
CREATE POLICY "Admins can insert external registrations" ON external_registrations
  FOR INSERT WITH CHECK (is_admin_user() = TRUE);

-- Admins can update external registrations
DROP POLICY IF EXISTS "Admins can update external registrations" ON external_registrations;
CREATE POLICY "Admins can update external registrations" ON external_registrations
  FOR UPDATE USING (is_admin_user() = TRUE);

-- Admins can delete external registrations
DROP POLICY IF EXISTS "Admins can delete external registrations" ON external_registrations;
CREATE POLICY "Admins can delete external registrations" ON external_registrations
  FOR DELETE USING (is_admin_user() = TRUE);

-- Service role can manage all (for Edge Functions)
-- This is handled by default when using service_role key

-- ============================================================================
-- PART 5: Function to get combined student list for a course
-- ============================================================================

DROP FUNCTION IF EXISTS get_course_students_combined(TEXT);

CREATE OR REPLACE FUNCTION get_course_students_combined(p_course_id TEXT)
RETURNS TABLE (
  id UUID,
  email TEXT,
  first_name TEXT,
  last_name TEXT,
  mobile_number TEXT,
  address TEXT,
  eircode TEXT,
  date_of_birth DATE,
  english_level TEXT,
  course_language TEXT,
  registered_at TIMESTAMPTZ,
  priority INTEGER,
  source TEXT,
  is_invited BOOLEAN,
  invited_at TIMESTAMPTZ,
  assigned_session_id UUID,
  assigned_session_date DATE,
  user_selected_session_id UUID,
  user_selected_session_date DATE,
  is_completed BOOLEAN,
  completed_at TIMESTAMPTZ,
  ldc_ref TEXT,
  iris_id TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  -- Internal users (from registrations table)
  SELECT 
    r.user_id as id,
    p.email,
    p.first_name,
    p.last_name,
    p.mobile_number,
    p.address,
    p.eircode,
    p.date_of_birth,
    p.english_level,
    COALESCE(r.language, 'English') as course_language,
    r.registered_at,
    r.priority,
    COALESCE(p.source, 'web') as source,
    COALESCE(r.is_invited, FALSE) as is_invited,
    r.invited_at,
    r.assigned_session_id,
    cs_assigned.session_date as assigned_session_date,
    r.user_selected_session_id,
    cs_selected.session_date as user_selected_session_date,
    EXISTS(SELECT 1 FROM course_completions cc WHERE cc.user_id = r.user_id AND cc.course_id = r.course_id) as is_completed,
    (SELECT cc.completed_at FROM course_completions cc WHERE cc.user_id = r.user_id AND cc.course_id = r.course_id LIMIT 1) as completed_at,
    p.ldc_ref,
    p.iris_id
  FROM registrations r
  INNER JOIN profiles p ON r.user_id = p.id
  LEFT JOIN course_sessions cs_assigned ON r.assigned_session_id = cs_assigned.id
  LEFT JOIN course_sessions cs_selected ON r.user_selected_session_id = cs_selected.id
  WHERE r.course_id = p_course_id

  UNION ALL

  -- External users (from external_registrations table)
  SELECT 
    er.id,
    er.email,
    er.first_name,
    er.last_name,
    er.mobile_number,
    er.address,
    er.eircode,
    er.date_of_birth,
    er.english_level,
    er.course_language,
    er.registered_at,
    er.priority,
    er.source,
    COALESCE(er.is_invited, FALSE) as is_invited,
    er.invited_at,
    er.assigned_session_id,
    cs_assigned_ext.session_date as assigned_session_date,
    er.user_selected_session_id,
    cs_selected_ext.session_date as user_selected_session_date,
    COALESCE(er.is_completed, FALSE) as is_completed,
    er.completed_at,
    NULL::TEXT as ldc_ref,
    NULL::TEXT as iris_id
  FROM external_registrations er
  LEFT JOIN course_sessions cs_assigned_ext ON er.assigned_session_id = cs_assigned_ext.id
  LEFT JOIN course_sessions cs_selected_ext ON er.user_selected_session_id = cs_selected_ext.id
  WHERE er.course_id = p_course_id

  ORDER BY priority ASC NULLS LAST, registered_at ASC;
END;
$$;

GRANT EXECUTE ON FUNCTION get_course_students_combined(TEXT) TO authenticated;

-- ============================================================================
-- PART 6: Function to get course stats including external registrations
-- ============================================================================

DROP FUNCTION IF EXISTS get_course_queue_counts_combined();

CREATE OR REPLACE FUNCTION get_course_queue_counts_combined()
RETURNS TABLE(course_id TEXT, course_language TEXT, queue_length BIGINT) 
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    combined.course_id,
    combined.course_language,
    COUNT(*)::BIGINT as queue_length
  FROM (
    -- Internal registrations
    SELECT r.course_id, COALESCE(r.language, 'English') as course_language
    FROM registrations r
    INNER JOIN courses c ON r.course_id = c.id
    WHERE c.is_active = TRUE
    
    UNION ALL
    
    -- External registrations
    SELECT er.course_id, er.course_language
    FROM external_registrations er
    INNER JOIN courses c ON er.course_id = c.id
    WHERE c.is_active = TRUE
  ) as combined
  GROUP BY combined.course_id, combined.course_language
  ORDER BY combined.course_id, combined.course_language;
END;
$$;

GRANT EXECUTE ON FUNCTION get_course_queue_counts_combined() TO authenticated;

-- ============================================================================
-- PART 7: Function to upsert external registration (used by Edge Function)
-- ============================================================================

CREATE OR REPLACE FUNCTION upsert_external_registration(
  p_email TEXT,
  p_first_name TEXT,
  p_last_name TEXT,
  p_mobile_number TEXT,
  p_address TEXT,
  p_eircode TEXT,
  p_date_of_birth DATE,
  p_english_level TEXT,
  p_preferred_language TEXT,
  p_course_id TEXT,
  p_course_language TEXT,
  p_ms_forms_response_id TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id UUID;
  v_priority INTEGER;
BEGIN
  -- Calculate priority (count existing registrations for this email + 1)
  SELECT COALESCE(MAX(priority), 0) + 1 INTO v_priority
  FROM external_registrations
  WHERE email = p_email;

  -- Insert or update the registration
  INSERT INTO external_registrations (
    email,
    first_name,
    last_name,
    mobile_number,
    address,
    eircode,
    date_of_birth,
    english_level,
    preferred_language,
    course_id,
    course_language,
    priority,
    ms_forms_response_id,
    source
  ) VALUES (
    p_email,
    p_first_name,
    p_last_name,
    p_mobile_number,
    p_address,
    p_eircode,
    p_date_of_birth,
    COALESCE(p_english_level, 'None'),
    COALESCE(p_preferred_language, 'en'),
    p_course_id,
    p_course_language,
    v_priority,
    p_ms_forms_response_id,
    'ms_forms'
  )
  ON CONFLICT (email, course_id, course_language) 
  DO UPDATE SET
    first_name = COALESCE(EXCLUDED.first_name, external_registrations.first_name),
    last_name = COALESCE(EXCLUDED.last_name, external_registrations.last_name),
    mobile_number = COALESCE(EXCLUDED.mobile_number, external_registrations.mobile_number),
    address = COALESCE(EXCLUDED.address, external_registrations.address),
    eircode = COALESCE(EXCLUDED.eircode, external_registrations.eircode),
    date_of_birth = COALESCE(EXCLUDED.date_of_birth, external_registrations.date_of_birth),
    english_level = COALESCE(EXCLUDED.english_level, external_registrations.english_level),
    preferred_language = COALESCE(EXCLUDED.preferred_language, external_registrations.preferred_language),
    ms_forms_response_id = COALESCE(EXCLUDED.ms_forms_response_id, external_registrations.ms_forms_response_id),
    updated_at = NOW()
  RETURNING id INTO v_id;

  RETURN v_id;
END;
$$;

-- Grant execute to service role (for Edge Functions)
-- Note: Service role bypasses RLS, so this function can be called from Edge Functions

-- ============================================================================
-- PART 8: Create API key table for webhook authentication
-- ============================================================================

CREATE TABLE IF NOT EXISTS api_keys (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name TEXT NOT NULL,
  key_hash TEXT NOT NULL UNIQUE, -- SHA-256 hash of the API key
  description TEXT,
  is_active BOOLEAN DEFAULT TRUE,
  permissions TEXT[] DEFAULT ARRAY['registration:write'],
  created_at TIMESTAMPTZ DEFAULT NOW(),
  expires_at TIMESTAMPTZ,
  last_used_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_api_keys_key_hash ON api_keys(key_hash);
CREATE INDEX IF NOT EXISTS idx_api_keys_is_active ON api_keys(is_active);

ALTER TABLE api_keys ENABLE ROW LEVEL SECURITY;

-- Only admins can manage API keys
DROP POLICY IF EXISTS "Admins can manage api keys" ON api_keys;
CREATE POLICY "Admins can manage api keys" ON api_keys
  FOR ALL USING (is_admin_user() = TRUE);

-- Function to validate API key
CREATE OR REPLACE FUNCTION validate_api_key(p_api_key TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_key_hash TEXT;
  v_is_valid BOOLEAN;
BEGIN
  -- Hash the provided key
  v_key_hash := encode(sha256(p_api_key::bytea), 'hex');
  
  -- Check if key exists and is active
  SELECT EXISTS(
    SELECT 1 FROM api_keys
    WHERE key_hash = v_key_hash
    AND is_active = TRUE
    AND (expires_at IS NULL OR expires_at > NOW())
  ) INTO v_is_valid;
  
  -- Update last_used_at if valid
  IF v_is_valid THEN
    UPDATE api_keys SET last_used_at = NOW() WHERE key_hash = v_key_hash;
  END IF;
  
  RETURN v_is_valid;
END;
$$;

-- ============================================================================
-- VERIFICATION
-- ============================================================================

SELECT 
  'Migration complete!' as status,
  COUNT(*) as tables_count
FROM information_schema.tables 
WHERE table_schema = 'public' 
  AND table_name IN ('external_registrations', 'api_keys');

SELECT 
  'Functions verification' as status,
  routine_name
FROM information_schema.routines
WHERE routine_schema = 'public'
  AND routine_name IN (
    'get_course_students_combined',
    'get_course_queue_counts_combined',
    'upsert_external_registration',
    'validate_api_key'
  )
ORDER BY routine_name;
