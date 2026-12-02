import { Redirect, Tabs } from 'expo-router';
import { useAuth } from '../../src/context/AuthContext';
import { useTranslation } from 'react-i18next';
import { colors } from '../../src/theme/tokens';

export default function HrayfiLayout() {
  const { session, loading, hrayfiApproved } = useAuth();
  const { t } = useTranslation();
  if (loading) return null;
  if (!session) return <Redirect href="/(auth)/login" />;
  if (!hrayfiApproved) return <Redirect href="/(customer)/profile" />;
  return (
    <Tabs
      screenOptions={{
        headerStyle: { backgroundColor: colors.cream },
        headerTintColor: colors.forest,
        tabBarActiveTintColor: colors.forest,
      }}
    >
      <Tabs.Screen name="dashboard" options={{ title: t('dashboard') }} />
      <Tabs.Screen name="nearby" options={{ title: t('nearby') }} />
      <Tabs.Screen name="offers" options={{ title: t('myOffers') }} />
      <Tabs.Screen name="messages" options={{ title: t('messages') }} />
      <Tabs.Screen name="wallet" options={{ title: t('wallet') }} />
      <Tabs.Screen name="profile" options={{ title: t('profile') }} />
    </Tabs>
  );
}
