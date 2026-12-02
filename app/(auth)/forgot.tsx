import { useState } from 'react';
import { TextInput, StyleSheet } from 'react-native';
import { useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { useAuth } from '../../src/context/AuthContext';
import { Screen } from '../../src/components/ui/Screen';
import { Card } from '../../src/components/ui/Card';
import { AppText } from '../../src/components/ui/AppText';
import { Button } from '../../src/components/ui/Button';
import { colors, spacing } from '../../src/theme/tokens';

export default function Forgot() {
  const [email, setEmail] = useState('');
  const [message, setMessage] = useState<string | null>(null);
  const { resetPassword } = useAuth();
  const router = useRouter();
  const { t } = useTranslation();
  const submit = async () => {
    const result = await resetPassword(email);
    setMessage(
      result ??
        'إلا كان الحساب كاين، غادي توصلك رسالة فيها رابط تبديل كلمة السر.',
    );
  };
  return (
    <Screen>
      <Card style={styles.card}>
        <AppText style={styles.title}>{t('forgot')}</AppText>
        {message ? <AppText style={styles.message}>{message}</AppText> : null}
        <TextInput
          value={email}
          onChangeText={setEmail}
          placeholder={t('email')}
          autoCapitalize="none"
          keyboardType="email-address"
          style={styles.input}
        />
        <Button label={t('sendReset')} onPress={submit} />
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
