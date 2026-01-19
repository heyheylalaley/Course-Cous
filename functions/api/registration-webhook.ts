/**
 * Cloudflare Pages Function для приема регистраций из Microsoft Forms через Power Automate
 * 
 * Этот файл должен быть в папке: functions/api/registration-webhook.ts
 * 
 * После деплоя, webhook будет доступен по:
 * https://ccplearn.pages.dev/api/registration-webhook
 * 
 * Power Automate будет отправлять POST запросы на этот URL
 */

import { createClient } from '@supabase/supabase-js';

interface RegistrationPayload {
  // User information from MS Forms
  email: string;
  firstName?: string;
  lastName?: string;
  mobileNumber?: string;
  address?: string;
  eircode?: string;
  dateOfBirth?: string; // ISO format: YYYY-MM-DD
  englishLevel?: string;
  preferredLanguage?: string; // en, ua, ru, ar
  
  // Course registrations - can be a single course or multiple separated by ;
  // Example: "SafePass (English);SafePass (Arabic);SafePass (Ukrainian);"
  courses: string;
  
  // MS Forms metadata
  responseId?: string;
  submittedAt?: string;
}

interface ParsedCourse {
  courseId: string;
  language: string;
}

/**
 * Parses course string into individual courses with languages
 * Input: "SafePass (English);SafePass (Arabic);SafePass (Ukrainian);"
 * Output: [
 *   { courseId: "safepass", language: "English" },
 *   { courseId: "safepass", language: "Arabic" },
 *   { courseId: "safepass", language: "Ukrainian" }
 * ]
 */
function parseCourses(coursesString: string): ParsedCourse[] {
  if (!coursesString || typeof coursesString !== 'string') {
    return [];
  }

  const courses: ParsedCourse[] = [];
  
  // Split by semicolon and process each course
  const courseEntries = coursesString.split(';').filter(s => s.trim());
  
  for (const entry of courseEntries) {
    const trimmed = entry.trim();
    if (!trimmed) continue;
    
    // Match pattern: "Course Name (Language)" or just "Course Name"
    const match = trimmed.match(/^(.+?)\s*\(([^)]+)\)\s*$/);
    
    if (match) {
      // Has language in parentheses
      const courseName = match[1].trim();
      const language = match[2].trim();
      
      courses.push({
        courseId: courseNameToId(courseName),
        language: language
      });
    } else {
      // No language specified, default to English
      courses.push({
        courseId: courseNameToId(trimmed),
        language: 'English'
      });
    }
  }
  
  return courses;
}

/**
 * Converts course name to a standardized ID
 * "SafePass" -> "safepass"
 * "Manual Handling" -> "manual-handling"
 */
function courseNameToId(name: string): string {
  return name
    .toLowerCase()
    .replace(/[^a-z0-9\s-]/g, '') // Remove special chars
    .replace(/\s+/g, '-')          // Replace spaces with hyphens
    .replace(/-+/g, '-')           // Remove multiple hyphens
    .replace(/^-|-$/g, '');        // Remove leading/trailing hyphens
}

/**
 * Validates the API key from the request header
 */
async function validateApiKey(apiKey: string | null, supabase: any): Promise<boolean> {
  if (!apiKey) return false;
  
  try {
    const { data, error } = await supabase.rpc('validate_api_key', { p_api_key: apiKey });
    if (error) {
      console.error('API key validation error:', error);
      return false;
    }
    return data === true;
  } catch (err) {
    console.error('API key validation exception:', err);
    return false;
  }
}

/**
 * Maps English level from MS Forms to our standardized levels
 */
function mapEnglishLevel(level: string | undefined): string {
  if (!level) return 'None';
  
  const levelMap: Record<string, string> = {
    'none': 'None',
    'no english': 'None',
    'beginner': 'A1',
    'elementary': 'A1',
    'a1': 'A1',
    'pre-intermediate': 'A2',
    'a2': 'A2',
    'intermediate': 'B1',
    'b1': 'B1',
    'upper-intermediate': 'B2',
    'b2': 'B2',
    'advanced': 'C1',
    'c1': 'C1',
    'proficient': 'C2',
    'c2': 'C2',
    'native': 'C2'
  };
  
  const normalized = level.toLowerCase().trim();
  return levelMap[normalized] || 'None';
}

export async function onRequest(context: any) {
  const { request, env } = context;
  
  // Only allow POST requests
  if (request.method !== 'POST') {
    return new Response(JSON.stringify({ 
      error: 'Method not allowed',
      message: 'Only POST requests are accepted'
    }), { 
      status: 405,
      headers: { 
        'Content-Type': 'application/json',
        'Allow': 'POST'
      }
    });
  }

  // Get environment variables
  const SUPABASE_URL = env.SUPABASE_URL;
  const SUPABASE_SERVICE_KEY = env.SUPABASE_SERVICE_KEY; // Service role key for bypassing RLS
  
  if (!SUPABASE_URL || !SUPABASE_SERVICE_KEY) {
    console.error('Missing Supabase configuration');
    return new Response(JSON.stringify({ 
      error: 'Server configuration error',
      message: 'Supabase credentials not configured'
    }), { 
      status: 500,
      headers: { 'Content-Type': 'application/json' }
    });
  }

  // Create Supabase client with service role key
  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY, {
    auth: {
      autoRefreshToken: false,
      persistSession: false
    }
  });

  // Validate API key
  const apiKey = request.headers.get('X-API-Key') || request.headers.get('Authorization')?.replace('Bearer ', '');
  
  const isValidKey = await validateApiKey(apiKey, supabase);
  if (!isValidKey) {
    return new Response(JSON.stringify({ 
      error: 'Unauthorized',
      message: 'Invalid or missing API key'
    }), { 
      status: 401,
      headers: { 'Content-Type': 'application/json' }
    });
  }

  try {
    // Parse request body
    const payload: RegistrationPayload = await request.json();
    
    // Validate required fields
    if (!payload.email) {
      return new Response(JSON.stringify({ 
        error: 'Bad Request',
        message: 'Email is required'
      }), { 
        status: 400,
        headers: { 'Content-Type': 'application/json' }
      });
    }

    if (!payload.courses) {
      return new Response(JSON.stringify({ 
        error: 'Bad Request',
        message: 'At least one course is required'
      }), { 
        status: 400,
        headers: { 'Content-Type': 'application/json' }
      });
    }

    // Parse courses from the string
    const parsedCourses = parseCourses(payload.courses);
    
    if (parsedCourses.length === 0) {
      return new Response(JSON.stringify({ 
        error: 'Bad Request',
        message: 'No valid courses found in the registration'
      }), { 
        status: 400,
        headers: { 'Content-Type': 'application/json' }
      });
    }

    // Parse date of birth if provided
    let dateOfBirth: string | null = null;
    if (payload.dateOfBirth) {
      try {
        const date = new Date(payload.dateOfBirth);
        if (!isNaN(date.getTime())) {
          dateOfBirth = date.toISOString().split('T')[0]; // YYYY-MM-DD
        }
      } catch (e) {
        console.warn('Invalid date of birth:', payload.dateOfBirth);
      }
    }

    // Map English level
    const englishLevel = mapEnglishLevel(payload.englishLevel);

    // Create registrations for each course
    const results: Array<{ courseId: string; language: string; registrationId: string | null; error?: string }> = [];
    
    for (const course of parsedCourses) {
      try {
        const { data, error } = await supabase.rpc('upsert_external_registration', {
          p_email: payload.email.trim().toLowerCase(),
          p_first_name: payload.firstName?.trim() || null,
          p_last_name: payload.lastName?.trim() || null,
          p_mobile_number: payload.mobileNumber?.trim() || null,
          p_address: payload.address?.trim() || null,
          p_eircode: payload.eircode?.trim() || null,
          p_date_of_birth: dateOfBirth,
          p_english_level: englishLevel,
          p_preferred_language: payload.preferredLanguage || 'en',
          p_course_id: course.courseId,
          p_course_language: course.language,
          p_ms_forms_response_id: payload.responseId || null
        });

        if (error) {
          console.error(`Error creating registration for ${course.courseId} (${course.language}):`, error);
          results.push({
            courseId: course.courseId,
            language: course.language,
            registrationId: null,
            error: error.message
          });
        } else {
          results.push({
            courseId: course.courseId,
            language: course.language,
            registrationId: data
          });
        }
      } catch (err: any) {
        console.error(`Exception creating registration for ${course.courseId} (${course.language}):`, err);
        results.push({
          courseId: course.courseId,
          language: course.language,
          registrationId: null,
          error: err.message || 'Unknown error'
        });
      }
    }

    // Check if any registrations succeeded
    const successCount = results.filter(r => r.registrationId !== null).length;
    const errorCount = results.filter(r => r.registrationId === null).length;

    if (successCount === 0) {
      return new Response(JSON.stringify({ 
        success: false,
        message: 'All registrations failed',
        results
      }), { 
        status: 500,
        headers: { 'Content-Type': 'application/json' }
      });
    }

    return new Response(JSON.stringify({ 
      success: true,
      message: `Successfully created ${successCount} registration(s)${errorCount > 0 ? `, ${errorCount} failed` : ''}`,
      email: payload.email,
      coursesProcessed: parsedCourses.length,
      results
    }), { 
      status: 200,
      headers: { 'Content-Type': 'application/json' }
    });

  } catch (error: any) {
    console.error('Registration webhook error:', error);
    return new Response(JSON.stringify({ 
      error: 'Internal Server Error',
      message: error.message || 'An unexpected error occurred'
    }), { 
      status: 500,
      headers: { 'Content-Type': 'application/json' }
    });
  }
}
