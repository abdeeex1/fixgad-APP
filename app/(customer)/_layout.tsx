import { Redirect, Tabs } from 'expo-router';
import { useAuth } from '../../src/context/AuthContext';
import { useTranslation } from 'react-i18next';
import { colors } from '../../src/theme/tokens';

export default function CustomerLayout() {
  const { session, loading, mode } = useAuth();
  const { t } = useTranslation();
  if (loading) return null;
  if (!session) return <Redirect href="/(auth)/login" />;
  if (mode === 'hrayfi') return <Redirect href="/(hrayfi)/dashboard" />;
  return (
    <Tabs
      screenOptions={{
        headerStyle: { backgroundColor: colors.cream },
        headerTintColor: colors.forest,
        tabBarActiveTintColor: colors.forest,
      }}
    >
      <Tabs.Screen name="home" options={{ title: t('home') }} />
      <Tabs.Screen name="requests" options={{ title: t('requests') }} />
      <Tabs.Screen name="map" options={{ title: t('map') }} />
      <Tabs.Screen name="messages" options={{ title: t('messages') }} />
      <Tabs.Screen name="profile" options={{ title: t('profile') }} />
      <Tabs.Screen
        name="onboarding"
        options={{ href: null, title: t('onboardingTitle') }}
      />
    </Tabs>
  );
}
