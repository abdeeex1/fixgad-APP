import { useEffect, useState } from 'react';
import { TextInput, StyleSheet, View } from 'react-native';
import { useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { useAuth } from '../../src/context/AuthContext';
import { getEnvironmentMessage } from '../../src/config/environment';
import { Screen } from '../../src/components/ui/Screen';
import { Card } from '../../src/components/ui/Card';
import { Button } from '../../src/components/ui/Button';
import { AppText } from '../../src/components/ui/AppText';
import { colors, spacing } from '../../src/theme/tokens';
import { supabase } from '../../src/services/supabase';

export default function Login() {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(getEnvironmentMessage());
  const { signIn, session } = useAuth();
  const router = useRouter();
  const { t } = useTranslation();
  useEffect(() => {
    if (session) {
      supabase?.from('customer_profiles')
        .select('onboarding_completed')
        .eq('profile_id', session.user.id)
        .maybeSingle()
        .then(({ data }) => {
          router.replace(
            data?.onboarding_completed
              ? '/(customer)/home'
              : '/(customer)/onboarding',
          );
        });
    }
  }, [router, session]);

  const submit = async () => {
    setError(null);
    const result = await signIn(email, password);
    if (result) setError(result);
  };
  return (
    <Screen>
      <Card style={styles.card}>
        <AppText style={styles.title}>{t('login')}</AppText>
        {error ? <AppText style={styles.error}>{error}</AppText> : null}
        <TextInput
          value={email}
          onChangeText={setEmail}
          placeholder={t('email')}
          autoCapitalize="none"
          keyboardType="email-address"
          style={styles.input}
        />
        <TextInput
          value={password}
          onChangeText={setPassword}
          placeholder={t('password')}
          secureTextEntry
          style={styles.input}
        />
        <Button label={t('login')} onPress={submit} />
        <View style={styles.links}>
          <Button
            label={t('forgot')}
            variant="ghost"
            onPress={() => router.push('/(auth)/forgot')}
          />
          <Button
            label={t('register')}
            variant="ghost"
            onPress={() => router.push('/(auth)/register')}
          />
        </View>
      </Card>
    </Screen>
  );
}
const styles = StyleSheet.create({
  card: { marginTop: 80 },
  title: {
    fontSize: 26,
    fontWeight: '800',
    color: colors.forest,
    marginBottom: spacing.lg,
  },
  input: {
    height: 52,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: 12,
    paddingHorizontal: spacing.md,
    marginBottom: spacing.md,
    backgroundColor: colors.white,
  },
  links: { marginTop: spacing.sm },
  error: { color: colors.danger, marginBottom: spacing.md },
});
