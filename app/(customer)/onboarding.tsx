import { useState } from 'react';
import {
  Image,
  Pressable,
  ScrollView,
  StyleSheet,
  View,
} from 'react-native';
import * as ImagePicker from 'expo-image-picker';
import { useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { useAuth } from '../../src/context/AuthContext';
import { supabase } from '../../src/services/supabase';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Input } from '../../src/components/ui/Input';
import { Button } from '../../src/components/ui/Button';
import { colors, radius, spacing } from '../../src/theme/tokens';

const needs = [
  { id: 'repair', labelKey: 'onboardingNeedRepair' },
  { id: 'moving', labelKey: 'onboardingNeedMoving' },
  { id: 'tech', labelKey: 'onboardingNeedTech' },
  { id: 'beauty', labelKey: 'onboardingNeedBeauty' },
] as const;

function base64ToArrayBuffer(base64: string): ArrayBuffer {
  const binary = globalThis.atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let index = 0; index < binary.length; index += 1) {
    bytes[index] = binary.charCodeAt(index);
  }
  return bytes.buffer;
}

export default function CustomerOnboarding() {
  const { t } = useTranslation();
  const { session } = useAuth();
  const router = useRouter();
  const [name, setName] = useState('');
  const [city, setCity] = useState('');
  const [need, setNeed] = useState<string>('repair');
  const [photo, setPhoto] = useState<{ uri: string; base64?: string } | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  const pickPhoto = async () => {
    setError(null);
    const permission = await ImagePicker.requestMediaLibraryPermissionsAsync();
    if (!permission.granted) {
      setError(t('cameraPermissionRequired'));
      return;
    }
    const result = await ImagePicker.launchImageLibraryAsync({
      mediaTypes: ['images'],
      quality: 0.8,
      allowsEditing: true,
      aspect: [1, 1],
      base64: true,
    });
    if (!result.canceled && result.assets[0]) {
      setPhoto({
        uri: result.assets[0].uri,
        base64: result.assets[0].base64,
      });
    }
  };

  const finish = async () => {
    if (!session || !supabase) {
      setError(t('backendUnavailable'));
      return;
    }
    if (name.trim().length < 2 || city.trim().length < 2) {
      setError(t('requiredProfileDetails'));
      return;
    }
    setSaving(true);
    setError(null);
    try {
      let avatarUrl: string | null = null;
      if (photo?.base64) {
        const path = `${session.user.id}/avatar.jpg`;
        const upload = await supabase.storage
          .from('customer-profile-photos')
          .upload(path, base64ToArrayBuffer(photo.base64), {
            contentType: 'image/jpeg',
            upsert: true,
          });
        if (upload.error) throw upload.error;
        avatarUrl = path;
      }

      const profileUpdate = await supabase
        .from('profiles')
        .update({
          full_name: name.trim(),
          phone: null,
          avatar_url: avatarUrl,
          locale: 'ar',
        })
        .eq('id', session.user.id);
      if (profileUpdate.error) throw profileUpdate.error;

      const customerUpdate = await supabase
        .from('customer_profiles')
        .update({
          preferred_language: 'ar',
          billing_address: city.trim(),
          onboarding_completed: true,
          primary_need: need,
        })
        .eq('profile_id', session.user.id);
      if (customerUpdate.error) throw customerUpdate.error;

      router.replace('/(customer)/home');
    } catch (finishError) {
      setError(
        finishError instanceof Error ? finishError.message : t('unknownError'),
      );
    } finally {
      setSaving(false);
    }
  };

  return (
    <Screen style={{ paddingVertical: 0 }}>
      <ScrollView contentContainerStyle={styles.content}>
        <AppText style={styles.title}>{t('onboardingTitle')}</AppText>
        <AppText style={styles.detail}>{t('onboardingIntro')}</AppText>

        <Card style={styles.card}>
          <Input
            value={name}
            onChangeText={setName}
            placeholder={t('onboardingName')}
          />
          <Input
            value={city}
            onChangeText={setCity}
            placeholder={t('onboardingCity')}
            style={styles.field}
          />

          <AppText style={styles.question}>{t('onboardingNeed')}</AppText>
          <View style={styles.choices}>
            {needs.map((item) => (
              <Pressable
                key={item.id}
                onPress={() => setNeed(item.id)}
                style={[
                  styles.choice,
                  need === item.id && styles.choiceSelected,
                ]}
              >
                <AppText
                  style={[
                    styles.choiceText,
                    need === item.id && styles.choiceTextSelected,
                  ]}
                >
                  {t(item.labelKey)}
                </AppText>
              </Pressable>
            ))}
          </View>

          <AppText style={styles.question}>{t('onboardingPhoto')}</AppText>
          {photo ? (
            <Image source={{ uri: photo.uri }} style={styles.avatar} />
          ) : null}
          <Button
            label={t('onboardingAddPhoto')}
            variant="secondary"
            onPress={pickPhoto}
          />
        </Card>

        {error ? <AppText style={styles.error}>{error}</AppText> : null}
        <Button
          label={saving ? t('loading') : t('onboardingFinish')}
          onPress={finish}
          disabled={saving}
        />
      </ScrollView>
    </Screen>
  );
}

const styles = StyleSheet.create({
  content: { paddingVertical: spacing.lg },
  title: {
    fontSize: 28,
    fontWeight: '800',
    color: colors.forestDark,
  },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
  card: { marginVertical: spacing.lg },
  field: { marginTop: spacing.sm },
  question: {
    marginTop: spacing.lg,
    marginBottom: spacing.sm,
    color: colors.forestDark,
    fontWeight: '800',
  },
  choices: { flexDirection: 'row', flexWrap: 'wrap', gap: spacing.sm },
  choice: {
    minHeight: 44,
    justifyContent: 'center',
    borderRadius: radius.pill,
    borderWidth: 1,
    borderColor: colors.border,
    backgroundColor: colors.creamLight,
    paddingHorizontal: spacing.md,
  },
  choiceSelected: { backgroundColor: colors.forest, borderColor: colors.forest },
  choiceText: { color: colors.forest, fontWeight: '700' },
  choiceTextSelected: { color: colors.white },
  avatar: {
    width: 112,
    height: 112,
    borderRadius: 56,
    alignSelf: 'center',
    marginBottom: spacing.md,
  },
  error: { color: colors.danger, marginBottom: spacing.md },
});
