import { useLocalSearchParams, useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { Screen } from '../../src/components/ui/Screen';
import { Card } from '../../src/components/ui/Card';
import { AppText } from '../../src/components/ui/AppText';
import { Button } from '../../src/components/ui/Button';
import { colors, spacing } from '../../src/theme/tokens';
import { StyleSheet } from 'react-native';

export default function Confirm() {
  const params = useLocalSearchParams<{ type?: string }>();
  const router = useRouter();
  const { t } = useTranslation();
  const confirmed = params.type === 'signup';
  return (
    <Screen>
      <Card style={styles.card}>
        <AppText style={styles.title}>{t('confirmEmail')}</AppText>
        <AppText style={styles.message}>
          {confirmed
            ? t('confirmationReceived')
            : t('checkConfirmationEmail')}
        </AppText>
        <Button
          label={t('login')}
          onPress={() => router.replace('/(auth)/login')}
        />
      </Card>
    </Screen>
  );
}
const styles = StyleSheet.create({
  card: { marginTop: 100 },
  title: {
    fontSize: 24,
    fontWeight: '800',
    color: colors.forest,
    marginBottom: spacing.lg,
  },
  message: { color: colors.muted, marginBottom: spacing.lg },
});
