import { useEffect, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, View } from 'react-native';
import { useRouter } from 'expo-router';
import * as Location from 'expo-location';
import * as ImagePicker from 'expo-image-picker';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Button } from '../../src/components/ui/Button';
import { Card } from '../../src/components/ui/Card';
import { Input } from '../../src/components/ui/Input';
import { SectionHeader } from '../../src/components/ui/SectionHeader';
import { colors, radius, spacing } from '../../src/theme/tokens';
import { useTranslation } from 'react-i18next';
import { FormField } from '../../src/components/ui/FormField';
import {
  marketplace,
  ServiceRequestDraft,
  ServiceCatalogCategory,
} from '../../src/services/marketplace';

export default function CreateRequest() {
  const router = useRouter();
  const { t, i18n } = useTranslation();
  const [categories, setCategories] = useState<ServiceCatalogCategory[]>([]);
  const [catalogLoading, setCatalogLoading] = useState(true);
  const [catalogError, setCatalogError] = useState<string | null>(null);
  const [categoryId, setCategoryId] = useState<string | null>(null);
  const [tradeId, setTradeId] = useState<string | null>(null);
  const [title, setTitle] = useState('');
  const [description, setDescription] = useState('');
  const [urgency, setUrgency] = useState<'normal' | 'urgent'>('normal');
  const [result, setResult] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [latitude, setLatitude] = useState<number | null>(null);
  const [longitude, setLongitude] = useState<number | null>(null);
  const [addressText, setAddressText] = useState('');
  const [radiusMeters, setRadiusMeters] = useState<2000 | 5000 | 10000>(5000);
  const [photoUris, setPhotoUris] = useState<string[]>([]);

  const getName = (item: ServiceCatalogCategory | { nameEn: string; nameFr: string; nameAr: string }) =>
    i18n.language === 'ar'
      ? item.nameAr
      : i18n.language === 'fr'
        ? item.nameFr
        : item.nameEn;

  useEffect(() => {
    marketplace.catalog.list().then((response) => {
      setCatalogLoading(false);
      setCategories(response.categories);
      setCatalogError(
        response.status.state === 'unavailable'
          ? response.status.detail
          : null,
      );
    });
  }, []);

  const getLocation = async () => {
    const permission = await Location.requestForegroundPermissionsAsync();
    if (permission.status !== 'granted') {
      setResult('Location permission is required to submit this request.');
      return;
    }
    const position = await Location.getCurrentPositionAsync({
      accuracy: Location.Accuracy.Balanced,
    });
    setLatitude(position.coords.latitude);
    setLongitude(position.coords.longitude);
  };

  const addPhoto = async () => {
    const permission = await ImagePicker.requestMediaLibraryPermissionsAsync();
    if (permission.status !== 'granted') {
      setResult('Photo permission is required to add a photo.');
      return;
    }
    const picked = await ImagePicker.launchImageLibraryAsync({
      mediaTypes: ['images'],
      quality: 0.8,
      allowsMultipleSelection: false,
    });
    if (!picked.canceled && picked.assets[0]) {
      setPhotoUris((current) => [...current, picked.assets[0].uri]);
    }
  };

  const submit = async () => {
    setSubmitting(true);
    setResult(null);
    const draft: ServiceRequestDraft = {
      categoryId,
      tradeId,
      title,
      description,
      urgency,
      photoUris,
      latitude,
      longitude,
      addressText: addressText.trim() || null,
      radiusMeters,
    };
    const response = await marketplace.requests.create(draft);
    setResult(response.detail ?? 'This request could not be submitted.');
    setSubmitting(false);
  };

  return (
    <Screen style={{ paddingVertical: 0 }}>
      <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
        <AppText style={styles.title}>{t('requestTitle')}</AppText>
        <SectionHeader title={t('chooseCategory')} subtitle={t('chooseCategoryDetail')} />
        {catalogLoading ? (
          <AppText style={styles.result}>{t('loading')}</AppText>
        ) : catalogError ? (
          <AppText style={styles.result}>{catalogError}</AppText>
        ) : categories.length === 0 ? (
          <AppText style={styles.result}>{t('empty')}</AppText>
        ) : null}
        <View style={styles.categoryGrid}>
          {categories.map((item) => (
            <Pressable
              key={item.id}
              onPress={() => {
                setCategoryId(item.id);
                setTradeId(null);
              }}
              style={[styles.category, categoryId === item.id && styles.categoryActive]}
            >
              <AppText style={[styles.categoryText, categoryId === item.id && styles.categoryTextActive]}>
                {getName(item)}
              </AppText>
            </Pressable>
          ))}
        </View>
        {categoryId ? (
          <>
            <SectionHeader title={t('trade')} style={styles.section} />
            <View style={styles.categoryGrid}>
              {(categories.find((item) => item.id === categoryId)?.trades ?? []).map((trade) => (
                <Pressable
                  key={trade.id}
                  onPress={() => setTradeId(trade.id)}
                  style={[styles.category, tradeId === trade.id && styles.categoryActive]}
                >
                  <AppText style={[styles.categoryText, tradeId === trade.id && styles.categoryTextActive]}>
                    {getName(trade)}
                  </AppText>
                </Pressable>
              ))}
            </View>
          </>
        ) : null}

        <FormField
          label={t('describeProblem')}
          hint={t('describeProblemDetail')}
          style={styles.section}
        >
          <Input
            value={title}
            onChangeText={setTitle}
            placeholder={t('requestTitle')}
            style={{ marginBottom: spacing.sm }}
          />
          <Input
            value={description}
            onChangeText={setDescription}
            placeholder={t('problemPlaceholder')}
            multiline
            textAlignVertical="top"
            style={styles.description}
          />
        </FormField>

        <FormField
          label={t('location')}
          hint={t('locationDetail')}
          style={styles.section}
        >
        <Input
          value={addressText}
          onChangeText={setAddressText}
          placeholder={t('addressPlaceholder')}
          style={{ marginBottom: spacing.sm }}
        />
        <Button
          label={latitude !== null && longitude !== null ? t('locationCaptured') : t('useCurrentLocation')}
          variant={latitude !== null && longitude !== null ? 'secondary' : 'primary'}
          onPress={getLocation}
        />
        </FormField>
        <SectionHeader title={t('matchingRadius')} style={styles.section} />
        <View style={styles.row}>
          {([2000, 5000, 10000] as const).map((radius) => (
            <Pressable
              key={radius}
              onPress={() => setRadiusMeters(radius)}
              style={[styles.choice, radiusMeters === radius && styles.choiceActive]}
            >
              <AppText style={[styles.choiceText, radiusMeters === radius && styles.choiceTextActive]}>
                {radius / 1000} km
              </AppText>
            </Pressable>
          ))}
        </View>

        <SectionHeader title={t('photos')} subtitle={t('photosDetail')} style={styles.section} />
        {photoUris.length > 0 ? (
          <AppText style={styles.summaryText}>{photoUris.length} {t('photoSelected')}</AppText>
        ) : null}
        <Button label={t('addPhoto')} variant="secondary" onPress={addPhoto} />

        <SectionHeader title={t('urgency')} style={styles.section} />
        <View style={styles.row}>
          {(['normal', 'urgent'] as const).map((item) => (
            <Pressable
              key={item}
              onPress={() => setUrgency(item)}
              style={[styles.choice, urgency === item && styles.choiceActive]}
            >
              <AppText style={[styles.choiceText, urgency === item && styles.choiceTextActive]}>
                {item === 'normal' ? t('normal') : t('urgent')}
              </AppText>
            </Pressable>
          ))}
        </View>

        <Card style={styles.summary}>
          <AppText style={styles.summaryTitle}>{t('review')}</AppText>
          <AppText style={styles.summaryText}>
            {categoryId
              ? getName(categories.find((item) => item.id === categoryId) ?? {
                  nameEn: t('categoryNotSelected'),
                  nameFr: t('categoryNotSelected'),
                  nameAr: t('categoryNotSelected'),
                })
              : t('categoryNotSelected')}{' '}
            · {urgency === 'normal' ? t('normal') : t('urgent')}
          </AppText>
          {description ? <AppText style={styles.summaryText}>{description}</AppText> : null}
        </Card>
        {result ? <AppText style={styles.result}>{result}</AppText> : null}
        <Button
          label={submitting ? t('checkingAvailability') : t('submitRequest')}
          onPress={submit}
          disabled={
            !categoryId ||
            !tradeId ||
            !title.trim() ||
            !description.trim() ||
            latitude === null ||
            longitude === null ||
            submitting
          }
        />
        <Button label={t('back')} variant="ghost" onPress={() => router.back()} />
      </ScrollView>
    </Screen>
  );
}

const styles = StyleSheet.create({
  content: { paddingVertical: spacing.lg },
  title: { color: colors.forestDark, fontSize: 28, fontWeight: '800', marginBottom: spacing.lg },
  section: { marginTop: spacing.lg },
  categoryGrid: { flexDirection: 'row', flexWrap: 'wrap', gap: spacing.sm },
  category: {
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: radius.pill,
    backgroundColor: colors.creamLight,
    paddingHorizontal: spacing.md,
    minHeight: 44,
    justifyContent: 'center',
  },
  categoryActive: { backgroundColor: colors.forest, borderColor: colors.forest },
  categoryText: { color: colors.forest, fontWeight: '700' },
  categoryTextActive: { color: colors.white },
  description: { height: 112, paddingTop: spacing.md },
  row: { flexDirection: 'row', gap: spacing.sm },
  choice: {
    flex: 1,
    minHeight: 48,
    borderRadius: radius.md,
    borderWidth: 1,
    borderColor: colors.border,
    alignItems: 'center',
    justifyContent: 'center',
    backgroundColor: colors.creamLight,
  },
  choiceActive: { backgroundColor: colors.forest, borderColor: colors.forest },
  choiceText: { color: colors.forest, fontWeight: '800' },
  choiceTextActive: { color: colors.white },
  summary: { marginVertical: spacing.lg },
  summaryTitle: { color: colors.forestDark, fontWeight: '800', marginBottom: spacing.sm },
  summaryText: { color: colors.muted, marginTop: spacing.xs },
  result: { color: colors.warning, marginBottom: spacing.md },
});
