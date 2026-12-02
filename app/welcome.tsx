import { useRouter } from 'expo-router';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { View, StyleSheet, Pressable } from 'react-native';
import { useTranslation } from 'react-i18next';
import { useLanguage } from '../src/context/LanguageContext';
import { Screen } from '../src/components/ui/Screen';
import { AppText } from '../src/components/ui/AppText';
import { Card } from '../src/components/ui/Card';
import { Button } from '../src/components/ui/Button';
import { colors, spacing } from '../src/theme/tokens';

export default function Welcome() {
  const router = useRouter();
  const { t } = useTranslation();
  const { language, setLanguage } = useLanguage();

  const continueTo = async (kind: 'customer' | 'hrayfi') => {
    await AsyncStorage.setItem('fixgad.welcomeSeen', 'true');
    await AsyncStorage.setItem('fixgad.initialRole', kind);
    router.replace('/(auth)/register');
  };

  return (
    <Screen>
      <View style={styles.languages}>
        {(['ar', 'fr', 'en'] as const).map((item) => (
          <Pressable
            key={item}
            onPress={() => setLanguage(item)}
            style={[
              styles.language,
              language === item && styles.languageActive,
            ]}
          >
            <AppText
              style={{
                fontWeight: '700',
                color: language === item ? colors.white : colors.forest,
              }}
            >
              {item === 'ar' ? 'دارجة' : item === 'fr' ? 'Français' : 'English'}
            </AppText>
          </Pressable>
        ))}
      </View>
      <View style={styles.content}>
        <AppText style={styles.title}>{t('welcome')}</AppText>
        <Card style={styles.choice}>
          <Button
            label={t('needService')}
            onPress={() => continueTo('customer')}
          />
          <Button
            label={t('hrayfi')}
            variant="secondary"
            onPress={() => continueTo('hrayfi')}
            style={{ marginTop: spacing.md }}
          />
        </Card>
        <Button
          label={t('login')}
          variant="ghost"
          onPress={() => router.replace('/(auth)/login')}
        />
      </View>
    </Screen>
  );
}
const styles = StyleSheet.create({
  languages: {
    flexDirection: 'row',
    justifyContent: 'flex-end',
    gap: spacing.sm,
  },
  language: {
    borderWidth: 1,
    borderColor: colors.forest,
    borderRadius: 18,
    paddingHorizontal: 12,
    paddingVertical: 8,
  },
  languageActive: { backgroundColor: colors.forest },
  content: { flex: 1, justifyContent: 'center' },
  choice: { marginVertical: spacing.xl },
  title: {
    fontSize: 30,
    fontWeight: '800',
    color: colors.forestDark,
    textAlign: 'center',
  },
});
