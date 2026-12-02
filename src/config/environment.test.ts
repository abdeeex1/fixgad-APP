import { environmentStatus, getEnvironmentMessage } from './environment';

describe('environment configuration', () => {
  it('clearly reports missing credentials', () => {
    if (!process.env.EXPO_PUBLIC_SUPABASE_ANON_KEY) {
      expect(environmentStatus).toBe('missing');
      expect(getEnvironmentMessage()).toContain('Supabase is not configured');
    }
  });
});
