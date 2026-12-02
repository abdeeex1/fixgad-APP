import {
  createContext,
  PropsWithChildren,
  useContext,
  useEffect,
  useState,
} from 'react';
import type { Session } from '@supabase/supabase-js';
import * as Linking from 'expo-linking';
import { supabase } from '../services/supabase';

export type AccountMode = 'customer' | 'hrayfi';
export type HrayfiApplicationStatus =
  | 'none'
  | 'pending'
  | 'under_review'
  | 'approved'
  | 'rejected';
export type HrayfiApplicationDraft = {
  legalName: string;
  phone: string;
  city: string;
  profession: string;
  yearsExperience: number;
  categoryId: string;
  tradeId: string;
};
type AuthContextValue = {
  session: Session | null;
  loading: boolean;
  mode: AccountMode;
  hrayfiApplication: HrayfiApplicationStatus;
  hrayfiApproved: boolean;
  signIn: (email: string, password: string) => Promise<string | null>;
  signUp: (
    email: string,
    password: string,
    accountRole?: AccountMode,
  ) => Promise<{ error: string | null; authenticated: boolean }>;
  signOut: () => Promise<void>;
  resetPassword: (email: string) => Promise<string | null>;
  setMode: (mode: AccountMode) => void;
  refreshHrayfiStatus: () => Promise<void>;
  saveHrayfiApplicationDraft: (
    draft: HrayfiApplicationDraft,
  ) => Promise<string | null>;
  applyForHrayfi: (
    motivation?: string,
  ) => Promise<{
    error: string | null;
    reference: string | null;
    submittedAt: string | null;
  }>;
};
const AuthContext = createContext<AuthContextValue | null>(null);

export function AuthProvider({ children }: PropsWithChildren) {
  const [session, setSession] = useState<Session | null>(null);
  const [loading, setLoading] = useState(true);
  const [mode, setMode] = useState<AccountMode>('customer');
  const [hrayfiApplication, setHrayfiApplication] =
    useState<HrayfiApplicationStatus>('none');
  const [hrayfiApproved, setHrayfiApproved] = useState(false);

  const refreshHrayfiStatus = async () => {
    if (!supabase || !session) {
      setHrayfiApplication('none');
      setHrayfiApproved(false);
      return;
    }

    const [applicationResult, approvalResult] = await Promise.all([
      supabase
        .from('hrayfi_applications')
        .select('status, reviewed_at')
        .eq('profile_id', session.user.id)
        .maybeSingle(),
      supabase.rpc('is_approved_hrayfi'),
    ]);

    if (!applicationResult.error && applicationResult.data) {
      const status = applicationResult.data.status as
        | 'draft'
        | 'pending'
        | 'approved'
        | 'rejected';
      if (status === 'draft') setHrayfiApplication('none');
      else if (
        status === 'pending' &&
        applicationResult.data.reviewed_at !== null
      )
        setHrayfiApplication('under_review');
      else setHrayfiApplication(status);
    } else if (applicationResult.error) {
      setHrayfiApplication('none');
    }

    setHrayfiApproved(
      !approvalResult.error && approvalResult.data === true,
    );
  };

  useEffect(() => {
    let mounted = true;
    if (!supabase) {
      Promise.resolve().then(() => {
        if (mounted) setLoading(false);
      });
      return;
    }
    supabase.auth.getSession().then(({ data }) => {
      if (mounted) setSession(data.session);
      setLoading(false);
    });
    const { data } = supabase.auth.onAuthStateChange((_event, nextSession) => {
      if (mounted) setSession(nextSession);
    });
    return () => {
      mounted = false;
      data.subscription.unsubscribe();
    };
  }, []);

  useEffect(() => {
    void Promise.resolve().then(() => {
      if (session) return refreshHrayfiStatus();
      setHrayfiApplication('none');
      setHrayfiApproved(false);
      return undefined;
    });
    // Session changes trigger a backend-authoritative status refresh.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [session]);

  const signIn = async (email: string, password: string) => {
    if (!supabase) {
      return 'Authentication requires Supabase configuration.';
    }
    const { data, error } = await supabase.auth.signInWithPassword({
      email,
      password,
    });
    if (error) return error.message;
    if (!data.session) return 'Sign-in completed without an active session.';
    setSession(data.session);
    return null;
  };
  const signUp = async (
    email: string,
    password: string,
    accountRole: AccountMode = 'customer',
  ) => {
    if (!supabase) {
      return 'Authentication requires Supabase configuration.';
    }
    const redirectTo = Linking.createURL('/(auth)/confirm');
    const { data, error } = await supabase.auth.signUp({
      email,
      password,
      options: {
        emailRedirectTo: redirectTo,
        data: {
          locale: 'ar',
          account_role: 'customer',
          hrayfi_application: 'none',
        },
      },
    });
    if (error) return { error: error.message, authenticated: false };
    if (data.session) setSession(data.session);
    return { error: null, authenticated: data.session !== null };
  };
  const signOut = async () => {
    if (supabase) await supabase.auth.signOut();
    setSession(null);
    setMode('customer');
  };
  const resetPassword = async (email: string) => {
    if (!supabase) return 'Password reset requires Supabase configuration.';
    const redirectTo = Linking.createURL('/(auth)/reset');
    const { error } = await supabase.auth.resetPasswordForEmail(email, {
      redirectTo,
    });
    return error?.message ?? null;
  };

  return (
    <AuthContext.Provider
      value={{
        session,
        loading,
        mode,
        hrayfiApplication,
        hrayfiApproved,
        signIn,
        signUp,
        signOut,
        resetPassword,
        setMode: (next) => setMode(hrayfiApproved ? next : 'customer'),
        refreshHrayfiStatus,
        saveHrayfiApplicationDraft: async (draft) => {
          if (!supabase) {
            return 'خدمة التحقق مازال ما واجداش.';
          }
          if (!session) return 'دخل لحسابك قبل ما تقدم.';
          const { error } = await supabase.rpc(
            'save_hrayfi_application_draft',
            {
              p_legal_name: draft.legalName,
              p_contact_phone: draft.phone,
              p_city: draft.city,
              p_profession: draft.profession,
              p_years_experience: draft.yearsExperience,
              p_category_id: draft.categoryId,
              p_trade_id: draft.tradeId,
            },
          );
          return error?.message ?? null;
        },
        applyForHrayfi: async (
          motivation?: string,
        ) => {
          if (!supabase) {
            return {
              error: 'Hrayfi application requires Supabase configuration.',
              reference: null,
              submittedAt: null,
            };
          }
          if (!session) {
            return {
              error: 'Sign in before applying.',
              reference: null,
              submittedAt: null,
            };
          }
          const { data: applicationId, error } = await supabase.rpc(
            'submit_hrayfi_application',
            {
            p_motivation: motivation ?? null,
            },
          );
          if (error || !applicationId) {
            return {
              error: error?.message ?? 'The application was not submitted.',
              reference: null,
              submittedAt: null,
            };
          }
          const { data: application, error: lookupError } = await supabase
            .from('hrayfi_applications')
            .select('updated_at')
            .eq('id', applicationId)
            .single();
          if (lookupError) {
            return {
              error: lookupError.message,
              reference: applicationId,
              submittedAt: null,
            };
          }
          await refreshHrayfiStatus();
          return {
            error: null,
            reference: applicationId,
            submittedAt: application.updated_at,
          };
        },
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (!context) throw new Error('useAuth must be used within AuthProvider');
  return context;
}
