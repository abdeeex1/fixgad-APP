import { useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { useAuth } from '../../src/context/AuthContext';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Button } from '../../src/components/ui/Button';
import { StyleSheet } from 'react-native';
import { colors, spacing } from '../../src/theme/tokens';

export default function HrayfiProfile() {
  const { t } = useTranslation();
  const { signOut, setMode } = useAuth();
  const router = useRouter();
  return (
    <Screen>
      <AppText style={styles.title}>{t('profile')}</AppText>
      <Card>
        <AppText>{t('approvedHrayfi')}</AppText>
        <Button
          label={t('returnCustomerMode')}
          style={{ marginTop: spacing.md }}
          onPress={() => {
            setMode('customer');
            router.replace('/(customer)/home');
          }}
        />
        <Button
          label={t('logout')}
          variant="ghost"
          onPress={async () => {
            await signOut();
            router.replace('/(auth)/login');
          }}
        />
      </Card>
    </Screen>
  );
}
const styles = StyleSheet.create({
  title: {
    fontSize: 28,
    fontWeight: '800',
    color: colors.forest,
    marginBottom: 16,
  },
});
