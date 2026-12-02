export type EnvironmentStatus = 'ready' | 'missing';

export const supabaseUrl = process.env.EXPO_PUBLIC_SUPABASE_URL ?? '';
export const supabaseAnonKey = process.env.EXPO_PUBLIC_SUPABASE_ANON_KEY ?? '';

export const environmentStatus: EnvironmentStatus =
  supabaseUrl && supabaseAnonKey ? 'ready' : 'missing';

export function getEnvironmentMessage(): string | null {
  if (environmentStatus === 'ready') return null;
  return 'Supabase is not configured. Add EXPO_PUBLIC_SUPABASE_URL and EXPO_PUBLIC_SUPABASE_ANON_KEY to .env.local. Local UI preview remains available.';
}
