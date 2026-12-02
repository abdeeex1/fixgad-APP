import {
  createContext,
  PropsWithChildren,
  useContext,
  useEffect,
  useState,
} from 'react';
import {
  getInitialLanguage,
  persistLanguage,
  applyLanguage,
  Language,
} from '../i18n';

type ContextValue = {
  language: Language;
  setLanguage: (language: Language) => Promise<void>;
  ready: boolean;
};
const Context = createContext<ContextValue | null>(null);

export function LanguageProvider({ children }: PropsWithChildren) {
  const [language, setCurrent] = useState<Language>('ar');
  const [ready, setReady] = useState(false);
  useEffect(() => {
    getInitialLanguage().then(async (language) => {
      applyLanguage(language);
      setCurrent(language);
      setReady(true);
    });
  }, []);
  const setLanguage = async (next: Language) => {
    await persistLanguage(next);
    setCurrent(next);
  };
  return (
    <Context.Provider value={{ language, setLanguage, ready }}>
      {children}
    </Context.Provider>
  );
}

export function useLanguage() {
  const context = useContext(Context);
  if (!context)
    throw new Error('useLanguage must be used within LanguageProvider');
  return context;
}
