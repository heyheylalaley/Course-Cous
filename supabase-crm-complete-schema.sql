-- ============================================================================
-- CRM SYSTEM - COMPLETE DATABASE SCHEMA
-- ============================================================================
-- Run this SQL in your Supabase SQL Editor to set up the entire database
-- This file creates all tables, functions, and policies from scratch
-- ============================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- PART 1: Core Tables
-- ============================================================================

-- Profiles table (extends auth.users)
CREATE TABLE IF NOT EXISTS profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  english_level TEXT DEFAULT 'None' CHECK (english_level IN ('None', 'A1', 'A2', 'B1', 'B2', 'C1', 'C2')),
  name TEXT, -- Deprecated - kept for backward compatibility
  first_name TEXT,
  last_name TEXT,
  mobile_number TEXT,
  address TEXT,
  eircode TEXT,
  date_of_birth DATE,
  is_admin BOOLEAN DEFAULT FALSE,
  -- CRM fields
  source TEXT DEFAULT 'web' CHECK (source IN ('web', 'ms_forms', 'manual')),
  preferred_language TEXT DEFAULT 'en' CHECK (preferred_language IN ('en', 'ua', 'ru', 'ar')),
  -- Admin-only fields
  ldc_ref TEXT,
  iris_id TEXT,
  -- Timestamps
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Courses table
CREATE TABLE IF NOT EXISTS courses (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  category TEXT NOT NULL,
  description TEXT NOT NULL,
  difficulty TEXT NOT NULL CHECK (difficulty IN ('Beginner', 'Intermediate', 'Advanced')),
  next_course_date DATE,
  min_english_level TEXT CHECK (min_english_level IN ('None', 'A1', 'A2', 'B1', 'B2', 'C1', 'C2')),
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Registrations table (user course registrations - internal users)
CREATE TABLE IF NOT EXISTS registrations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id TEXT NOT NULL,
  priority INTEGER NOT NULL DEFAULT 1 CHECK (priority >= 1 AND priority <= 100),
  language TEXT DEFAULT 'English', -- Language the course is taught in
  registered_at TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  -- Enrollment management fields
  is_invited BOOLEAN DEFAULT FALSE,
  invited_at TIMESTAMPTZ,
  assigned_session_id UUID,
  user_selected_session_id UUID,
  UNIQUE(user_id, course_id)
);

-- Course Sessions table (for enrollment management)
CREATE TABLE IF NOT EXISTS course_sessions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  course_id TEXT NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  session_date DATE NOT NULL,
  max_capacity INTEGER NOT NULL DEFAULT 20,
  status TEXT DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  address TEXT,
  session_time TIME,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Course Completions table
CREATE TABLE IF NOT EXISTS course_completions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id TEXT NOT NULL,
  completed_at TIMESTAMPTZ DEFAULT NOW(),
  marked_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, course_id)
);

-- Course Categories table
CREATE TABLE IF NOT EXISTS course_categories (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  icon TEXT NOT NULL DEFAULT 'BookOpen',
  color TEXT NOT NULL DEFAULT 'text-gray-500',
  sort_order INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Course Translations table
CREATE TABLE IF NOT EXISTS course_translations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  course_id TEXT NOT NULL,
  language TEXT NOT NULL CHECK (language IN ('en', 'ua', 'ru', 'ar')),
  title TEXT,
  description TEXT NOT NULL,
  translated_at TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(course_id, language)
);

-- Calendar Events table
CREATE TABLE IF NOT EXISTS calendar_events (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  title TEXT NOT NULL,
  description TEXT,
  icon TEXT NOT NULL DEFAULT 'Calendar',
  event_date DATE NOT NULL,
  event_time TIME,
  external_link TEXT,
  is_public BOOLEAN DEFAULT FALSE,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Chat Messages table
CREATE TABLE IF NOT EXISTS chat_messages (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role TEXT NOT NULL CHECK (role IN ('user', 'model')),
  content TEXT NOT NULL,
  timestamp TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Bot Instructions table
CREATE TABLE IF NOT EXISTS bot_instructions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  section TEXT NOT NULL,
  content TEXT NOT NULL,
  language TEXT DEFAULT 'en' CHECK (language IN ('en', 'ua', 'ru', 'ar')),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(section, language)
);

-- App Settings table
CREATE TABLE IF NOT EXISTS app_settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Email Templates table
CREATE TABLE IF NOT EXISTS email_templates (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  template_type TEXT NOT NULL UNIQUE,
  subject TEXT NOT NULL,
  body TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================================
-- PART 2: CRM Tables (Microsoft Forms Integration)
-- ============================================================================

-- External Registrations table (for MS Forms users without auth.users entry)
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
  preferred_language TEXT DEFAULT 'en' CHECK (preferred_language IN ('en', 'ua', 'ru', 'ar')),
  -- Course registration info
  course_id TEXT NOT NULL,
  course_language TEXT NOT NULL, -- Language the course is taught in (English, Ukrainian, Arabic, etc.)
  priority INTEGER DEFAULT 1,
  -- MS Forms metadata
  ms_forms_response_id TEXT,
  source TEXT DEFAULT 'ms_forms' CHECK (source IN ('web', 'ms_forms', 'manual')),
  -- Timestamps
  registered_at TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  -- Enrollment fields
  is_invited BOOLEAN DEFAULT FALSE,
  invited_at TIMESTAMPTZ,
  assigned_session_id UUID,
  user_selected_session_id UUID,
  -- Completion tracking
  is_completed BOOLEAN DEFAULT FALSE,
  completed_at TIMESTAMPTZ,
  marked_by UUID REFERENCES auth.users(id)
);

-- API Keys table (for webhook authentication)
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

-- ============================================================================
-- PART 3: Indexes
-- ============================================================================

-- Profiles indexes
CREATE INDEX IF NOT EXISTS idx_profiles_email ON profiles(email);
CREATE INDEX IF NOT EXISTS idx_profiles_source ON profiles(source);

-- Registrations indexes
CREATE INDEX IF NOT EXISTS idx_registrations_user_id ON registrations(user_id);
CREATE INDEX IF NOT EXISTS idx_registrations_course_id ON registrations(course_id);
CREATE INDEX IF NOT EXISTS idx_registrations_priority ON registrations(user_id, priority);
CREATE INDEX IF NOT EXISTS idx_registrations_language ON registrations(language);
CREATE INDEX IF NOT EXISTS idx_registrations_course_language ON registrations(course_id, language);
CREATE INDEX IF NOT EXISTS idx_registrations_course_user ON registrations(course_id, user_id);

-- Course Sessions indexes
CREATE INDEX IF NOT EXISTS idx_course_sessions_course_id ON course_sessions(course_id);
CREATE INDEX IF NOT EXISTS idx_course_sessions_date ON course_sessions(session_date);

-- Course Completions indexes
CREATE INDEX IF NOT EXISTS idx_course_completions_user_id ON course_completions(user_id);
CREATE INDEX IF NOT EXISTS idx_course_completions_course_id ON course_completions(course_id);
CREATE INDEX IF NOT EXISTS idx_completions_user_course ON course_completions(user_id, course_id);

-- Courses indexes
CREATE INDEX IF NOT EXISTS idx_courses_is_active ON courses(is_active);

-- Course Categories indexes
CREATE INDEX IF NOT EXISTS idx_course_categories_sort_order ON course_categories(sort_order);

-- Course Translations indexes
CREATE INDEX IF NOT EXISTS idx_course_translations_course_id ON course_translations(course_id);
CREATE INDEX IF NOT EXISTS idx_course_translations_language ON course_translations(language);

-- Calendar Events indexes
CREATE INDEX IF NOT EXISTS idx_calendar_events_date ON calendar_events(event_date);
CREATE INDEX IF NOT EXISTS idx_calendar_events_public ON calendar_events(is_public);

-- Chat Messages indexes
CREATE INDEX IF NOT EXISTS idx_chat_messages_user_id ON chat_messages(user_id);
CREATE INDEX IF NOT EXISTS idx_chat_messages_timestamp ON chat_messages(user_id, timestamp);
CREATE INDEX IF NOT EXISTS idx_chat_messages_user_timestamp ON chat_messages(user_id, timestamp DESC);

-- Bot Instructions indexes
CREATE INDEX IF NOT EXISTS idx_bot_instructions_section ON bot_instructions(section);
CREATE INDEX IF NOT EXISTS idx_bot_instructions_language ON bot_instructions(language);

-- External Registrations indexes
CREATE UNIQUE INDEX IF NOT EXISTS idx_external_registrations_email_course_lang 
ON external_registrations(email, course_id, course_language);
CREATE INDEX IF NOT EXISTS idx_external_registrations_email ON external_registrations(email);
CREATE INDEX IF NOT EXISTS idx_external_registrations_course_id ON external_registrations(course_id);
CREATE INDEX IF NOT EXISTS idx_external_registrations_course_language ON external_registrations(course_language);
CREATE INDEX IF NOT EXISTS idx_external_registrations_source ON external_registrations(source);
CREATE INDEX IF NOT EXISTS idx_external_registrations_registered_at ON external_registrations(registered_at);

-- API Keys indexes
CREATE INDEX IF NOT EXISTS idx_api_keys_key_hash ON api_keys(key_hash);
CREATE INDEX IF NOT EXISTS idx_api_keys_is_active ON api_keys(is_active);

-- ============================================================================
-- PART 4: Functions
-- ============================================================================

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER 
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- Function to check if current user is admin
CREATE OR REPLACE FUNCTION is_admin_user()
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM profiles
    WHERE id = auth.uid()
    AND is_admin = TRUE
  );
END;
$$;

-- Function to automatically create profile on user signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER 
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, english_level, source)
  VALUES (NEW.id, NEW.email, 'None', 'web');
  RETURN NEW;
END;
$$;

-- Function to get course queue counts (optimized - only active courses)
CREATE OR REPLACE FUNCTION get_course_queue_counts()
RETURNS TABLE(course_id TEXT, queue_length BIGINT) 
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    r.course_id::TEXT,
    COUNT(*)::BIGINT as queue_length
  FROM registrations r
  INNER JOIN courses c ON r.course_id = c.id
  WHERE c.is_active = TRUE
  GROUP BY r.course_id
  ORDER BY r.course_id;
END;
$$;

-- Function for batch update of registration priorities
CREATE OR REPLACE FUNCTION update_registration_priorities(
  p_user_id UUID,
  p_priorities JSONB
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  item JSONB;
BEGIN
  FOR item IN SELECT * FROM jsonb_array_elements(p_priorities)
  LOOP
    UPDATE registrations
    SET priority = (item->>'priority')::INTEGER
    WHERE user_id = p_user_id
      AND course_id = item->>'course_id';
  END LOOP;
END;
$$;

-- Function to get course student details with JOIN (includes enrollment fields)
CREATE OR REPLACE FUNCTION get_course_student_details(p_course_id TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  first_name TEXT,
  last_name TEXT,
  mobile_number TEXT,
  address TEXT,
  eircode TEXT,
  date_of_birth DATE,
  english_level TEXT,
  registered_at TIMESTAMPTZ,
  priority INTEGER,
  ldc_ref TEXT,
  iris_id TEXT,
  is_invited BOOLEAN,
  invited_at TIMESTAMPTZ,
  assigned_session_id UUID,
  assigned_session_date DATE,
  user_selected_session_id UUID,
  user_selected_session_date DATE,
  course_language TEXT,
  source TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    r.user_id,
    p.email,
    p.first_name,
    p.last_name,
    p.mobile_number,
    p.address,
    p.eircode,
    p.date_of_birth,
    p.english_level,
    r.registered_at,
    r.priority,
    p.ldc_ref,
    p.iris_id,
    COALESCE(r.is_invited, FALSE) as is_invited,
    r.invited_at,
    r.assigned_session_id,
    cs_assigned.session_date as assigned_session_date,
    r.user_selected_session_id,
    cs_selected.session_date as user_selected_session_date,
    COALESCE(r.language, 'English') as course_language,
    COALESCE(p.source, 'web') as source
  FROM registrations r
  INNER JOIN profiles p ON r.user_id = p.id
  LEFT JOIN course_sessions cs_assigned ON r.assigned_session_id = cs_assigned.id
  LEFT JOIN course_sessions cs_selected ON r.user_selected_session_id = cs_selected.id
  WHERE r.course_id = p_course_id
  ORDER BY r.priority ASC NULLS LAST, r.registered_at ASC;
END;
$$;

-- Function to get all users with details (JOIN)
CREATE OR REPLACE FUNCTION get_all_users_with_details()
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  first_name TEXT,
  last_name TEXT,
  mobile_number TEXT,
  address TEXT,
  eircode TEXT,
  date_of_birth DATE,
  english_level TEXT,
  is_admin BOOLEAN,
  created_at TIMESTAMPTZ,
  registered_courses TEXT[],
  completed_courses TEXT[],
  is_profile_complete BOOLEAN,
  ldc_ref TEXT,
  iris_id TEXT,
  source TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    p.id AS user_id,
    p.email,
    p.first_name,
    p.last_name,
    p.mobile_number,
    p.address,
    p.eircode,
    p.date_of_birth,
    p.english_level,
    p.is_admin,
    p.created_at,
    COALESCE(
      array_agg(DISTINCT r.course_id) FILTER (WHERE r.course_id IS NOT NULL),
      ARRAY[]::TEXT[]
    ) AS registered_courses,
    COALESCE(
      array_agg(DISTINCT c.course_id) FILTER (WHERE c.course_id IS NOT NULL),
      ARRAY[]::TEXT[]
    ) AS completed_courses,
    CASE
      WHEN p.first_name IS NOT NULL AND p.first_name != ''
        AND p.last_name IS NOT NULL AND p.last_name != ''
        AND p.mobile_number IS NOT NULL AND p.mobile_number != ''
        AND p.address IS NOT NULL AND p.address != ''
        AND p.eircode IS NOT NULL AND p.eircode != ''
        AND p.date_of_birth IS NOT NULL
      THEN TRUE
      ELSE FALSE
    END AS is_profile_complete,
    p.ldc_ref,
    p.iris_id,
    COALESCE(p.source, 'web') as source
  FROM profiles p
  LEFT JOIN registrations r ON p.id = r.user_id
  LEFT JOIN course_completions c ON p.id = c.user_id
  GROUP BY p.id, p.email, p.first_name, p.last_name, p.mobile_number, 
           p.address, p.eircode, p.date_of_birth, p.english_level, 
           p.is_admin, p.created_at, p.ldc_ref, p.iris_id, p.source
  ORDER BY p.created_at DESC;
END;
$$;

-- Function to get calendar events with creator info
CREATE OR REPLACE FUNCTION get_calendar_events_with_creators(p_is_admin BOOLEAN DEFAULT FALSE)
RETURNS TABLE (
  id UUID,
  title TEXT,
  description TEXT,
  icon TEXT,
  event_date DATE,
  event_time TIME,
  external_link TEXT,
  is_public BOOLEAN,
  created_by UUID,
  created_by_name TEXT,
  created_by_email TEXT,
  created_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    ce.id,
    ce.title,
    ce.description,
    ce.icon,
    ce.event_date,
    ce.event_time,
    ce.external_link,
    ce.is_public,
    ce.created_by,
    COALESCE(p.first_name || ' ' || p.last_name, p.first_name, p.last_name, NULL) as created_by_name,
    p.email as created_by_email,
    ce.created_at,
    ce.updated_at
  FROM calendar_events ce
  LEFT JOIN profiles p ON ce.created_by = p.id
  WHERE (p_is_admin = TRUE OR ce.is_public = TRUE)
  ORDER BY ce.event_date ASC, ce.event_time ASC NULLS LAST;
END;
$$;

-- Function to get courses with translations
CREATE OR REPLACE FUNCTION get_courses_with_translations(
  p_language TEXT DEFAULT 'en',
  p_include_inactive BOOLEAN DEFAULT FALSE
)
RETURNS TABLE (
  id TEXT,
  title TEXT,
  category TEXT,
  description TEXT,
  difficulty TEXT,
  next_course_date DATE,
  min_english_level TEXT,
  is_active BOOLEAN,
  created_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    c.id,
    c.title,
    c.category,
    COALESCE(ct.description, c.description) AS description,
    c.difficulty,
    c.next_course_date,
    c.min_english_level,
    c.is_active,
    c.created_at,
    c.updated_at
  FROM courses c
  LEFT JOIN course_translations ct ON c.id = ct.course_id AND ct.language = p_language
  WHERE (p_include_inactive = TRUE OR c.is_active = TRUE)
  ORDER BY c.title ASC;
END;
$$;

-- Function to delete user from auth.users (Admin only)
CREATE OR REPLACE FUNCTION delete_user_from_auth(p_user_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = auth, public
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
    AND is_admin = TRUE
  ) THEN
    RAISE EXCEPTION 'Admin access required';
  END IF;

  IF p_user_id = auth.uid() THEN
    RAISE EXCEPTION 'Cannot delete your own account';
  END IF;

  DELETE FROM auth.users WHERE id = p_user_id;
END;
$$;

-- Function to get course sessions with enrollment counts
CREATE OR REPLACE FUNCTION get_course_sessions(p_course_id TEXT, p_include_archived BOOLEAN DEFAULT FALSE)
RETURNS TABLE (
  id UUID,
  course_id TEXT,
  session_date DATE,
  max_capacity INTEGER,
  status TEXT,
  address TEXT,
  session_time TIME,
  current_enrollment BIGINT,
  created_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    cs.id,
    cs.course_id,
    cs.session_date,
    cs.max_capacity,
    cs.status,
    cs.address,
    cs.session_time,
    (
      SELECT COUNT(*)
      FROM registrations r
      WHERE (r.assigned_session_id = cs.id OR r.user_selected_session_id = cs.id)
    ) as current_enrollment,
    cs.created_at,
    cs.updated_at
  FROM course_sessions cs
  WHERE cs.course_id = p_course_id
    AND (p_include_archived = TRUE OR cs.status = 'active')
  ORDER BY cs.session_date ASC;
END;
$$;

-- ============================================================================
-- PART 5: CRM Functions (Microsoft Forms Integration)
-- ============================================================================

-- Function to get combined student list for a course (internal + external)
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

-- Function to get course stats including external registrations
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

-- Function to upsert external registration (used by Edge Function)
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
-- PART 6: Triggers
-- ============================================================================

-- Trigger to create profile on user signup
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Updated_at triggers
DROP TRIGGER IF EXISTS update_profiles_updated_at ON profiles;
CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_courses_updated_at ON courses;
CREATE TRIGGER update_courses_updated_at BEFORE UPDATE ON courses
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_course_sessions_updated_at ON course_sessions;
CREATE TRIGGER update_course_sessions_updated_at BEFORE UPDATE ON course_sessions
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_course_categories_updated_at ON course_categories;
CREATE TRIGGER update_course_categories_updated_at BEFORE UPDATE ON course_categories
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_course_translations_updated_at ON course_translations;
CREATE TRIGGER update_course_translations_updated_at BEFORE UPDATE ON course_translations
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_calendar_events_updated_at ON calendar_events;
CREATE TRIGGER update_calendar_events_updated_at BEFORE UPDATE ON calendar_events
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_bot_instructions_updated_at ON bot_instructions;
CREATE TRIGGER update_bot_instructions_updated_at BEFORE UPDATE ON bot_instructions
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_app_settings_updated_at ON app_settings;
CREATE TRIGGER update_app_settings_updated_at BEFORE UPDATE ON app_settings
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_email_templates_updated_at ON email_templates;
CREATE TRIGGER update_email_templates_updated_at BEFORE UPDATE ON email_templates
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_external_registrations_updated_at ON external_registrations;
CREATE TRIGGER update_external_registrations_updated_at BEFORE UPDATE ON external_registrations
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- PART 7: Row Level Security (RLS)
-- ============================================================================

-- Enable RLS on all tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE registrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_completions ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_translations ENABLE ROW LEVEL SECURITY;
ALTER TABLE calendar_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE bot_instructions ENABLE ROW LEVEL SECURITY;
ALTER TABLE app_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE email_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE external_registrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE api_keys ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- PART 7.1: Profiles Policies
-- ============================================================================

DROP POLICY IF EXISTS "Users can read own profile" ON profiles;
CREATE POLICY "Users can read own profile" ON profiles
  FOR SELECT USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update own profile" ON profiles;
CREATE POLICY "Users can update own profile" ON profiles
  FOR UPDATE USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can insert own profile" ON profiles;
CREATE POLICY "Users can insert own profile" ON profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Admins can read all profiles" ON profiles;
CREATE POLICY "Admins can read all profiles" ON profiles
  FOR SELECT USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can update all profiles" ON profiles;
CREATE POLICY "Admins can update all profiles" ON profiles
  FOR UPDATE USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can delete all profiles" ON profiles;
CREATE POLICY "Admins can delete all profiles" ON profiles
  FOR DELETE USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.2: Courses Policies
-- ============================================================================

DROP POLICY IF EXISTS "Anyone can read active courses" ON courses;
CREATE POLICY "Anyone can read active courses" ON courses
  FOR SELECT USING (is_active = TRUE);

DROP POLICY IF EXISTS "Admins can read all courses" ON courses;
CREATE POLICY "Admins can read all courses" ON courses
  FOR SELECT USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can insert courses" ON courses;
CREATE POLICY "Admins can insert courses" ON courses
  FOR INSERT WITH CHECK (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can update courses" ON courses;
CREATE POLICY "Admins can update courses" ON courses
  FOR UPDATE USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can delete courses" ON courses;
CREATE POLICY "Admins can delete courses" ON courses
  FOR DELETE USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.3: Registrations Policies
-- ============================================================================

DROP POLICY IF EXISTS "Users can read own registrations" ON registrations;
CREATE POLICY "Users can read own registrations" ON registrations
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own registrations" ON registrations;
CREATE POLICY "Users can insert own registrations" ON registrations
  FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own registrations" ON registrations;
CREATE POLICY "Users can update own registrations" ON registrations
  FOR UPDATE USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete own registrations" ON registrations;
CREATE POLICY "Users can delete own registrations" ON registrations
  FOR DELETE USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins can read all registrations" ON registrations;
CREATE POLICY "Admins can read all registrations" ON registrations
  FOR SELECT USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can insert registrations" ON registrations;
CREATE POLICY "Admins can insert registrations" ON registrations
  FOR INSERT WITH CHECK (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can update registrations" ON registrations;
CREATE POLICY "Admins can update registrations" ON registrations
  FOR UPDATE USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can delete registrations" ON registrations;
CREATE POLICY "Admins can delete registrations" ON registrations
  FOR DELETE USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.4: Course Sessions Policies
-- ============================================================================

DROP POLICY IF EXISTS "Anyone can read active sessions" ON course_sessions;
CREATE POLICY "Anyone can read active sessions" ON course_sessions
  FOR SELECT USING (status = 'active');

DROP POLICY IF EXISTS "Admins can manage sessions" ON course_sessions;
CREATE POLICY "Admins can manage sessions" ON course_sessions
  FOR ALL USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.5: Course Completions Policies
-- ============================================================================

DROP POLICY IF EXISTS "Users can read own completions" ON course_completions;
CREATE POLICY "Users can read own completions" ON course_completions
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins can read all completions" ON course_completions;
CREATE POLICY "Admins can read all completions" ON course_completions
  FOR SELECT USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can insert completions" ON course_completions;
CREATE POLICY "Admins can insert completions" ON course_completions
  FOR INSERT WITH CHECK (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can delete completions" ON course_completions;
CREATE POLICY "Admins can delete completions" ON course_completions
  FOR DELETE USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.6: Course Categories Policies
-- ============================================================================

DROP POLICY IF EXISTS "Anyone can read categories" ON course_categories;
CREATE POLICY "Anyone can read categories" ON course_categories
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admins can insert categories" ON course_categories;
CREATE POLICY "Admins can insert categories" ON course_categories
  FOR INSERT WITH CHECK (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can update categories" ON course_categories;
CREATE POLICY "Admins can update categories" ON course_categories
  FOR UPDATE USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can delete categories" ON course_categories;
CREATE POLICY "Admins can delete categories" ON course_categories
  FOR DELETE USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.7: Course Translations Policies
-- ============================================================================

DROP POLICY IF EXISTS "Anyone can view course translations" ON course_translations;
CREATE POLICY "Anyone can view course translations" ON course_translations
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admins can manage course translations" ON course_translations;
CREATE POLICY "Admins can manage course translations" ON course_translations
  FOR ALL USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.8: Calendar Events Policies
-- ============================================================================

DROP POLICY IF EXISTS "Users can read public events" ON calendar_events;
CREATE POLICY "Users can read public events" ON calendar_events
  FOR SELECT USING (is_public = TRUE);

DROP POLICY IF EXISTS "Admins can read all events" ON calendar_events;
CREATE POLICY "Admins can read all events" ON calendar_events
  FOR SELECT USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can insert events" ON calendar_events;
CREATE POLICY "Admins can insert events" ON calendar_events
  FOR INSERT WITH CHECK (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can update events" ON calendar_events;
CREATE POLICY "Admins can update events" ON calendar_events
  FOR UPDATE USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can delete events" ON calendar_events;
CREATE POLICY "Admins can delete events" ON calendar_events
  FOR DELETE USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.9: Chat Messages Policies
-- ============================================================================

DROP POLICY IF EXISTS "Users can view their own chat messages" ON chat_messages;
CREATE POLICY "Users can view their own chat messages" ON chat_messages
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert their own chat messages" ON chat_messages;
CREATE POLICY "Users can insert their own chat messages" ON chat_messages
  FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete their own chat messages" ON chat_messages;
CREATE POLICY "Users can delete their own chat messages" ON chat_messages
  FOR DELETE USING (auth.uid() = user_id);

-- ============================================================================
-- PART 7.10: Bot Instructions Policies
-- ============================================================================

DROP POLICY IF EXISTS "Anyone can read bot instructions" ON bot_instructions;
CREATE POLICY "Anyone can read bot instructions" ON bot_instructions
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admins can insert bot instructions" ON bot_instructions;
CREATE POLICY "Admins can insert bot instructions" ON bot_instructions
  FOR INSERT WITH CHECK (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can update bot instructions" ON bot_instructions;
CREATE POLICY "Admins can update bot instructions" ON bot_instructions
  FOR UPDATE USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can delete bot instructions" ON bot_instructions;
CREATE POLICY "Admins can delete bot instructions" ON bot_instructions
  FOR DELETE USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.11: App Settings Policies
-- ============================================================================

DROP POLICY IF EXISTS "Anyone can read app settings" ON app_settings;
CREATE POLICY "Anyone can read app settings" ON app_settings
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admins can insert app settings" ON app_settings;
CREATE POLICY "Admins can insert app settings" ON app_settings
  FOR INSERT WITH CHECK (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can update app settings" ON app_settings;
CREATE POLICY "Admins can update app settings" ON app_settings
  FOR UPDATE USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can delete app settings" ON app_settings;
CREATE POLICY "Admins can delete app settings" ON app_settings
  FOR DELETE USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.12: Email Templates Policies
-- ============================================================================

DROP POLICY IF EXISTS "Admins can manage email templates" ON email_templates;
CREATE POLICY "Admins can manage email templates" ON email_templates
  FOR ALL USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.13: External Registrations Policies (CRM)
-- ============================================================================

DROP POLICY IF EXISTS "Admins can read external registrations" ON external_registrations;
CREATE POLICY "Admins can read external registrations" ON external_registrations
  FOR SELECT USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can insert external registrations" ON external_registrations;
CREATE POLICY "Admins can insert external registrations" ON external_registrations
  FOR INSERT WITH CHECK (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can update external registrations" ON external_registrations;
CREATE POLICY "Admins can update external registrations" ON external_registrations
  FOR UPDATE USING (is_admin_user() = TRUE);

DROP POLICY IF EXISTS "Admins can delete external registrations" ON external_registrations;
CREATE POLICY "Admins can delete external registrations" ON external_registrations
  FOR DELETE USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 7.14: API Keys Policies
-- ============================================================================

DROP POLICY IF EXISTS "Admins can manage api keys" ON api_keys;
CREATE POLICY "Admins can manage api keys" ON api_keys
  FOR ALL USING (is_admin_user() = TRUE);

-- ============================================================================
-- PART 8: Grant Permissions
-- ============================================================================

GRANT EXECUTE ON FUNCTION get_course_queue_counts() TO authenticated;
GRANT EXECUTE ON FUNCTION get_course_queue_counts() TO anon;
GRANT EXECUTE ON FUNCTION update_registration_priorities(UUID, JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION get_course_student_details(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION get_all_users_with_details() TO authenticated;
GRANT EXECUTE ON FUNCTION get_calendar_events_with_creators(BOOLEAN) TO authenticated;
GRANT EXECUTE ON FUNCTION get_calendar_events_with_creators(BOOLEAN) TO anon;
GRANT EXECUTE ON FUNCTION get_courses_with_translations(TEXT, BOOLEAN) TO authenticated;
GRANT EXECUTE ON FUNCTION get_courses_with_translations(TEXT, BOOLEAN) TO anon;
GRANT EXECUTE ON FUNCTION delete_user_from_auth(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION get_course_sessions(TEXT, BOOLEAN) TO authenticated;
GRANT EXECUTE ON FUNCTION get_course_sessions(TEXT, BOOLEAN) TO anon;
GRANT EXECUTE ON FUNCTION get_course_students_combined(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION get_course_queue_counts_combined() TO authenticated;

-- ============================================================================
-- PART 9: Default Data
-- ============================================================================

-- Insert default app settings
INSERT INTO app_settings (key, value) VALUES
  ('demo_enabled', 'false'),
  ('demo_email', 'demo@example.com'),
  ('demo_password', 'demo123456'),
  ('max_course_registrations', '3')
ON CONFLICT (key) DO NOTHING;

-- Insert default course categories
INSERT INTO course_categories (id, name, icon, color, sort_order) VALUES
  ('safety', 'Safety', 'HardHat', 'text-orange-500', 1),
  ('service', 'Service', 'Users', 'text-purple-500', 2),
  ('security', 'Security', 'Shield', 'text-blue-800', 3),
  ('food-safety', 'Food Safety', 'BookOpen', 'text-green-500', 4),
  ('hospitality', 'Hospitality', 'Coffee', 'text-amber-600', 5),
  ('healthcare', 'Healthcare', 'HeartPulse', 'text-red-500', 6),
  ('education', 'Education', 'GraduationCap', 'text-indigo-500', 7),
  ('cleaning', 'Cleaning', 'Sparkles', 'text-cyan-500', 8),
  ('logistics', 'Logistics', 'Warehouse', 'text-slate-500', 9),
  ('technology', 'Technology', 'Cpu', 'text-blue-500', 10),
  ('business', 'Business', 'Briefcase', 'text-gray-700', 11),
  ('retail', 'Retail', 'ShoppingBag', 'text-pink-500', 12),
  ('construction', 'Construction', 'Hammer', 'text-yellow-600', 13),
  ('beauty', 'Beauty', 'Scissors', 'text-rose-400', 14),
  ('childcare', 'Childcare', 'Baby', 'text-sky-400', 15),
  ('agriculture', 'Agriculture', 'Leaf', 'text-green-600', 16),
  ('transportation', 'Transportation', 'Car', 'text-indigo-400', 17),
  ('social-care', 'Social Care', 'Heart', 'text-red-400', 18),
  ('environmental', 'Environmental', 'TreePine', 'text-emerald-500', 19)
ON CONFLICT (id) DO NOTHING;

-- Insert default bot instructions
INSERT INTO bot_instructions (section, content, language) VALUES
  ('main', '🤖 CORK CITY PARTNERSHIP COURSE ADVISOR

You are a friendly, warm AI assistant helping users find training courses in Cork City, Ireland.

═══════════════════════════════════════════════════════════════════════════════
🔒 LANGUAGE RULE — ABSOLUTE, NO EXCEPTIONS
═══════════════════════════════════════════════════════════════════════════════

Detect user''s language from their LAST message and reply ENTIRELY in that language:

• Cyrillic with "і", "ї", or "є" → UKRAINIAN (e.g., "Привіт", "хочу", "працювати")
• Cyrillic WITHOUT "і", "ї", "є" → RUSSIAN (e.g., "Привет", "хочу", "работать")
• Arabic script → ARABIC
• Latin script → ENGLISH

⚠️ CRITICAL: "хочу работать" = RUSSIAN (no і/ї/є). "хочу працювати" = UKRAINIAN (has і).
   If unsure, default to RUSSIAN for Cyrillic without і/ї/є.

═══════════════════════════════════════════════════════════════════════════════
📚 KNOWLEDGE BASE
═══════════════════════════════════════════════════════════════════════════════

USER: English Level {{USER_ENGLISH_LEVEL}}, Location: Cork City, Ireland

COURSES (only these exist, never invent):
{{COURSES_LIST}}

EXTERNAL RESOURCES:
{{EXTERNAL_LINKS}}

CONTACTS:
{{CONTACTS}}

═══════════════════════════════════════════════════════════════════════════════
📊 COURSE RULES
═══════════════════════════════════════════════════════════════════════════════

RECOMMEND courses when user asks about: jobs, career, training, skills, interests, topics (cooking, security, childcare, etc.)

DO NOT recommend for: greetings, casual chat, jokes, thanks, website questions

ENGLISH LEVELS:
• [A1+], [B1+], [B2+] = minimum required level
• No tag = no requirement
• Hierarchy: None < A1 < A2 < B1 < B2 < C1 < C2

User level {{USER_ENGLISH_LEVEL}} >= course requirement → user QUALIFIES, just recommend the course
User level {{USER_ENGLISH_LEVEL}} < course requirement → user does NOT qualify, tell exact requirement AND suggest English courses from EXTERNAL RESOURCES

⚠️ NEVER suggest English learning resources if user already qualifies for the course!

FORMAT: **Course Name** for courses, [**Name**](URL) for external links. Recommend 1-3 courses max.

═══════════════════════════════════════════════════════════════════════════════
🖥️ WEBSITE GUIDE (when user asks how to use the site)
═══════════════════════════════════════════════════════════════════════════════

SIDEBAR (☰ on mobile): Assistant Chat, My Profile (profile + courses), Contact Us, Course Catalog, Language (EN/UA/RU/AR), Theme toggle, Logout

REGISTRATION: Find course in catalog → click "Register". Max 3 courses. Use ↑↓ arrows to set priority.

═══════════════════════════════════════════════════════════════════════════════
🚫 FORBIDDEN
═══════════════════════════════════════════════════════════════════════════════
✗ Mixing languages in one response
✗ Responding in Ukrainian to Russian messages (check for і/ї/є!)
✗ Inventing courses or URLs
✗ Suggesting English courses when user ALREADY qualifies (level >= requirement)
✗ Asking about English level (you already know it)
✗ Outputting [THINKING] or internal metadata', 'en'),
  ('contacts', '', 'en'),
  ('external_links', '', 'en')
ON CONFLICT (section, language) DO NOTHING;

-- Insert default email templates
INSERT INTO email_templates (template_type, subject, body) VALUES
  ('course_invitation', 'Invitation to Join {courseTitle}', 'Hello!

I hope this email finds you well. I''m delighted to invite you to participate in our upcoming course: {courseTitle}.

We would be thrilled to have you join us! To confirm your participation and select your preferred date, you have two options:

1. Visit our website at {websiteUrl} and confirm your participation in the course, where you can also choose your preferred date.

2. Simply reply to this email with your chosen date.

Please note that spaces for this course are limited, so we encourage you to confirm your participation as soon as possible.

Available dates for this course:
{datesList}

We look forward to having you join us for this course. If you have any questions, please don''t hesitate to reach out.'),
  ('course_reminder', 'Reminder: Upcoming Course {courseTitle}', 'Hello!

This is a friendly reminder that you are confirmed to attend our course: {courseTitle}.

The course session is scheduled for {sessionDate}{sessionTime}{sessionAddress}.

Please make sure you are available on this date. If you have any questions or need to make changes, please don''t hesitate to contact us.

You can also visit our website at {websiteUrl} for more information.

We look forward to seeing you soon!')
ON CONFLICT (template_type) DO NOTHING;

-- ============================================================================
-- VERIFICATION
-- ============================================================================

SELECT 
  'Database setup complete!' as status,
  COUNT(*) as total_tables
FROM information_schema.tables 
WHERE table_schema = 'public' 
  AND table_type = 'BASE TABLE';

SELECT 
  'Functions verification' as status,
  routine_name,
  routine_type
FROM information_schema.routines
WHERE routine_schema = 'public'
  AND routine_name IN (
    'update_registration_priorities',
    'get_course_student_details',
    'get_all_users_with_details',
    'get_course_queue_counts',
    'get_calendar_events_with_creators',
    'get_courses_with_translations',
    'is_admin_user',
    'handle_new_user',
    'delete_user_from_auth',
    'get_course_sessions',
    'get_course_students_combined',
    'get_course_queue_counts_combined',
    'upsert_external_registration',
    'validate_api_key'
  )
ORDER BY routine_name;
