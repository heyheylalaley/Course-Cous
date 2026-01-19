export interface Course {
  id: string;
  title: string;
  category: string;
  description: string;
  difficulty: 'Beginner' | 'Intermediate' | 'Advanced';
  nextCourseDate?: string; // ISO date string (YYYY-MM-DD) for when the next course session starts
  minEnglishLevel?: EnglishLevel; // Minimum English level required for this course
  isActive?: boolean; // Whether the course is active and visible
  createdAt?: Date;
  updatedAt?: Date;
}

export interface Message {
  id: string;
  role: 'user' | 'model';
  content: string;
  timestamp: Date;
  isStreaming?: boolean;
  isError?: boolean;
}

export interface ChatState {
  messages: Message[];
  isLoading: boolean;
  error: string | null;
}

export type EnglishLevel = 'None' | 'A1' | 'A2' | 'B1' | 'B2' | 'C1' | 'C2';
export type Language = 'en' | 'ua' | 'ru' | 'ar';
export type Theme = 'light' | 'dark';

export interface UserProfile {
  id: string;
  email: string;
  englishLevel: EnglishLevel;
  name?: string; // Deprecated - use firstName and lastName instead
  firstName?: string;
  lastName?: string;
  mobileNumber?: string;
  address?: string;
  eircode?: string;
  dateOfBirth?: string; // ISO date string (YYYY-MM-DD)
  isAdmin?: boolean; // Admin access flag
  ldcRef?: string; // LDC Reference (admin only)
  irisId?: string; // IRIS ID (admin only)
  source?: 'web' | 'ms_forms' | 'manual'; // Where the user came from
  preferredLanguage?: Language; // User's preferred communication language
}

export interface AdminCourseStats {
  courseId: string;
  courseTitle: string;
  registrantCount: number;
}

export interface AdminStudentDetail {
  userId: string;
  email: string;
  firstName?: string;
  lastName?: string;
  mobileNumber?: string;
  address?: string;
  eircode?: string;
  dateOfBirth?: string;
  englishLevel: EnglishLevel;
  registeredAt: Date;
  priority: number;
  isCompleted?: boolean; // Whether admin marked this course as completed for this user
  completedAt?: Date;
  ldcRef?: string; // LDC Reference (admin only)
  irisId?: string; // IRIS ID (admin only)
  // Enrollment management fields
  isInvited?: boolean; // Whether admin has invited user to select a date
  invitedAt?: Date; // When the user was invited
  assignedSessionId?: string; // Session ID assigned by admin (takes priority)
  assignedSessionDate?: string; // Date of admin-assigned session
  userSelectedSessionId?: string; // Session ID selected by user
  userSelectedSessionDate?: string; // Date of user-selected session
  // CRM fields for MS Forms integration
  courseLanguage?: string; // Language the course is taught in (English, Ukrainian, Arabic, etc.)
  source?: 'web' | 'ms_forms' | 'manual'; // Where the registration came from
}

export interface Registration {
  courseId: string;
  registeredAt: Date;
  priority?: number; // 1 = highest priority, 2, 3
  language?: string; // Language the course is taught in
  // Enrollment management fields
  isInvited?: boolean; // Whether admin has invited user to select a date
  invitedAt?: Date; // When the user was invited
  assignedSessionId?: string; // Session ID assigned by admin (takes priority)
  assignedSessionDate?: string; // Date of admin-assigned session (YYYY-MM-DD)
  userSelectedSessionId?: string; // Session ID selected by user
  userSelectedSessionDate?: string; // Date of user-selected session (YYYY-MM-DD)
}

export interface CourseQueue {
  courseId: string;
  queueLength: number; // number of people in queue
}

export interface CourseCompletion {
  userId: string;
  courseId: string;
  completedAt: Date;
  markedBy?: string; // Admin who marked it as completed
}

export interface AdminUserDetail {
  userId: string;
  email: string;
  firstName?: string;
  lastName?: string;
  mobileNumber?: string;
  address?: string;
  eircode?: string;
  dateOfBirth?: string;
  englishLevel: EnglishLevel;
  isAdmin?: boolean;
  createdAt?: Date;
  registeredCourses: string[]; // Course IDs the user is registered for
  completedCourses: string[]; // Course IDs marked as completed
  isProfileComplete: boolean;
  ldcRef?: string; // LDC Reference (admin only)
  irisId?: string; // IRIS ID (admin only)
}

export interface CourseCategory {
  id: string;
  name: string;
  icon: string; // lucide-react icon name
  color: string; // Tailwind color class (e.g., "text-blue-500")
  sortOrder?: number;
  createdAt?: Date;
}

export interface CalendarEvent {
  id: string;
  title: string;
  description?: string;
  icon: string; // lucide-react icon name
  eventDate: string; // ISO date string (YYYY-MM-DD)
  eventTime?: string; // Time string (HH:MM format)
  externalLink?: string; // Optional external link to external resource
  isPublic: boolean; // false = only admins can see
  createdBy?: string;
  createdByName?: string; // Full name of the creator (first_name + last_name)
  createdByEmail?: string; // Email of the creator
  createdAt?: Date;
  updatedAt?: Date;
}

// Enrollment Management Types
export interface CourseSession {
  id: string;
  courseId: string;
  sessionDate: string; // ISO date string (YYYY-MM-DD)
  maxCapacity: number;
  status: 'active' | 'archived';
  address?: string; // Address where the course session will take place
  sessionTime?: string; // Time when the course session starts (format: HH:MM)
  currentEnrollment?: number; // Number of users assigned/selected for this session
  createdAt?: Date;
  updatedAt?: Date;
}

export interface SessionWithAvailability {
  id: string;
  sessionDate: string; // ISO date string (YYYY-MM-DD)
  maxCapacity: number;
  currentEnrollment: number;
  isAvailable: boolean; // true if currentEnrollment < maxCapacity
}

// ============================================================================
// CRM / Microsoft Forms Integration Types
// ============================================================================

export type RegistrationSource = 'web' | 'ms_forms' | 'manual';

export interface ExternalRegistration {
  id: string;
  email: string;
  firstName?: string;
  lastName?: string;
  mobileNumber?: string;
  address?: string;
  eircode?: string;
  dateOfBirth?: string;
  englishLevel: EnglishLevel;
  preferredLanguage?: Language; // User's preferred communication language
  courseId: string;
  courseLanguage: string; // Language the course is taught in
  priority: number;
  msFormsResponseId?: string; // ID from Microsoft Forms response
  source: RegistrationSource;
  registeredAt: Date;
  createdAt?: Date;
  updatedAt?: Date;
  // Enrollment fields
  isInvited?: boolean;
  invitedAt?: Date;
  assignedSessionId?: string;
  userSelectedSessionId?: string;
  // Completion tracking
  isCompleted?: boolean;
  completedAt?: Date;
}

export interface CourseQueueWithLanguage {
  courseId: string;
  courseLanguage: string;
  queueLength: number;
}

export interface AdminCourseStatsWithLanguage {
  courseId: string;
  courseTitle: string;
  courseLanguage: string;
  registrantCount: number;
}

// Combined student type that works with both internal and external registrations
export interface CombinedStudentDetail {
  id: string; // Can be user_id for internal or external_registration.id for external
  email: string;
  firstName?: string;
  lastName?: string;
  mobileNumber?: string;
  address?: string;
  eircode?: string;
  dateOfBirth?: string;
  englishLevel: EnglishLevel;
  courseLanguage: string;
  registeredAt: Date;
  priority: number;
  source: RegistrationSource;
  isInvited?: boolean;
  invitedAt?: Date;
  assignedSessionId?: string;
  assignedSessionDate?: string;
  userSelectedSessionId?: string;
  userSelectedSessionDate?: string;
  isCompleted?: boolean;
  completedAt?: Date;
  ldcRef?: string; // Only for internal users
  irisId?: string; // Only for internal users
}