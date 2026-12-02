import { useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { View, StyleSheet } from 'react-native';
import { useAuth } from '../../src/context/AuthContext';
import { useLanguage } from '../../src/context/LanguageContext';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Button } from '../../src/components/ui/Button';
import { colors, spacing } from '../../src/theme/tokens';
import { supabase } from '../../src/services/supabase';

export default function CustomerProfile() {
  const { t } = useTranslation();
  const {
    signOut,
    hrayfiApplication,
    hrayfiApproved,
    setMode,
  } = useAuth();
  const { language, setLanguage } = useLanguage();
  const router = useRouter();
  const logout = async () => {
    await signOut();
    router.replace('/(auth)/login');
  };
  return (
    <Screen>
      <AppText style={styles.title}>{t('profile')}</AppText>
      <Card>
        {hrayfiApproved ? (
          <AppText>{t('approvedHrayfi')}</AppText>
        ) : hrayfiApplication === 'pending' ? (
          <AppText>{t('applicationPending')}</AppText>
        ) : hrayfiApplication === 'under_review' ? (
          <AppText>{t('applicationUnderReview')}</AppText>
        ) : hrayfiApplication === 'rejected' ? (
          <AppText>{t('applicationRejected')}</AppText>
        ) : (
          <Button
            label={t('applyHrayfi')}
            onPress={() => router.push('/(customer)/apply-hrayfi')}
          />
        )}
        {hrayfiApproved ? (
          <Button
            label={t('hrayfiMode')}
            style={{ marginTop: spacing.md }}
            onPress={() => {
              setMode('hrayfi');
              router.replace('/(hrayfi)/dashboard');
            }}
          />
        ) : null}
        <View style={styles.languages}>
          {(['ar', 'fr', 'en'] as const).map((item) => (
            <Button
              key={item}
              label={
                item === 'ar'
                  ? 'دارجة'
                  : item === 'fr'
                    ? 'Français'
                    : 'English'
              }
              variant={language === item ? 'primary' : 'secondary'}
              onPress={() => setLanguage(item)}
              style={styles.language}
            />
          ))}
        </View>
        <Button label={t('logout')} variant="ghost" onPress={logout} />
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
  languages: { flexDirection: 'row', gap: spacing.sm, marginTop: spacing.lg },
  language: { flex: 1, minHeight: 44, paddingHorizontal: 8 },
});
