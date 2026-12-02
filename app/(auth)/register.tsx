import { useEffect, useState } from 'react';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { TextInput, StyleSheet } from 'react-native';
import { useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { useAuth } from '../../src/context/AuthContext';
import { getEnvironmentMessage } from '../../src/config/environment';
import { Screen } from '../../src/components/ui/Screen';
import { Card } from '../../src/components/ui/Card';
import { Button } from '../../src/components/ui/Button';
import { AppText } from '../../src/components/ui/AppText';
import { colors, spacing } from '../../src/theme/tokens';

export default function Register() {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [error, setError] = useState<string | null>(getEnvironmentMessage());
  const [accountRole, setAccountRole] = useState<'customer' | 'hrayfi'>(
    'customer',
  );
  const { signUp, session } = useAuth();
  const router = useRouter();
  const { t } = useTranslation();
  useEffect(() => {
    AsyncStorage.getItem('fixgad.initialRole').then((role) => {
      setAccountRole(role === 'hrayfi' ? 'hrayfi' : 'customer');
    });
  }, []);
  const submit = async () => {
    setError(null);
    if (password !== confirm) return setError(t('passwordsDoNotMatch'));
    const result = await signUp(email, password, accountRole);
    if (result.error) setError(result.error);
    else {
      await AsyncStorage.removeItem('fixgad.initialRole');
      if (!result.authenticated) {
        router.replace('/(auth)/confirm');
      } else {
        await AsyncStorage.removeItem('fixgad.onboardingCompleted');
        router.replace('/(customer)/onboarding');
      }
    }
  };
  return (
    <Screen>
      <Card style={styles.card}>
        <AppText style={styles.title}>
          {t('customer')} - {t('register')}
        </AppText>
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
        <TextInput
          value={confirm}
          onChangeText={setConfirm}
          placeholder={t('confirmPassword')}
          secureTextEntry
          style={styles.input}
        />
        <Button label={t('register')} onPress={submit} />
        <Button
          label={t('login')}
          variant="ghost"
          onPress={() => router.push('/(auth)/login')}
        />
      </Card>
    </Screen>
  );
}
const styles = StyleSheet.create({
  card: { marginTop: 60 },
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
  error: { color: colors.danger, marginBottom: spacing.md },
});
