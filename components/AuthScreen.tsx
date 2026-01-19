import React, { useState } from 'react';
import { db } from '../services/db';
import { Loader2, Moon, Sun, Info, ArrowLeft, Globe, Shield } from 'lucide-react';
import { Language, Theme } from '../types';
import { TRANSLATIONS } from '../translations';
import { ContactModal } from './ContactModal';
import { emailSchema, validateData } from '../utils/validation';

interface AuthScreenProps {
  onLoginSuccess: () => void;
  language: Language;
  setLanguage: (lang: Language) => void;
  theme: Theme;
}

type AuthView = 'login' | 'forgotPassword';

export const AuthScreen: React.FC<AuthScreenProps> = ({ onLoginSuccess, language, setLanguage, theme }) => {
  const [authView, setAuthView] = useState<AuthView>('login');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);

  const t = TRANSLATIONS[language];
  const isRtl = language === 'ar';
  const [localTheme, setLocalTheme] = useState<Theme>(theme);
  const [showContactModal, setShowContactModal] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setIsLoading(true);
    setError(null);
    setSuccessMessage(null);

    try {
      // Валидация email
      const emailValidation = validateData(emailSchema, email.trim());
      if (!emailValidation.success) {
        setError(emailValidation.error);
        setIsLoading(false);
        return;
      }

      const validatedEmail = emailValidation.data;

      // Для входа - только проверка на наличие пароля
      if (!password || password.length === 0) {
        setError('Password is required');
        setIsLoading(false);
        return;
      }

      // Delay for effect
      await new Promise(r => setTimeout(r, 800));
      
      const { user, error } = await db.signIn(validatedEmail, password);
      if (error) {
        setError(error);
      } else if (user) {
        // Check if user is admin
        const profile = await db.getProfile();
        if (profile && profile.isAdmin) {
          onLoginSuccess();
        } else {
          // Sign out non-admin users
          await db.signOut();
          setError(language === 'ru' ? 'Доступ только для администраторов' : 
                   language === 'ua' ? 'Доступ лише для адміністраторів' :
                   language === 'ar' ? 'الوصول للمسؤولين فقط' :
                   'Admin access only');
        }
      }
    } catch (err) {
      setError("An unexpected error occurred");
    } finally {
      setIsLoading(false);
    }
  };

  const handleForgotPassword = async (e: React.FormEvent) => {
    e.preventDefault();
    setIsLoading(true);
    setError(null);
    setSuccessMessage(null);

    try {
      // Валидация email
      const emailValidation = validateData(emailSchema, email.trim());
      if (!emailValidation.success) {
        setError(emailValidation.error);
        setIsLoading(false);
        return;
      }

      await new Promise(r => setTimeout(r, 800));
      const { error } = await db.resetPassword(emailValidation.data);
      
      if (error) {
        setError(error);
      } else {
        setSuccessMessage(t.resetPasswordSuccess);
      }
    } catch (err) {
      setError("An unexpected error occurred");
    } finally {
      setIsLoading(false);
    }
  };

  const toggleTheme = () => {
    const newTheme = localTheme === 'light' ? 'dark' : 'light';
    setLocalTheme(newTheme);
    if (newTheme === 'dark') {
      document.documentElement.classList.add('dark');
    } else {
      document.documentElement.classList.remove('dark');
    }
    localStorage.setItem('theme', newTheme);
  };

  const switchView = (view: AuthView) => {
    setAuthView(view);
    setError(null);
    setSuccessMessage(null);
  };

  const renderForgotPasswordForm = () => (
    <form onSubmit={handleForgotPassword} className="space-y-3 sm:space-y-4">
      <div>
        <label className="block text-xs sm:text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">{t.emailLabel}</label>
        <input
          type="email"
          required
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          className="w-full px-3 sm:px-4 py-2 rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-400 dark:placeholder-gray-500 focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-600 focus:border-indigo-500 dark:focus:border-indigo-600 outline-none transition-all text-sm sm:text-base"
          placeholder="admin@example.com"
        />
      </div>

      <p className="text-xs sm:text-sm text-gray-500 dark:text-gray-400">
        {t.forgotPasswordDesc}
      </p>

      {error && (
        <div className="p-2 sm:p-3 bg-red-50 dark:bg-red-900/20 text-red-600 dark:text-red-400 text-xs sm:text-sm rounded-lg border border-red-100 dark:border-red-800">
          {error}
        </div>
      )}

      {successMessage && (
        <div className="p-2 sm:p-3 bg-green-50 dark:bg-green-900/20 text-green-600 dark:text-green-400 text-xs sm:text-sm rounded-lg border border-green-100 dark:border-green-800">
          {successMessage}
        </div>
      )}

      <button
        type="submit"
        disabled={isLoading}
        className="w-full bg-indigo-600 dark:bg-indigo-700 text-white py-2 sm:py-2.5 rounded-lg font-semibold hover:bg-indigo-700 dark:hover:bg-indigo-600 active:scale-[0.99] transition-all shadow-md flex justify-center items-center disabled:opacity-50 disabled:cursor-not-allowed text-sm sm:text-base"
      >
        {isLoading ? <Loader2 className="animate-spin w-5 h-5" /> : t.resetPasswordBtn}
      </button>

      <button
        type="button"
        onClick={() => switchView('login')}
          className="w-full flex items-center justify-center gap-2 text-xs sm:text-sm text-gray-600 dark:text-gray-400 hover:text-indigo-600 dark:hover:text-indigo-400 font-medium mt-2"
      >
        <ArrowLeft size={16} />
        {t.backToLogin}
      </button>
    </form>
  );

  const renderLoginForm = () => (
    <form onSubmit={handleSubmit} className="space-y-3 sm:space-y-4">
      <div>
        <label className="block text-xs sm:text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">{t.emailLabel}</label>
        <input
          type="email"
          required
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          className="w-full px-3 sm:px-4 py-2 rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-400 dark:placeholder-gray-500 focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-600 focus:border-indigo-500 dark:focus:border-indigo-600 outline-none transition-all text-sm sm:text-base"
          placeholder="admin@example.com"
        />
      </div>
      
      <div>
        <div className="flex items-center justify-between mb-1">
          <label className="block text-xs sm:text-sm font-medium text-gray-700 dark:text-gray-300">{t.passwordLabel}</label>
          <button
            type="button"
            onClick={() => switchView('forgotPassword')}
            className="text-[10px] sm:text-xs text-indigo-600 dark:text-indigo-400 hover:text-indigo-800 dark:hover:text-indigo-300 font-medium"
          >
            {t.forgotPassword}
          </button>
        </div>
        <input
          type="password"
          required
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          className="w-full px-3 sm:px-4 py-2 rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-400 dark:placeholder-gray-500 focus:ring-2 focus:ring-indigo-500 dark:focus:ring-indigo-600 focus:border-indigo-500 dark:focus:border-indigo-600 outline-none transition-all text-sm sm:text-base"
          placeholder="••••••••"
        />
      </div>

      {error && (
        <div className="p-2 sm:p-3 bg-red-50 dark:bg-red-900/20 text-red-600 dark:text-red-400 text-xs sm:text-sm rounded-lg border border-red-100 dark:border-red-800">
          {error}
        </div>
      )}

      <button
        type="submit"
        disabled={isLoading}
        className="w-full bg-indigo-600 dark:bg-indigo-700 text-white py-2 sm:py-2.5 rounded-lg font-semibold hover:bg-indigo-700 dark:hover:bg-indigo-600 active:scale-[0.99] transition-all shadow-md flex justify-center items-center disabled:opacity-50 disabled:cursor-not-allowed text-sm sm:text-base"
      >
        {isLoading ? <Loader2 className="animate-spin w-5 h-5" /> : t.signInBtn}
      </button>
    </form>
  );

  const getTitle = () => {
    if (authView === 'forgotPassword') return t.forgotPasswordTitle;
    return language === 'ru' ? 'Вход для администраторов' : 
           language === 'ua' ? 'Вхід для адміністраторів' :
           language === 'ar' ? 'تسجيل دخول المسؤول' :
           'Admin Login';
  };

  const getSubtitle = () => {
    if (authView === 'forgotPassword') return t.forgotPasswordDesc;
    return language === 'ru' ? 'CRM система управления курсами' : 
           language === 'ua' ? 'CRM система управління курсами' :
           language === 'ar' ? 'نظام إدارة الدورات CRM' :
           'Course Management CRM System';
  };

  return (
    <>
    <div 
      className="bg-gradient-to-br from-indigo-50 to-gray-100 dark:from-gray-900 dark:to-gray-800 flex flex-col overflow-y-auto overflow-x-hidden" 
      dir={isRtl ? 'rtl' : 'ltr'} 
      style={{ 
        paddingBottom: 'env(safe-area-inset-bottom, 0px)',
        WebkitOverflowScrolling: 'touch',
        touchAction: 'pan-y',
        overscrollBehavior: 'contain',
        position: 'fixed',
        top: 0,
        left: 0,
        right: 0,
        bottom: 0,
        width: '100%',
        height: '100dvh'
      }}
    >
      
      {/* Top Bar with Language & Theme */}
      <div className="w-full bg-white/80 dark:bg-gray-800/80 backdrop-blur-sm border-b border-gray-200 dark:border-gray-700 px-3 sm:px-4 py-2 sm:py-3 flex items-center justify-between flex-shrink-0">
        <div className="flex items-center gap-2">
          <Globe 
            size={18} 
            className="text-gray-500 dark:text-gray-400 flex-shrink-0" 
            aria-hidden="true"
          />
          <div className="flex gap-1.5">
            {(['en', 'ua', 'ru', 'ar'] as Language[]).map((lang) => {
              const langLabels: Record<string, string> = {
                en: 'English',
                ua: 'Українська',
                ru: 'Русский',
                ar: 'العربية'
              };
              return (
                <button
                  key={lang}
                  onClick={() => setLanguage(lang)}
                  className={`w-9 h-9 text-xs font-bold rounded-lg transition-all border ${
                    language === lang 
                      ? 'bg-indigo-600 dark:bg-indigo-700 text-white border-indigo-600 dark:border-indigo-700 shadow-md' 
                      : 'bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300 border-gray-200 dark:border-gray-600 hover:bg-indigo-50 dark:hover:bg-indigo-900/20 hover:text-indigo-700 dark:hover:text-indigo-400 hover:border-indigo-300 dark:hover:border-indigo-700'
                  }`}
                  title={langLabels[lang]}
                  aria-label={`Switch to ${langLabels[lang]}`}
                >
                  {lang.toUpperCase()}
                </button>
              );
            })}
          </div>
        </div>
        <div className="flex gap-2">
          <button
            onClick={() => setShowContactModal(true)}
            className="p-2.5 rounded-lg bg-gray-100 dark:bg-gray-700 text-indigo-600 dark:text-indigo-400 hover:bg-gray-200 dark:hover:bg-gray-600 transition-colors"
            title={t.contactInfo}
          >
            <Info size={20} />
          </button>
          <button
            onClick={toggleTheme}
            className="p-2.5 rounded-lg bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-400 hover:bg-gray-200 dark:hover:bg-gray-600 transition-colors"
            title={localTheme === 'light' ? 'Switch to dark mode' : 'Switch to light mode'}
          >
            {localTheme === 'light' ? <Moon size={20} /> : <Sun size={20} />}
          </button>
        </div>
      </div>

      {/* Main Content */}
      <div className="flex-1 flex flex-col justify-center items-center p-2 sm:p-4 py-2 sm:py-4 min-h-0 w-full overflow-y-auto">

      <div className="w-full max-w-md bg-white dark:bg-gray-800 rounded-2xl shadow-xl p-4 sm:p-6 md:p-8 pb-4 sm:pb-6 md:pb-8 border border-gray-100 dark:border-gray-700">
        <div className="flex flex-col items-center mb-4 sm:mb-6 md:mb-8">
          <div className="p-3 bg-indigo-100 dark:bg-indigo-900/50 rounded-full mb-3">
            <Shield size={32} className="text-indigo-600 dark:text-indigo-400" />
          </div>
          <h1 className="text-lg sm:text-xl md:text-2xl font-bold text-indigo-700 dark:text-indigo-400">{t.orgName}</h1>
          <p className="text-xs sm:text-sm text-gray-500 dark:text-gray-400 mb-2 sm:mb-3">{getSubtitle()}</p>
          <h2 className="text-sm sm:text-base md:text-lg font-medium text-gray-600 dark:text-gray-300">{getTitle()}</h2>
        </div>

        {authView === 'forgotPassword' ? renderForgotPasswordForm() : renderLoginForm()}
      </div>
      
      {/* Footer with organization name */}
      <div className="mt-2 sm:mt-3 mb-2 text-center text-xs sm:text-sm text-gray-500 dark:text-gray-400" style={{ paddingBottom: 'env(safe-area-inset-bottom, 0px)' }}>
        &copy; {new Date().getFullYear()} {t.orgName}. All rights reserved.
      </div>
      </div>
    </div>
    
    <ContactModal 
      isOpen={showContactModal}
      onClose={() => setShowContactModal(false)}
      language={language}
    />
    </>
  );
};
