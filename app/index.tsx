import { Redirect } from 'expo-router';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { useEffect, useState } from 'react';
import { useAuth } from '../src/context/AuthContext';

export default function Index() {
  const { session, loading } = useAuth();
  const [welcomeSeen, setWelcomeSeen] = useState<boolean | null>(null);
  useEffect(() => {
    AsyncStorage.getItem('fixgad.welcomeSeen').then((value) =>
      setWelcomeSeen(value === 'true'),
    );
  }, []);
  if (loading || welcomeSeen === null) return null;
  if (!welcomeSeen) return <Redirect href="/welcome" />;
  if (!session) return <Redirect href="/(auth)/login" />;
  return <Redirect href="/(customer)/home" />;
}
