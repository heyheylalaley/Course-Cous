-- ============================================================================
-- CRM Additional Functions for External Registrations Management
-- ============================================================================
-- These functions extend the existing system to work with external_registrations
-- Run this after supabase-crm-complete-schema.sql
-- ============================================================================

-- Function to set invite status (works with both internal and external registrations)
CREATE OR REPLACE FUNCTION set_user_invite_universal(
  p_registration_id UUID,
  p_course_id TEXT,
  p_is_invited BOOLEAN,
  p_is_external BOOLEAN DEFAULT FALSE
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Check if user is admin
  IF NOT EXISTS (
    SELECT 1 FROM profiles
    WHERE id = auth.uid()
    AND is_admin = TRUE
  ) THEN
    RAISE EXCEPTION 'Admin access required';
  END IF;

  IF p_is_external THEN
    -- Update external registration
    UPDATE external_registrations
    SET 
      is_invited = p_is_invited,
      invited_at = CASE WHEN p_is_invited THEN NOW() ELSE NULL END
    WHERE id = p_registration_id
      AND course_id = p_course_id;
  ELSE
    -- Update internal registration
    UPDATE registrations
    SET 
      is_invited = p_is_invited,
      invited_at = CASE WHEN p_is_invited THEN NOW() ELSE NULL END
    WHERE user_id = p_registration_id
      AND course_id = p_course_id;
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION set_user_invite_universal(UUID, TEXT, BOOLEAN, BOOLEAN) TO authenticated;

-- Function to assign session (works with both internal and external registrations)
CREATE OR REPLACE FUNCTION assign_user_session_universal(
  p_registration_id UUID,
  p_course_id TEXT,
  p_session_id UUID,
  p_is_external BOOLEAN DEFAULT FALSE
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Check if user is admin
  IF NOT EXISTS (
    SELECT 1 FROM profiles
    WHERE id = auth.uid()
    AND is_admin = TRUE
  ) THEN
    RAISE EXCEPTION 'Admin access required';
  END IF;

  IF p_is_external THEN
    -- Update external registration
    UPDATE external_registrations
    SET assigned_session_id = p_session_id
    WHERE id = p_registration_id
      AND course_id = p_course_id;
  ELSE
    -- Update internal registration
    UPDATE registrations
    SET assigned_session_id = p_session_id
    WHERE user_id = p_registration_id
      AND course_id = p_course_id;
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION assign_user_session_universal(UUID, TEXT, UUID, BOOLEAN) TO authenticated;

-- Function to remove registration (works with both internal and external registrations)
CREATE OR REPLACE FUNCTION remove_registration_universal(
  p_registration_id UUID,
  p_course_id TEXT,
  p_is_external BOOLEAN DEFAULT FALSE
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_email TEXT;
  v_user_id UUID;
BEGIN
  -- Check if user is admin
  IF NOT EXISTS (
    SELECT 1 FROM profiles
    WHERE id = auth.uid()
    AND is_admin = TRUE
  ) THEN
    RAISE EXCEPTION 'Admin access required';
  END IF;

  IF p_is_external THEN
    -- Get email for priority recalculation
    SELECT email INTO v_email
    FROM external_registrations
    WHERE id = p_registration_id
      AND course_id = p_course_id;
    
    -- Delete external registration
    DELETE FROM external_registrations
    WHERE id = p_registration_id
      AND course_id = p_course_id;
    
    -- Recalculate priorities for remaining external registrations
    IF v_email IS NOT NULL THEN
      UPDATE external_registrations
      SET priority = subq.new_priority
      FROM (
        SELECT 
          id,
          ROW_NUMBER() OVER (ORDER BY priority, registered_at) as new_priority
        FROM external_registrations
        WHERE email = v_email
      ) subq
      WHERE external_registrations.id = subq.id;
    END IF;
  ELSE
    -- Get user_id for priority recalculation
    v_user_id := p_registration_id;
    
    -- Delete internal registration
    DELETE FROM registrations
    WHERE user_id = p_registration_id
      AND course_id = p_course_id;
    
    -- Recalculate priorities for remaining registrations
    IF v_user_id IS NOT NULL THEN
      -- Get remaining registrations
      WITH remaining_regs AS (
        SELECT course_id, priority
        FROM registrations
        WHERE user_id = v_user_id
        ORDER BY priority, registered_at
      ),
      new_priorities AS (
        SELECT 
          course_id,
          ROW_NUMBER() OVER (ORDER BY priority, registered_at) as new_priority
        FROM remaining_regs
      )
      UPDATE registrations r
      SET priority = np.new_priority
      FROM new_priorities np
      WHERE r.user_id = v_user_id
        AND r.course_id = np.course_id;
    END IF;
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION remove_registration_universal(UUID, TEXT, BOOLEAN) TO authenticated;

-- Update get_course_sessions to include external registrations in enrollment count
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
      -- Count internal registrations
      SELECT COUNT(*)
      FROM registrations r
      WHERE (r.assigned_session_id = cs.id OR r.user_selected_session_id = cs.id)
        AND r.course_id = cs.course_id
    ) + (
      -- Count external registrations
      SELECT COUNT(*)
      FROM external_registrations er
      WHERE (er.assigned_session_id = cs.id OR er.user_selected_session_id = cs.id)
        AND er.course_id = cs.course_id
    ) as current_enrollment,
    cs.created_at,
    cs.updated_at
  FROM course_sessions cs
  WHERE cs.course_id = p_course_id
    AND (p_include_archived = TRUE OR cs.status = 'active')
  ORDER BY cs.session_date ASC;
END;
$$;
