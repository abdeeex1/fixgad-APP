import { useState } from 'react';
import { TextInput, StyleSheet } from 'react-native';
import { useLocalSearchParams, useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { supabase } from '../../src/services/supabase';
import { Screen } from '../../src/components/ui/Screen';
import { Card } from '../../src/components/ui/Card';
import { AppText } from '../../src/components/ui/AppText';
import { Button } from '../../src/components/ui/Button';
import { colors, spacing } from '../../src/theme/tokens';

export default function Reset() {
  const [password, setPassword] = useState('');
  const params = useLocalSearchParams<{ type?: string }>();
  const [message, setMessage] = useState<string | null>(
    params.type && params.type !== 'recovery'
      ? 'This link is not a password recovery link.'
      : null,
  );
  const router = useRouter();
  const { t } = useTranslation();
  const submit = async () => {
    if (!supabase)
      return setMessage('Password reset requires Supabase configuration.');
    const { error } = await supabase.auth.updateUser({ password });
    setMessage(error?.message ?? 'Password updated. You can now sign in.');
  };
  return (
    <Screen>
      <Card style={styles.card}>
        <AppText style={styles.title}>{t('resetPassword')}</AppText>
        {message ? <AppText style={styles.message}>{message}</AppText> : null}
        <TextInput
          value={password}
          onChangeText={setPassword}
          placeholder={t('password')}
          secureTextEntry
          style={styles.input}
        />
        <Button label={t('resetPassword')} onPress={submit} />
        <Button
          label={t('login')}
          variant="ghost"
          onPress={() => router.replace('/(auth)/login')}
        />
      </Card>
    </Screen>
  );
}
const styles = StyleSheet.create({
  card: { marginTop: 80 },
  title: {
    fontSize: 24,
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
  message: { color: colors.muted, marginBottom: spacing.md },
});
