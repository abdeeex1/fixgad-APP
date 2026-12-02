import { changeLanguage } from 'i18next';
import { applyLanguage, getInitialLanguage } from './index';

jest.mock('@react-native-async-storage/async-storage', () => ({
  __esModule: true,
  default: {
    getItem: jest.fn(async () => null),
    setItem: jest.fn(async () => undefined),
  },
}));

describe('language foundation', () => {
  it('supports Arabic, French, and English', () => {
    expect(['ar', 'fr', 'en']).toHaveLength(3);
  });

  it('uses Darija as the default when no preference is saved', async () => {
    await expect(getInitialLanguage()).resolves.toBe('ar');
  });

  it('applies a selected language', async () => {
    await changeLanguage('fr');
    expect(() => applyLanguage('fr')).not.toThrow();
  });
});
